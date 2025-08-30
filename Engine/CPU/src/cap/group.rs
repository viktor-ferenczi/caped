use crate::cap::flag::Flag;

#[repr(C, packed)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Group {
    pub flags: u16, // Bits are mapped to the Flag enum, Group is set, only the Repeat flag is used
    pub permutations: u16,
    pub children: u16,
    pub permutation_count: u8,
    pub child_count: u8,
}

impl Group {
    #[inline(always)]
    pub fn from_buffer(d: u64) -> Result<Self, String> {
        // It should compile to a single u64 MOV
        Ok(Self {
            flags: d as u16,
            permutations: (d >> 16) as u16,
            children: (d >> 32) as u16,
            permutation_count: (d >> 48) as u8,
            child_count: (d >> 56) as u8,
        })
    }

    pub fn has_flag(&self, f: Flag) -> bool {
        self.flags & f as u16 != 0
    }
}
