use crate::cap::grid::Grid;
use crate::cap::matches::Matches;
use crate::cap::permutation::Permutation;
use crate::cap::rule::Rule;

#[derive(Debug)]
pub struct Step {
    pub input: Box<Grid>,
    pub output: Box<Grid>,
    pub matches: Matches,
    pub permuted_rule: Rule,
    pub permutations_applied: Vec<Permutation>,
    pub node_index: u16,
}
