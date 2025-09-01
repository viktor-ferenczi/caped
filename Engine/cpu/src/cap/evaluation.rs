use crate::cap::cell::{Cell, Color, Marker};
use crate::cap::evaluation::EvaluationResult::{MaxDepthExceeded, MaxIterationsReached, MaxStepsReached};
use crate::cap::flag::Flag;
use crate::cap::grid::{Grid, GridStats};
use crate::cap::group::Group;
use crate::cap::matches::Matches;
use crate::cap::node::Node;
use crate::cap::permutation::Permutation;
use crate::cap::program::Program;
use crate::cap::rule::{Condition, Rule};
use crate::cap::step::Step;
use crate::cap::vec2::Vec2;
use std::cmp::min;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EvaluationOptions {
    pub max_steps: u32,
    pub max_repetitions: u16,
    pub max_depth: u16,
    pub max_iterations: u32,
    pub record_steps: bool,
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
    pub steps: Vec<Step>,
    pub step_count: u32,
    pub iteration_count: u32,
}

impl EvaluationState {
    pub fn new(input: Grid, options: EvaluationOptions) -> Self {
        Self {
            options,
            grid: Box::new(input),
            result: EvaluationResult::Running,
            matches: Matches::new(),
            permutation_stack: Vec::with_capacity(options.max_depth as usize),
            steps: Vec::with_capacity(min(1024, options.max_steps) as usize),
            step_count: 0,
            iteration_count: 0,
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
            let checkpoint_step_count = state.step_count;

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
            if state.step_count == checkpoint_step_count || state.grid.has_same_content(&checkpoint_grid) {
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
                rule.apply(state, node_index)
            } else {
                let mut permuted_rule = rule.clone();
                permuted_rule.apply_permutations(&state.permutation_stack);
                permuted_rule.apply(state, node_index)
            };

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
    pub fn apply(&self, state: &mut EvaluationState, node_index: u16) -> bool {
        state.iteration_count += 1;
        if state.iteration_count >= state.options.max_iterations {
            state.result = MaxIterationsReached;
        }

        // Debug/UI recording
        let record = state.options.record_steps || self.has_flag(Flag::RecordSteps);
        if record {
            state.matches.clear();
        }

        // Input check
        let input = &state.grid;
        assert!(input.size().is_valid_grid_size());
        let input_stats = input.collect_stats();
        let may_match = self.broad_input_check(input_stats);
        if !may_match {
            return false;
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
                output = Box::new(grid);
                changed = true;
            }
        }
        if crop {
            if let Some(grid) = output.crop() {
                output = Box::new(grid);
                changed = true;
            }
        }

        // If not changed, then it counts as an iteration, but not as a step
        if !changed {
            // The current grid has NOT CHANGED
            return false;
        }

        // Debug/UI recording
        if record {
            state.steps.push(Step {
                input: input.clone(),
                output: output.clone(),
                matches: state.matches.clone(),
                permuted_rule: self.clone(),
                permutations_applied: state.permutation_stack.clone(),
                node_index,
            });
        }

        // Store the output grid as the current one
        state.grid = output;

        // Step counting
        state.step_count += 1;
        if state.step_count >= state.options.max_steps {
            state.result = MaxStepsReached;
        }

        // The current grid HAS CHANGED
        true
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
        let mut input_position = target_position.add(condition.position);
        if self.has_flag(Flag::Wrap) {
            input_position = input_position.modulo(input.size());
        } else if !input.is_valid_position(input_position) {
            // Cells outside the input grid are considered as empty
            return cc == Cell::EMPTY;
        }

        // Match with the input cell
        let i = input.get_cell(input_position);
        (
            // Check color
            match cc.color {
                Color::NONE => true,
                _ => i.color == cc.color,
            }
        ) && (
            // Check marker
            match cc.marker {
                Marker::NONE => true,
                Marker::MISSING => i.marker == Marker::NONE,
                _ => i.marker == cc.marker,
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
