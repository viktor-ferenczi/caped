// Serialization to/from arrays

use crate::cap::cell::Cell;
use crate::cap::grid::Grid;
use crate::cap::rule::Rule;
use crate::cap::vec2::Vec2;

pub const ARRAY_PADDING: u16 = 0xfb0b;

impl Grid {
    // FIXME: Instead of having these conversions the following would work more efficiently:
    // 1. Make a trait for the Grid struct
    // 2. Create an ArrayGrid struct implementing the same trait, but using part of the array as the buffer
    // 3. Modify the pad/crop operations to be in-place.
    // 4. Replace buffer swap with recording the target changes, then playing them back into the array. (No back buffer.)
    // Lightspeed!
    
    // Grid are top-left aligned in the array.
    pub fn to_array_top_left_aligned(&self, a: &mut [u16], max_size: i8) {
        a.fill(ARRAY_PADDING);
        let sz = self.size();
        let mut s: usize = 0;
        for y in 0..sz.y {
            for x in 0..sz.x {
                a[max_size as usize * y as usize + x as usize] = self.cells[s].as_u16();
                s += 1;
            }
        }
    }

    pub fn from_array_top_left_aligned(a: &[u16], max_size: i8) -> Result<Grid, String> {
        let size = Self::detect_grid_size_top_left_aligned(a, max_size);
        let cells = Self::cells_from_array(a, max_size, size, Vec2::ZERO)?;
        Ok(Self { cells, size })
    }

    fn detect_grid_size_top_left_aligned(a: &[u16], max_size: i8) -> Vec2 {
        let mut m = Vec2::ZERO;

        for x in 1..max_size {
            if a[x as usize] == ARRAY_PADDING {
                break;
            }
            m.x = x;
        }

        for y in 1..max_size {
            if a[y as usize * max_size as usize] == ARRAY_PADDING {
                break;
            }
            m.y = y;
        }

        m.add(Vec2::ONE)
    }

    // Neighborhoods are center aligned in the array. The center (target cell) is at:
    // 16x16 grid => (7, 7)
    // 32x32 grid => (15, 15)
    pub fn from_array_center_aligned(a: &[u16], max_size: i8) -> Result<Grid, String> {
        let ms = Vec2::new(max_size, max_size);
        let size = Self::detect_grid_size_center_aligned(max_size, a);
        let half_size = size.shr(1);
        let center = ms.sub(Vec2::ONE).shr(1);
        let offset = center.sub(half_size);
        let cells = Self::cells_from_array(a, max_size, size, offset)?;
        Ok(Self { cells, size })
    }

    fn detect_grid_size_center_aligned(max_size: i8, a: &[u16]) -> Vec2 {
        let mut s = 1;
        for x in ((max_size >> 1) + 1)..max_size {
            let c = a[x as usize * (max_size as usize + 1)];
            if c == ARRAY_PADDING {
                break;
            }
            s += 2;
        }
        Vec2::new(s, s)
    }

    fn cells_from_array(a: &[u16], max_size: i8, size: Vec2, offset: Vec2) -> Result<Vec<Cell>, String> {
        let area = size.x as usize * size.y as usize;
        let mut cells = Vec::<Cell>::with_capacity(area);
        let mut row: usize = offset.y as usize * max_size as usize + offset.x as usize;
        for _ in 0..size.y {
            for x in 0..size.x {
                cells.push(Cell::from_u16(a[row + x as usize])?);
            }
            row += max_size as usize;
        }
        Ok(cells)
    }
}

impl Rule {
    pub(crate) fn from_array(a: u32, nb: Grid) -> Result<Self, String> {
        Ok(Self {
            conditions: nb.to_conditions(),
            size: nb.size,
            output: Cell::from_u16(a as u16)?,
            flags: (a >> 16) as u16,
        })
    }
}
