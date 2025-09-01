use crate::cap::evaluation::EvaluationState;
use crate::cap::grid::Grid;
use crate::cap::matches::Matches;
use crate::cap::permutation::Permutation;
use crate::cap::rule::Rule;

#[derive(Debug)]
pub struct Record {
    pub input: Box<Grid>,
    pub output: Box<Grid>,
    pub matches: Matches,
    pub permuted_rule: Rule,
    pub permutations_applied: Vec<Permutation>,
    pub iteration_index: u32,  // An iteration is a rule application (regardless of its outcome)
    pub match_index: u32,
    pub change_index: u32,  // A step is a rule application which matches AND changes the grid
    pub node_index: u16,
    pub changed: bool,
}

impl Record {
    pub fn new(state: &EvaluationState, input: Box<Grid>, permuted_rule: &Rule, node_index: u16, changed: bool) -> Self {
        Self {
            input,
            output: state.grid.clone(),
            matches: state.matches.clone(),
            permuted_rule: permuted_rule.clone(),
            permutations_applied: state.permutation_stack.clone(),
            iteration_index: state.iteration_count,
            match_index: state.match_count,
            change_index: state.change_count,
            node_index,
            changed,
        }
    }
}
