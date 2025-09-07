use std::fmt::{Display, Formatter};

#[repr(C, packed)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Vec2 {
    pub x: i8,
    pub y: i8,
}

impl Vec2 {
    // pub const ZERO: Self = Self { x: 0, y: 0 };
    pub const ONE: Self = Self { x: 1, y: 1 };

    #[inline(always)]
    pub fn new(x: i8, y: i8) -> Self {
        Self { x, y }
    }

    #[inline(always)]
    pub fn new_size(x: i8, y: i8) -> Self {
        assert!(x > 0 && x <= 32 && y > 0 && y <= 32, "Invalid grid size: ({x}, {y})");
        Self { x, y }
    }

    #[inline(always)]
    pub fn is_valid_grid_size(self) -> bool {
        self.x > 0 && self.x <= 32 && self.y > 0 && self.y <= 32
    }

    #[inline(always)]
    pub fn min(self, v: Vec2) -> Self {
        Self {
            x: if self.x < v.x { self.x } else { v.x },
            y: if self.y < v.y { self.y } else { v.y },
        }
    }

    #[inline(always)]
    pub fn max(self, v: Vec2) -> Self {
        Self {
            x: if self.x > v.x { self.x } else { v.x },
            y: if self.y > v.y { self.y } else { v.y },
        }
    }

    #[inline(always)]
    pub fn add(self, v: Vec2) -> Self {
        Self {
            x: self.x + v.x,
            y: self.y + v.y,
        }
    }

    #[inline(always)]
    pub fn sub(self, v: Vec2) -> Self {
        Self {
            x: self.x - v.x,
            y: self.y - v.y,
        }
    }

    #[inline(always)]
    pub fn modulo(self, v: Vec2) -> Self {
        assert!(v.x != 0 && v.y != 0, "Invalid divisor in modulo operation (must not have any zero component)");

        let x = self.x % v.x;
        let y = self.y % v.y;

        Self {
            x: if x >= 0 { x } else { x + v.x },
            y: if y >= 0 { y } else { y + v.y },
        }
    }

    #[inline(always)]
    pub fn shr(self, bits: usize) -> Self {
        Self {
            x: self.x >> bits,
            y: self.y >> bits,
        }
    }

    #[inline(always)]
    pub fn neg(self) -> Self {
        Self { x: -self.x, y: -self.y }
    }
}

impl Display for Vec2 {
    fn fmt(&self, f: &mut Formatter<'_>) -> Result<(), std::fmt::Error> {
        write!(f, "({}, {})", self.x, self.y)
    }
}
