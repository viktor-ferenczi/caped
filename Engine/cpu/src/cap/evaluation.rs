use crate::cap::cell::{Cell, Color, Marker};
use crate::cap::evaluation::EvaluationResult::{MaxDepthExceeded, MaxIterationsReached, MaxStepsReached};
use crate::cap::flag::Flag;
use crate::cap::grid::{Grid, GridStats};
use crate::cap::group::Group;
use crate::cap::matches::Matches;
use crate::cap::node::Node;
use crate::cap::permutation::Permutation;
use crate::cap::program::Program;
use crate::cap::recording::Record;
use crate::cap::rule::{Condition, Rule};
use crate::cap::vec2::Vec2;
use std::cmp::min;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EvaluationOptions {
    pub max_steps: u32,
    pub max_repetitions: u16,
    pub max_depth: u16,
    pub max_iterations: u32,
    pub allow_recording: bool,
}

#[derive(Debug, Clone)]
pub enum EvaluationResult {
    Running,
    Halted,
    MaxDepthExceeded,
    MaxStepsReached,
    MaxIterationsReached,
    MaxRepetitionsReached,
}

impl EvaluationResult {
    pub fn name(&self) -> &'static str {
        match self {
            Self::Running => "Running",
            Self::Halted => "Halted",
            Self::MaxDepthExceeded => "MaxDepthExceeded",
            Self::MaxStepsReached => "MaxStepsReached",
            Self::MaxIterationsReached => "MaxIterationsReached",
            Self::MaxRepetitionsReached => "MaxRepetitionsReached",
        }
    }

    pub fn is_running(&self) -> bool {
        match self {
            Self::Running => true,
            _ => false,
        }
    }

    pub fn has_halted(&self) -> bool {
        match self {
            Self::Halted => true,
            _ => false,
        }
    }
}

#[derive(Debug)]
pub struct EvaluationState {
    pub options: EvaluationOptions,
    pub grid: Box<Grid>,
    pub result: EvaluationResult,
    pub matches: Matches,
    pub permutation_stack: Vec<Permutation>,
    pub recording: Vec<Record>,
    pub iteration_count: u32,
    pub match_count: u32,
    pub change_count: u32,
}

impl EvaluationState {
    pub fn new(input: Grid, options: EvaluationOptions) -> Self {
        let buffer_size = if options.allow_recording { min(1024, options.max_steps) } else { 0 };
        let recording = Vec::with_capacity(buffer_size as usize);

        Self {
            options,
            grid: Box::new(input),
            result: EvaluationResult::Running,
            matches: Matches::new(),
            permutation_stack: Vec::with_capacity(1 + options.max_depth as usize),
            recording,
            iteration_count: 0,
            match_count: 0,
            change_count: 0,
        }
    }
}

impl Program {
    pub fn run(&self, state: &mut EvaluationState) {
        if let Some(root) = self.try_get_group(0) {
            self.apply_group(root, state, 0);

            if state.result.is_running() {
                // Program halted
                state.result = EvaluationResult::Halted;
            }
        }
    }

    fn apply_group(&self, group: &Group, state: &mut EvaluationState, depth: u16) {
        // Group repetition
        let repeat = group.has_flag(Flag::Repeat);
        for _ in 0..state.options.max_repetitions {
            // The group halts when it does not change the grid.
            // But it may still mean that some rules inside are making changed with no net effect.
            // Therefore, we cannot detect halting by the step count, we must check the grid contents.
            // However, the step count can still be used to optimize out the actual cell level check.
            let checkpoint_grid = state.grid.clone();
            let checkpoint_step_count = state.change_count;

            if group.permutation_count == 0 {
                self.evaluate_children(group, state, depth + 1);
                if !state.result.is_running() {
                    return;
                }
            } else {
                for permutation_index in 0..group.permutation_count {
                    let permutation = self.get_permutation(group.permutations + permutation_index as u16);

                    state.permutation_stack.push(permutation);
                    self.evaluate_children(group, state, depth + 1);
                    state.permutation_stack.pop().expect("Pushed right above");

                    if !state.result.is_running() {
                        return;
                    }
                }
            }

            if !repeat {
                // Group is not configured to be repeated
                return;
            }

            // Please see the note above where the checkpoint variables are defined
            if state.change_count == checkpoint_step_count || state.grid.has_same_content(&checkpoint_grid) {
                // Group halted
                return;
            }
        }

        state.result = EvaluationResult::MaxRepetitionsReached;
    }

    fn evaluate_children(&self, group: &Group, state: &mut EvaluationState, depth: u16) {
        if depth > state.options.max_depth {
            state.result = MaxDepthExceeded;
            return;
        }

        for child_index in 0..group.child_count {
            let child_node_index = self.get_child_node_index(group.children + child_index as u16);
            let child_node = self.get_node(child_node_index);

            match child_node {
                Node::Rule(rule) => self.apply_rule(rule, state, child_node_index),
                Node::Group(group) => self.apply_group(group, state, depth),
            };

            if !state.result.is_running() {
                break;
            }
        }
    }

    fn apply_rule(&self, rule: &Rule, state: &mut EvaluationState, node_index: u16) {
        // Rule repetition
        let repeat = rule.has_flag(Flag::Repeat);
        for _ in 0..state.options.max_repetitions {
            // Apply the rule, while also considering the current stack of rule permutations
            let changed = if state.permutation_stack.is_empty() {
                rule.apply_with_recording(state, node_index)
            } else {
                let mut permuted_rule = rule.clone();
                permuted_rule.apply_permutations(&state.permutation_stack);
                permuted_rule.apply_with_recording(state, node_index)
            };

            // Count iterations and enforce limit
            // IMPORTANT: Count iterations AFTER rule application.
            // This is required by the recording, otherwise the iteration_index would be one off.
            state.iteration_count += 1;
            if state.iteration_count >= state.options.max_iterations {
                state.result = MaxIterationsReached;
            }

            if !changed {
                // Rule halted if there has been no change to the grid
                return;
            }

            if !repeat {
                // Rule is not configured to be repeated
                return;
            }

            if !state.result.is_running() {
                return;
            }
        }

        state.result = EvaluationResult::MaxRepetitionsReached;
    }
}

impl Rule {
    pub fn apply_with_recording(&self, state: &mut EvaluationState, node_index: u16) -> bool {
        // Optional recording for debugging and to provide data for a UI (lowers performance)
        let record_match = self.has_flag(Flag::RecordMatch);
        let record_change = self.has_flag(Flag::RecordChange);
        let record = state.options.allow_recording && (record_match || record_change);
        let recorded_input = if record {
            state.matches.clear();
            Some(state.grid.clone())
        } else {
            None
        };

        let input_stats = state.grid.collect_stats();
        let (matched, changed) = self.apply(state, input_stats, record);
        
        // Record if enabled, this must be done before increasing the counts, 
        // otherwise the indices recorded would be off by one
        if record && ((record_match && matched) || (record_change && changed)) {
            let input = recorded_input.expect("Recording is enabled");
            state.recording.push(Record::new(state, input, self, node_index, changed));
        }
        
        if matched {
            // Count matches (no separate limit)
            state.match_count += 1;
        }
        
        if changed {
            // Count changes and enforce limit
            state.change_count += 1;
            if state.change_count >= state.options.max_steps {
                state.result = MaxStepsReached;
            }
        }

        changed
    }

    pub fn apply(&self, state: &mut EvaluationState, input_stats: GridStats, record: bool) -> (bool, bool) {
        // Input check
        let input = &state.grid;
        let may_match = self.broad_input_check(input_stats);
        if !may_match {
            return (false, false);
        }

        // Output grid
        let mut output = input.clone();

        // Flags
        let invert = self.has_flag(Flag::Invert);
        let single = self.has_flag(Flag::Single);

        // Need to find the matches and keep notice of any changes made to the target grid
        let mut matched = false;
        let mut changed = false;

        // Broad check whether the rule can match at all anywhere on the input grid
        if may_match {
            // Loop over the target cells
            let target_size = input.size();
            for ty in 0..target_size.y {
                for tx in 0..target_size.x {
                    let target_position = Vec2::new(tx, ty);
                    let found = self.is_matching(input, target_position);
                    if found != invert {
                        matched = true;
                        changed = self.apply_to_target_cell(&mut output, target_position) || changed;
                        if record {
                            state.matches.mark(target_position);
                        }
                        if single {
                            break;
                        }
                    }
                }

                if single && matched {
                    break;
                }
            }
        }

        // Resize
        let pad = self.has_flag(Flag::Pad);
        let crop = self.has_flag(Flag::Crop);
        if pad && !crop {
            if let Some(grid) = output.pad() {
                assert!(grid.size().is_valid_grid_size());
                output = Box::new(grid);
                changed = true;
            }
        }
        if crop {
            if let Some(grid) = output.crop() {
                assert!(grid.size().is_valid_grid_size());
                output = Box::new(grid);
                changed = true;
            }
        }

        if changed {
            // Store the output grid as the current one
            state.grid = output;
        }

        (matched, changed)
    }

    #[inline(always)]
    fn broad_input_check(&self, gs: GridStats) -> bool {
        if self.has_flag(Flag::Invert) || self.conditions.is_empty() {
            return true;
        }

        for c in self.conditions.iter() {
            if !gs.may_rule_cell_match(c.cell) {
                return false;
            }
        }

        true
    }

    #[inline(always)]
    fn is_matching(&self, input: &Grid, target_position: Vec2) -> bool {
        // Loop over the rule conditions (only the constrained positions are processed here)
        for condition in self.conditions.iter() {
            // Neighborhood cell
            if !self.is_matching_condition(input, target_position, *condition) {
                return false;
            }
        }
        true
    }

    #[inline(always)]
    fn is_matching_condition(&self, input: &Grid, target_position: Vec2, condition: Condition) -> bool {
        let cc = condition.cell;

        // Input position
        let input_position = target_position.add(condition.position);
        let input_cell = if self.has_flag(Flag::Wrap) {
            input.get_cell(input_position.modulo(input.size()))
        } else if input.is_valid_position(input_position) {
            input.get_cell(input_position)
        } else {
            Cell::EMPTY
        };

        // Match with the input cell
        (
            // Check color
            match cc.color {
                Color::NONE => true,
                _ => input_cell.color == cc.color,
            }
        ) && (
            // Check marker
            match cc.marker {
                Marker::NONE => true,
                Marker::MISSING => input_cell.marker == Marker::NONE,
                _ => input_cell.marker == cc.marker,
            }
        )
    }

    #[inline(always)]
    fn apply_to_target_cell(&self, output: &mut Grid, target_position: Vec2) -> bool {
        let rule_output = self.output;

        let mut target = output.get_cell(target_position);
        let original = target.clone();

        if rule_output.color != Color::NONE {
            target.color = rule_output.color;
        }

        if rule_output.marker == Marker::DELETE {
            target.marker = Marker::NONE;
        } else if rule_output.marker != Marker::NONE {
            target.marker = rule_output.marker;
        }

        if target == original {
            // No change
            return false;
        }

        output.set_cell(target_position, target);
        true
    }
}
