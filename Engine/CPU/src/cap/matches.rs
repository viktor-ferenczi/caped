use crate::cap::vec2::Vec2;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Matches {
    pub bitmap: [u32; 32],
}

impl Matches {
    pub fn new() -> Self {
        Self {
            bitmap: [0; 32],
        }
    }

    pub fn clear(&mut self) {
        self.bitmap.fill(0);
    }

    #[inline(always)]
    pub fn mark(&mut self, p: Vec2) {
        self.mark_xy(p.x, p.y)
    }

    #[inline(always)]
    pub fn mark_xy(&mut self, x: i8, y: i8) {
        assert!(x >= 0 && x < 32 && y >= 0 && y < 32);
        self.bitmap[y as usize] |= 1 << x;
    }
}
