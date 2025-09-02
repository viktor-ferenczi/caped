use crate::cap::cell::{Cell, Color, Marker, MarkerShape};
use crate::cap::vec2::Vec2;
use std::fmt::{Display, Formatter, Write};

#[derive(Debug, Clone)]
pub struct Grid {
    cells: Vec<Cell>,
    size: Vec2,
}

#[derive(Debug, Clone)]
pub struct GridStats {
    pub markers_present: [u64; 4],
    pub colors_present: u16,
}

impl Grid {
    pub const MIN_SIZE: Vec2 = Vec2 { x: 1, y: 1 };
    pub const MAX_SIZE: Vec2 = Vec2 { x: 32, y: 32 };

    pub fn create(size: Vec2, fill_value: Cell) -> Self {
        let size = Vec2::new_size(size.x, size.y);
        let count = size.x as usize * size.y as usize;

        let mut cells = Vec::<Cell>::with_capacity(count);
        cells.resize(count, fill_value);

        Self { cells, size }
    }

    pub fn from_buffer(buffer: &Vec<u8>, offset: u32) -> Result<Self, String> {
        let offset = offset as usize;
        let size = Vec2::new_size(buffer[offset] as i8, buffer[offset + 1] as i8);

        let count = size.x as usize * size.y as usize;
        let mut cells = Vec::<Cell>::with_capacity(count);

        for i in 0..count {
            let j = offset + 2 + (i << 1);
            let c = buffer[j];
            let m = buffer[j + 1];
            let cell = Cell::from_u8_pair(c, m)?;
            cells.push(cell);
        }

        Ok(Self { cells, size })
    }

    #[inline(always)]
    pub fn size(&self) -> Vec2 {
        self.size
    }

    #[inline(always)]
    pub fn cells(&self) -> &Vec<Cell> {
        &self.cells
    }

    #[inline(always)]
    pub fn cell_count(&self) -> usize {
        self.size.x as usize * self.size.y as usize
    }

    #[inline(always)]
    pub fn is_valid_position(&self, p: Vec2) -> bool {
        p.x >= 0 && p.x < self.size.x && p.y >= 0 && p.y < self.size.y
    }

    #[inline(always)]
    pub fn get_cell(&self, p: Vec2) -> Cell {
        let size = self.size;
        assert!(self.is_valid_position(p), "Invalid grid position: {p}; size: {size}");
        self.cells[(p.y as i32 * size.x as i32 + p.x as i32) as usize]
    }

    #[inline(always)]
    pub fn set_cell(&mut self, p: Vec2, c: Cell) {
        let size = self.size;
        assert!(self.is_valid_position(p), "Invalid grid position: {p}; size: {size}");
        self.cells[(p.y as i32 * size.x as i32 + p.x as i32) as usize] = c;
    }

    #[inline(always)]
    pub fn copy_cells_from(&mut self, other: &Self) {
        assert_eq!(self.size, other.size, "Cannot copy cells from a grid of different size");
        self.cells = other.cells.clone();
    }

    pub fn has_same_content(&self, other: &Grid) -> bool {
        if self.size != other.size {
            return false;
        }

        if std::ptr::eq(&self.cells, &other.cells) {
            return true;
        }

        self.cells == other.cells
    }

    #[cfg(test)]
    pub fn has_same_colors(&self, other: &Grid) -> bool {
        if self.size != other.size {
            return false;
        }

        if std::ptr::eq(&self.cells, &other.cells) {
            return true;
        }

        let count = self.cells.len();
        for i in 0..count {
            if self.cells[i].color != other.cells[i].color {
                return false;
            }
        }
        true
    }

    fn detect_empty_edges(&self) -> EmptyEdges {
        let mut e = EmptyEdges { l: true, r: true, t: true, b: true };

        let s = self.size;
        let m = s.sub(Vec2::ONE);

        assert!(s.is_valid_grid_size());

        for x in 0..s.x {
            if self.get_cell(Vec2::new(x, 0)) != Cell::EMPTY {
                e.t = false;
            }
            if self.get_cell(Vec2::new(x, m.y)) != Cell::EMPTY {
                e.b = false;
            }
        }

        for y in 0..s.y {
            if self.get_cell(Vec2::new(0, y)) != Cell::EMPTY {
                e.l = false;
            }
            if self.get_cell(Vec2::new(m.x, y)) != Cell::EMPTY {
                e.r = false;
            }
        }

        e
    }

    pub fn pad(&self) -> Option<Grid> {
        let ee = self.detect_empty_edges();
        if ee.is_there_any_occupied_edge() {
            let padded_size = Self::MAX_SIZE.min(self.size.add(ee.get_occupied_top_left()).add(ee.get_occupied_bottom_right()));
            let mut grid = Self::create(padded_size, Cell::EMPTY);
            grid.blit(self, ee.get_occupied_top_left());
            Some(grid)
        } else {
            None
        }
    }

    pub fn crop(&self) -> Option<Grid> {
        let ee = self.detect_empty_edges();
        if ee.is_there_any_empty_edge() {
            let cropped_size = Self::MIN_SIZE.max(self.size.sub(ee.get_empty_top_left()).sub(ee.get_empty_bottom_right()));
            let mut grid = Self::create(cropped_size, Cell::EMPTY);
            grid.blit(self, Vec2::neg(ee.get_empty_top_left()));
            Some(grid)
        } else {
            None
        }
    }

    fn blit(&mut self, source_grid: &Grid, offset: Vec2) {
        let s = source_grid.size;
        for y in 0..s.y {
            for x in 0..s.x {
                let source_position = Vec2::new(x, y);
                let target_position = source_position.add(offset);
                if self.is_valid_position(target_position) {
                    self.set_cell(target_position, source_grid.get_cell(source_position));
                }
            }
        }
    }

    #[inline(always)]
    pub fn collect_stats(&self) -> GridStats {
        let mut gs = GridStats {
            markers_present: [0; 4],
            colors_present: 0,
        };

        // Empty cells can always match outside the grid
        gs.record_color(Color::EMPTY);
        gs.record_marker(Marker::MISSING);

        for cell in &self.cells {
            gs.record_grid_cell(*cell);
        }

        gs
    }
}

impl GridStats {
    #[inline(always)]
    pub fn record_grid_cell(&mut self, cell: Cell) {
        self.record_color(cell.color);
        self.record_marker(cell.marker);
    }

    #[inline(always)]
    pub fn record_color(&mut self, color: Color) {
        self.colors_present |= 1u16 << color.as_u8();
    }

    #[inline(always)]
    pub fn record_marker(&mut self, marker: Marker) {
        let m = marker.as_u8();
        self.markers_present[(m >> 6) as usize] |= 1u64 << (m & 63)
    }

    #[inline(always)]
    pub fn may_rule_cell_match(&self, cell: Cell) -> bool {
        if cell.color != Color::NONE && !self.is_color_present(cell.color) {
            return false;
        }

        if cell.marker != Marker::NONE && !self.is_marker_present(cell.marker) {
            return false;
        }

        true
    }

    #[inline(always)]
    pub fn is_color_present(&self, color: Color) -> bool {
        self.colors_present & (1u16 << color.as_u8()) != 0
    }

    #[inline(always)]
    pub fn is_marker_present(&self, marker: Marker) -> bool {
        let m = marker.as_u8();
        self.markers_present[(m >> 6) as usize] & (1u64 << (m & 63)) != 0
    }
}

struct EmptyEdges {
    pub t: bool,
    pub l: bool,
    pub b: bool,
    pub r: bool,
}

impl EmptyEdges {
    #[inline(always)]
    pub fn is_there_any_empty_edge(&self) -> bool {
        self.t || self.l || self.b || self.r
    }

    #[inline(always)]
    pub fn is_there_any_occupied_edge(&self) -> bool {
        !self.t || !self.l || !self.b || !self.r
    }

    #[inline(always)]
    pub fn get_empty_top_left(&self) -> Vec2 {
        Vec2::new(if self.l { 1 } else { 0 }, if self.t { 1 } else { 0 })
    }

    #[inline(always)]
    pub fn get_empty_bottom_right(&self) -> Vec2 {
        Vec2::new(if self.r { 1 } else { 0 }, if self.b { 1 } else { 0 })
    }

    #[inline(always)]
    pub fn get_occupied_top_left(&self) -> Vec2 {
        Vec2::ONE.sub(self.get_empty_top_left())
    }

    #[inline(always)]
    pub fn get_occupied_bottom_right(&self) -> Vec2 {
        Vec2::ONE.sub(self.get_empty_bottom_right())
    }
}

impl Display for Grid {
    fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
        for y in 0..self.size.y {
            // Colors
            for x in 0..self.size.x {
                let p = Vec2::new(x, y);
                let c = self.get_cell(p).color;
                f.write_char(Color::CHARACTERS.chars().nth(c.as_u8() as usize).unwrap_or('?'))?;
                f.write_char(' ')?;
                f.write_char(' ')?;
            }

            // Spacer
            f.write_str("|  ")?;

            // Markers
            for x in 0..self.size.x {
                let p = Vec2::new(x, y);
                let m = self.get_cell(p).marker;
                match m.color() {
                    None => f.write_char(Color::CHARACTERS.chars().nth(0xf).unwrap_or('?')),
                    Some(c) => f.write_char(Color::CHARACTERS.chars().nth(c.as_u8() as usize).unwrap_or('?')),
                }?;
                match m.shape() {
                    None => f.write_char(Marker::SPECIAL_CHARACTERS.chars().nth((m.as_u8() - 250) as usize).unwrap_or('?')),
                    Some(s) => f.write_char(MarkerShape::CHARACTERS.chars().nth(s.as_u8() as usize).unwrap_or('?')),
                }?;
                f.write_char(' ')?;
            }

            f.write_char('\n')?;
        }
        Ok(())
    }
}
