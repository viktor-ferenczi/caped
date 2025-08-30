use crate::cap::cell::Cell;
use crate::cap::flag::Flag;
use crate::cap::grid::Grid;

#[derive(Debug)]
pub struct Rule {
    pub flags: u16, // Bits are mapped to the Flag enum, Rule is set
    pub output: Cell,
    pub neighborhood: Grid,
}

impl Rule {
    #[inline(always)]
    pub fn from_buffer(d: u64, grids: &Vec<u8>) -> Result<Self, String> {
        let flags = d as u16;
        let output = Cell::from_u16((d >> 16) as u16)?;
        let neighborhood = Grid::from_buffer(grids, (d >> 32) as u32)?;
        Ok(Self { flags, output, neighborhood })
    }

    pub fn has_flag(&self, f: Flag) -> bool {
        self.flags & f as u16 != 0
    }

    pub fn clone(&self) -> Self {
        Self {
            flags: self.flags,
            output: self.output,
            neighborhood: self.neighborhood.clone(),
        }
    }
}
