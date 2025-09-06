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
use crate::cap::swap_buffer::SwapBuffer;
use crate::cap::vec2::Vec2;
use std::cmp::min;
use std::time::{Duration, Instant};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EvaluationOptions {
    pub max_iterations: u32,
    pub max_steps: u32,
    pub max_repetitions: u16,
    pub max_depth: u16,
    pub max_grid_size: Vec2,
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

    // Use a swap buffer of two grids to avoid allocation on rule application
    // Allocation still happens after grid resizing and for each group, but not for each rule.
    pub buffer: SwapBuffer,

    // The program runs at least the result is Running
    pub result: EvaluationResult,

    // Runtime evaluation data
    pub matches: Matches,
    pub permutation_stack: Vec<Permutation>,

    // Recording and statistics
    pub recording: Vec<Record>,
    pub iteration_count: u32,
    pub match_count: u32,
    pub change_count: u32,

    // Timing for benchmarks
    started: Instant,
    pub duration: Duration,
}

impl EvaluationState {
    pub fn new(input: Grid, options: EvaluationOptions) -> Self {
        let buffer_size = if options.allow_recording { min(1024, options.max_steps) } else { 0 };
        let recording = Vec::with_capacity(buffer_size as usize);

        Self {
            options,
            buffer: SwapBuffer::new(input),
            result: EvaluationResult::Running,
            matches: Matches::new(),
            permutation_stack: Vec::with_capacity(1 + options.max_depth as usize),
            recording,
            iteration_count: 0,
            match_count: 0,
            change_count: 0,
            started: Instant::now(),
            duration: Duration::new(0, 0),
        }
    }
}

impl Program {
    pub fn run(&self, state: &mut EvaluationState) {
        if let Some(root) = self.try_get_group(0) {
            state.started = Instant::now();
            self.apply_group(root, state, 0);
            state.duration = Instant::now() - state.started;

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
            // But it may still mean that some rules inside are making changes with no net effect.
            // Therefore, we cannot detect halting by the change count, we must check the grid contents.
            // However, the change count can still be used to optimize out the actual cell level check.
            // We must clone the input grid here, because groups can be nested. FIXME: Use a Grid pool
            let checkpoint_grid = if repeat { Some(state.buffer.current().clone()) } else { None };
            let checkpoint_change_count = state.change_count;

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
            if state.change_count == checkpoint_change_count || state.buffer.current().has_same_content(&checkpoint_grid.expect("Has a value if repeat is true")) {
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

    fn apply_rule(&self, rule: &Rule, state: &mut EvaluationState, rule_index: u16) {
        // Rule repetition
        let repeat = rule.has_flag(Flag::Repeat);
        for _ in 0..state.options.max_repetitions {
            // Apply the rule, while also considering the current stack of rule permutations
            let changed_or_resized = if state.permutation_stack.is_empty() {
                rule.apply_with_recording(state, rule_index)
            } else {
                let mut permuted_rule = rule.clone();
                permuted_rule.apply_permutations(&state.permutation_stack);
                permuted_rule.apply_with_recording(state, rule_index)
            };

            // Count iterations and enforce limit
            // IMPORTANT: Count iterations AFTER rule application.
            // This is required by the recording, otherwise the iteration_index would be one off.
            state.iteration_count += 1;
            if state.iteration_count >= state.options.max_iterations {
                state.result = MaxIterationsReached;
            }

            if !changed_or_resized {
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
    pub fn apply_with_recording(&self, state: &mut EvaluationState, rule_index: u16) -> bool {
        // Optional recording for debugging and to provide data for a UI (lowers performance)
        let record_match = self.has_flag(Flag::RecordMatch);
        let record_change = self.has_flag(Flag::RecordChange);
        let record = state.options.allow_recording && (record_match || record_change);
        if record {
            state.matches.clear()
        }

        let (matched, changed, resized) = self.apply(state);

        // Record if enabled, this must be done before increasing the counts,
        // otherwise the indices recorded would be off by one.
        // Recording must happen before the buffers are swapped,
        // because it needs both the input and the output of the rule application.
        if record && ((record_match && matched) || (record_change && (changed || resized))) {
            state.recording.push(Record::new(state, self, rule_index, matched, changed, resized));
        }

        // Make the output grid the current one (swap buffer logic) if its size or contents differ from the input
        if changed || resized {
            state.buffer.swap();
        }

        if matched {
            // Count matches (not individual matching cells)
            state.match_count += 1;
        }

        if changed || resized {
            // Count changes and enforce limit
            state.change_count += 1;
            if state.change_count >= state.options.max_steps {
                state.result = MaxStepsReached;
            }
        }

        changed || resized
    }

    pub fn apply(&self, state: &mut EvaluationState) -> (bool, bool, bool) {
        // Broad check whether the rule can match at all anywhere on the input grid
        let input_stats = state.buffer.current().collect_stats();
        let may_match = self.broad_match(input_stats);

        // Exact match only if the possibility of a match could not be excluded
        let (matched, changed) = if may_match {
            state.buffer.with_buffers(|input, output| self.exact_match(input, output, &mut state.matches))
        } else {
            (false, false)
        };

        // Resize (pad and crop) as specified, even if there has been no matches (by design)
        let resized = self.apply_resize(state);

        (matched, changed, resized)
    }

    fn apply_resize(&self, state: &mut EvaluationState) -> bool {
        let pad = self.has_flag(Flag::Pad);
        let crop = self.has_flag(Flag::Crop);
        if !pad && !crop {
            return false;
        }

        // Returns true if the grid has been resized
        state.buffer.process_output(|output| {
            if crop {
                if let Some(cropped_output) = output.crop() {
                    assert!(cropped_output.size().is_valid_grid_size());
                    return Some(cropped_output);
                }
                return None;
            }

            if let Some(padded_output) = output.pad(state.options.max_grid_size) {
                assert!(padded_output.size().is_valid_grid_size());
                Some(padded_output)
            } else {
                None
            }
        })
    }

    #[inline(always)]
    fn exact_match(&self, input: &Grid, output: &mut Grid, matches: &mut Matches) -> (bool, bool) {
        // Flags
        let invert = self.has_flag(Flag::Invert);
        let single = self.has_flag(Flag::Single);

        // Need to find the matches and keep notice of any changes made to the target grid
        let mut matched = false;
        let mut changed = false;

        // Loop over the target cells
        assert_eq!(input.size(), output.size(), "The input and output grids must be of the same size");
        let target_size = input.size();
        for ty in 0..target_size.y {
            for tx in 0..target_size.x {
                let target_position = Vec2::new(tx, ty);
                let found = self.is_matching(input, target_position);
                if found != invert {
                    matched = true;
                    changed = self.apply_to_target_cell(output, target_position) || changed;
                    // Matches are collected, even if recording is disabled.
                    // This is to support the batch interface with match information.
                    // It is a very cheap operation anyway, so basically there is no overhead.
                    matches.mark(target_position);
                    if single {
                        break;
                    }
                }
            }
            if single && matched {
                break;
            }
        }
        (matched, changed)
    }

    #[inline(always)]
    fn broad_match(&self, gs: GridStats) -> bool {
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
