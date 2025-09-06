use crate::cap::cell::Cell;
use crate::cap::flag::Flag;
use crate::cap::grid::Grid;
use crate::cap::permutation::Permutation;
use crate::cap::vec2::Vec2;
use bytemuck::{Pod, Zeroable};

#[derive(Debug, Clone)]
pub struct Rule {
    pub conditions: Vec<LocatedCell>,
    pub size: Vec2,
    pub output: Cell,
    pub flags: u16, // Bits are mapped to the Flag enum, Rule is set
}

unsafe impl Pod for LocatedCell {}
unsafe impl Zeroable for LocatedCell {}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LocatedCell {
    pub position: Vec2,
    pub cell: Cell,
}

impl Rule {
    pub fn from_buffer(d: u64, grids: &Vec<u8>) -> Result<Self, String> {
        let flags = d as u16;
        let output = Cell::from_u16((d >> 16) as u16)?;
        let neighborhood = Grid::from_buffer(grids, (d >> 32) as u32)?;
        Ok(Self::new(flags, neighborhood, output))
    }

    #[inline(always)]
    pub fn new(flags: u16, neighborhood: Grid, output: Cell) -> Self {
        let size = neighborhood.size();
        let conditions = neighborhood.to_conditions();
        Self { conditions, size, output, flags }
    }

    pub fn get_neighborhood(&self) -> Grid {
        let mut grid = Grid::create(self.size, Cell::UNCONSTRAINED);
        let target_position = self.size.shr(1);
        for condition in self.conditions.iter() {
            grid.set_cell(target_position.add(condition.position), condition.cell);
        }
        grid
    }

    #[inline(always)]
    pub fn has_flag(&self, f: Flag) -> bool {
        self.flags & f as u16 != 0
    }

    #[inline(always)]
    pub fn apply_permutations(&mut self, permutations: &Vec<Permutation>) {
        for permutation in permutations.iter() {
            self.apply_permutation(permutation);
        }
    }

    #[inline(always)]
    pub fn apply_permutation(&mut self, permutation: &Permutation) {
        if permutation.is_identity() {
            return;
        }

        self.output = permutation.permute_cell(self.output);

        let nb = &mut self.conditions;
        let count = nb.len();
        for i in 0..count {
            nb[i] = permutation.permute_condition(nb[i]);
        }
    }
}

impl Grid {
    pub fn to_conditions(&self) -> Vec<LocatedCell> {
        let mut conditions = Vec::<LocatedCell>::with_capacity(self.cell_count());
        let s = self.size();
        let h = s.shr(1);
        for y in 0..s.y {
            for x in 0..s.x {
                let position = Vec2::new(x, y);
                let cell = self.get_cell(position);
                if cell != Cell::UNCONSTRAINED {
                    conditions.push(LocatedCell { position: position.sub(h), cell });
                }
            }
        }
        conditions
    }
}
