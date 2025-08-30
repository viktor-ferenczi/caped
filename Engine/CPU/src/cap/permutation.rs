use crate::cap::cell::Cell;

#[repr(transparent)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Orientation(u8);

impl Orientation {
    #[inline(always)]
    pub fn from_u8(value: u8) -> Result<Self, String> {
        if value < 8 {
            Ok(Orientation(value))
        } else {
            Err("Invalid orientation value".into())
        }
    }

    #[inline(always)]
    pub fn as_u8(self) -> u8 {
        self.0
    }

    #[inline(always)]
    pub fn is_identity(self) -> bool {
        self.0 == 0
    }
}

#[repr(C, packed)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Permutation {
    pub from: Cell,
    pub to: Cell,
    pub orientation: Orientation,
}

impl Permutation {
    #[inline(always)]
    pub fn from_buffer(d: u64) -> Result<Self, String> {
        let from = Cell::from_u16(d as u16)?;
        let to = Cell::from_u16((d >> 16) as u16)?;
        let orientation = Orientation::from_u8((d >> 32) as u8)?;
        Ok(Permutation { from, to, orientation })
    }
}
