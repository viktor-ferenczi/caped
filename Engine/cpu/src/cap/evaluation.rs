use crate::cap::cell::{Cell, Color, Marker};
use crate::cap::evaluation::EvaluationResult::{MaxDepthExceeded, MaxIterationsReached, MaxStepsReached};
use crate::cap::flag::Flag;
use crate::cap::grid::{Grid, Sparse};
use crate::cap::group::Group;
use crate::cap::matches::Matches;
use crate::cap::node::Node;
use crate::cap::permutation::Permutation;
use crate::cap::program::Program;
use crate::cap::rule::Rule;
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

    pub(crate) fn has_halted(&self) -> bool {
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

    // Optimization: Below this density the neighborhood is considered to be sparse
    const NEIGHBORHOOD_DENSITY_THRESHOLD: f32 = 0.5;

    fn apply_rule(&self, rule: &Rule, state: &mut EvaluationState, node_index: u16) {
        let rule = if state.permutation_stack.is_empty() {
            rule
        } else {
            &rule.apply_permutation_stack(&state.permutation_stack)
        };

        // Optimization: Store sparse neighborhoods in a more efficient layout
        // This happens AFTER the permutations are applied, because orientation can change it.
        // FIXME: Optimize further by caching the sparse information for the grid by orientation.
        let sparse_neighborhood = rule.neighborhood.sparse(Cell::UNCONSTRAINED, Self::NEIGHBORHOOD_DENSITY_THRESHOLD);

        // Rule repetition
        let repeat = rule.has_flag(Flag::Repeat);
        for _ in 0..state.options.max_repetitions {
            if !rule.apply(state, node_index, &sparse_neighborhood) {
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
    pub fn apply_permutation_stack(&self, permutation_stack: &Vec<Permutation>) -> Rule {
        let mut effective_rule = self.clone();
        for permutation in permutation_stack.iter() {
            permutation.apply(&mut effective_rule);
        }
        effective_rule
    }

    pub fn apply(&self, state: &mut EvaluationState, node_index: u16, sparse_neighborhood: &Option<Sparse>) -> bool {
        state.iteration_count += 1;
        if state.iteration_count >= state.options.max_iterations {
            state.result = MaxIterationsReached;
        }

        // Debug/UI recording
        let record = state.options.record_steps || self.has_flag(Flag::RecordSteps);
        if record {
            state.matches.clear();
        }

        // Grids
        let input = &state.grid;
        assert!(input.size().is_valid_grid_size());
        let mut output = input.clone();

        // Flags
        let invert = self.has_flag(Flag::Invert);
        let single = self.has_flag(Flag::Single);

        // Need to find the matches and keep notice of any changes made to the target grid
        let mut matched = false;
        let mut changed = false;

        // Loop over the target cells
        let ts = input.size();
        for ty in 0..ts.y {
            for tx in 0..ts.x {
                let tp = Vec2::new(tx, ty);

                let matching = if let Some(sparse) = sparse_neighborhood {
                    self.is_matching_sparse(&self.neighborhood, sparse, input, tp)
                } else {
                    self.is_matching(&self.neighborhood, input, tp)
                };

                if matching != invert {
                    matched = true;
                    changed = self.apply_to_target_cell(&mut output, tp) || changed;
                    if record {
                        state.matches.mark(tp);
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
    fn is_matching(&self, nb: &Grid, input: &Grid, tp: Vec2) -> bool {
        // Loop over the rule cells (naive approach, will be optimized)
        let is = input.size();
        let ns = nb.size();
        let op = tp.sub(ns.shr(1));
        for ny in 0..ns.y {
            for nx in 0..ns.x {
                // Neighborhood cell
                let np = Vec2::new(nx, ny);
                let n = nb.get_cell(np);
                if n == Cell::UNCONSTRAINED {
                    continue;
                }
                if !self.is_matching_cell(input, is, op, np, n) {
                    return false;
                }
            }
        }
        true
    }

    #[inline(always)]
    fn is_matching_sparse(&self, nb: &Grid, sparse: &Sparse, input: &Grid, tp: Vec2) -> bool {
        // Loop over the rule cells (naive approach, will be optimized)
        let is = input.size();
        let ns = nb.size();
        let op = tp.sub(ns.shr(1));
        for sc in sparse.occupied_cells.iter() {
            // Neighborhood cell
            let np = sc.position;
            if !self.is_matching_cell(input, is, op, np, sc.cell) {
                return false;
            }
        }
        true
    }

    #[inline(always)]
    fn is_matching_cell(&self, input: &Grid, is: Vec2, op: Vec2, np: Vec2, n: Cell) -> bool {
        // Input position
        let mut ip = op.add(np);
        if self.has_flag(Flag::Wrap) {
            ip = ip.modulo(is);
        } else if !input.is_valid_position(ip) {
            // Cells outside the input grid are considered as empty
            return n == Cell::EMPTY;
        }

        // Match with the input cell
        let i = input.get_cell(ip);
        (
            // Check color
            match n.color {
                Color::NONE => true,
                _ => i.color == n.color,
            }
        ) && (
            // Check marker
            match n.marker {
                Marker::NONE => true,
                Marker::MISSING => !i.marker.is_present(),
                _ => i.marker == n.marker,
            }
        )
    }

    #[inline(always)]
    fn apply_to_target_cell(&self, output: &mut Grid, tp: Vec2) -> bool {
        let o = self.output;

        let mut t = output.get_cell(tp);
        let original = t.clone();

        if o.color != Color::NONE {
            t.color = o.color;
        }

        if o.marker == Marker::DELETE {
            t.marker = Marker::NONE;
        } else if o.marker != Marker::NONE {
            t.marker = o.marker;
        }

        if t == original {
            // No change
            return false;
        }

        output.set_cell(tp, t);
        true
    }
}

impl Permutation {
    #[inline(always)]
    pub fn apply(&self, rule: &mut Rule) {
        let (m1, m2) = (self.from.marker, self.to.marker);
        let (c1, c2) = (self.from.color, self.to.color);
        let o = self.orientation;

        let affects_marker = m1.is_present() && m2.is_present() && m1 != m2;
        let affects_color = c1.is_present() && c2.is_present() && c1 != c2;

        if !affects_marker && !affects_color && o.is_identity() {
            return;
        }

        rule.neighborhood = rule.neighborhood.clone();

        if affects_marker {
            let s1 = m1.shape().unwrap();
            let s2 = m2.shape().unwrap();
            rule.output.marker = Grid::swap_marker_shape(rule.output.marker, s1, s2);
            rule.neighborhood.swap_marker_shapes(s1, s2);
        }

        if affects_color {
            rule.output.color = Grid::swap_color(rule.output.color, c1, c2);
            rule.output.marker = Grid::swap_marker_color(rule.output.marker, c1, c2);
            rule.neighborhood.swap_colors(c1, c2);
            rule.neighborhood.swap_marker_colors(c1, c2);
        }

        if !o.is_identity() {
            rule.neighborhood.reorient(o);
            rule.neighborhood.reorient_markers(o);
            rule.output.marker = Grid::reorient_marker(rule.output.marker, o).unwrap_or(rule.output.marker);
        }
    }
}
