use crate::cap::group::Group;
use crate::cap::node::Node;
use crate::cap::permutation::Permutation;

#[derive(Debug)]
pub struct Program {
    pub nodes: Vec<Node>,
    pub permutations: Vec<Permutation>,
    pub children: Vec<u16>,
}

impl Program {
    #[inline(always)]
    pub fn get_child_node_index(&self, index: u16) -> u16 {
        self.children[index as usize]
    }

    #[inline(always)]
    pub fn get_permutation(&self, index: u16) -> Permutation {
        self.permutations[index as usize]
    }

    #[inline(always)]
    pub fn get_node(&self, index: u16) -> &Node {
        &self.nodes[index as usize]
    }

    #[inline(always)]
    pub fn try_get_group(&self, index: u16) -> Option<&Group> {
        match &self.nodes[index as usize] {
            Node::Rule(_) => None,
            Node::Group(group) => Some(group),
        }
    }
}
