use crate::cap::flag::Flag;
use crate::cap::group::Group;
use crate::cap::rule::Rule;

#[derive(Debug)]
pub enum Node {
    Rule(Rule),
    Group(Group),
}

impl Node {
    #[inline(always)]
    pub fn from_buffer(d: u64, grids: &Vec<u8>) -> Result<Self, String> {
        let flags = d as u16;
        if flags & Flag::RuleType as u16 != 0 {
            let rule = Rule::from_buffer(d, grids)?;
            Ok(Node::Rule(rule))
        } else if flags & Flag::GroupType as u16 != 0 {
            let group = Group::from_buffer(d)?;
            Ok(Node::Group(group))
        } else {
            Err("Missing or ambiguous node type flag".into())
        }
    }
}
