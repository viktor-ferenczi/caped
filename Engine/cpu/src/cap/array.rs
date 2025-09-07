use crate::cap::cell::Cell;
use crate::cap::grid::Grid;
use crate::cap::rule::Rule;
use crate::cap::vec2::Vec2;

pub const ARRAY_PADDING: u16 = 0xfb0b;

impl Grid {
    // FIXME: Consider using the array directly as a backing buffer for grids instead of copying

    pub fn copy_to_array(&self, a: &mut [u16], m: i8) {
        let gs = self.size();
        let of = Vec2::new(m, m).sub(gs).shr(1);
        self.cells_to_array(a, m, of);
    }

    fn cells_to_array(&self, a: &mut [u16], m: i8, of: Vec2) {
        let gs = self.size;
        let stride = m as usize;
        let mut row = of.y as usize * stride + of.x as usize;
        for y in 0..gs.y {
            for x in 0..gs.x {
                let p = Vec2::new(x, y);
                a[row + x as usize] = self.get_cell(p).as_u16();
            }
            row += stride;
        }
    }

    pub fn from_array(a: &[u16], m: i8) -> Result<(Grid, Vec2), String> {
        let gs = Self::detect_grid_size(a, m);
        let of = Vec2::new(m, m).sub(gs).shr(1);
        let cells = Self::cells_from_array(a, m, gs, of)?;
        Ok((Self { cells, size: gs }, of))
    }

    fn detect_grid_size(a: &[u16], m: i8) -> Vec2 {
        let stride = m as usize;
        let c = Vec2::new(m, m).shr(1);

        // Extend a "plus" from the center and increase the size until padding is found

        let mut s = Vec2::ONE;

        for x in c.x + 1..m {
            if a[c.y as usize * stride + x as usize] == ARRAY_PADDING {
                break;
            }
            s.x += 1;
        }

        for x in 1..=c.x {
            if a[c.y as usize * stride + (c.x - x) as usize] == ARRAY_PADDING {
                break;
            }
            s.x += 1;
        }

        for y in c.y + 1..m {
            if a[y as usize * stride + c.x as usize] == ARRAY_PADDING {
                break;
            }
            s.y += 1;
        }

        for y in 1..=c.y {
            if a[(c.y - y) as usize * stride + c.x as usize] == ARRAY_PADDING {
                break;
            }
            s.y += 1;
        }

        s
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
