use crate::cap::cell::{Cell, Color, Marker, MarkerShape};
use crate::cap::permutation::Orientation;
use crate::cap::vec2::Vec2;

#[derive(Debug, Clone)]
pub struct Grid {
    cells: Vec<Cell>,
    size: Vec2,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SparseCell {
    pub position: Vec2,
    pub cell: Cell,
}

#[derive(Debug, Clone)]
pub struct Sparse {
    pub occupied_cells: Vec<SparseCell>,
    pub density: f32,
    pub occupied_count: u16,
    pub empty: Cell,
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

    pub fn has_same_content(&self, other: &Grid) -> bool {
        if self.size != other.size {
            return false;
        }

        if std::ptr::eq(&self.cells, &other.cells) {
            return true;
        }

        self.cells == other.cells
    }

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

    pub fn reorient(&mut self, o: Orientation) {
        let v = o.as_u8();
        match v {
            0 => {
                // Identity
            }
            1 => {
                // CW 90'
                self.transpose();
                self.mirror_x();
            }
            2 => {
                // CW 180'
                self.mirror_x();
                self.mirror_y();
            }
            3 => {
                // CW 270'
                self.transpose();
                self.mirror_y();
            }
            4 => {
                // Mirror X
                self.mirror_x();
            }
            5 => {
                // Mirror X + CW 90'
                self.transpose();
                self.mirror_x();
                self.mirror_y();
            }
            6 => {
                // Mirror X + CW 180'
                self.mirror_y();
            }
            7 => {
                // Mirror X + CW 270'
                self.transpose();
            }
            _ => panic!("Invalid orientation value: {v}"),
        }
    }

    fn transpose(&mut self) {
        let s = self.size;
        assert_eq!(s.x, s.y, "Transpose works only on square shaped grids");

        for y in 0..s.y {
            for x in 0..s.x {
                if x <= y {
                    // Process only half of the grid, otherwise it will flip everything back!
                    continue;
                }

                let ap = Vec2::new(x, y);
                let bp = Vec2::new(y, x);

                let ac = self.get_cell(ap);
                let bc = self.get_cell(bp);

                self.set_cell(ap, bc);
                self.set_cell(bp, ac);
            }
        }
    }

    fn mirror_x(&mut self) {
        let s = self.size;
        let m = s.x - 1;
        let h = s.x >> 1;

        for y in 0..s.y {
            // Process only half of the grid, otherwise it will flip everything back!
            for x in 0..h {
                let ap = Vec2::new(x, y);
                let bp = Vec2::new(m - x, y);

                let ac = self.get_cell(ap);
                let bc = self.get_cell(bp);

                self.set_cell(ap, bc);
                self.set_cell(bp, ac);
            }
        }
    }

    fn mirror_y(&mut self) {
        let s = self.size;
        let m = s.y - 1;
        let h = s.y >> 1;

        for y in 0..h {
            for x in 0..s.x {
                let ap = Vec2::new(x, y);
                let bp = Vec2::new(x, m - y);

                let ac = self.get_cell(ap);
                let bc = self.get_cell(bp);

                self.set_cell(ap, bc);
                self.set_cell(bp, ac);
            }
        }
    }

    // Keep this in sync with what is printed out by draw_grid_cells.py
    #[rustfmt::skip]
    const MARKER_ROTATIONS: [u8; 200] = [
    	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 11, 10, 15, 17, 14, 16, 19, 18, 20, 22, 21, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10, 13, 12, 17, 16, 15, 14, 18, 19, 20, 21, 22, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 12, 10, 11, 16, 14, 17, 15, 19, 18, 20, 22, 21, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10, 12, 13, 15, 14, 17, 16, 18, 19, 20, 22, 21, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 12, 11, 10, 17, 15, 16, 14, 19, 18, 20, 21, 22, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 12, 16, 17, 14, 15, 18, 19, 20, 22, 21, 23, 24,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 10, 11, 14, 16, 15, 17, 19, 18, 20, 21, 22, 23, 24,
    ];

    #[inline(always)]
    pub fn reorient_marker(m: Marker, o: Orientation) -> Option<Marker> {
        let c = m.color()?;
        let s = m.shape()?;
        let r = MarkerShape::new(Self::MARKER_ROTATIONS[(o.as_u8() * 25 + s.as_u8()) as usize])?;
        Some(Marker::from_shape_and_color(r, c))
    }

    pub fn reorient_markers(&mut self, o: Orientation) {
        let count = self.cell_count() as usize;
        for i in 0..count {
            let mut cell = self.cells[i];
            let original = cell;
            if let Some(marker) = Self::reorient_marker(cell.marker, o) {
                cell.marker = marker;
                if cell != original {
                    self.cells[i] = cell;
                }
            }
        }
    }

    pub fn swap_marker_colors(&mut self, c1: Color, c2: Color) {
        let count = self.cell_count() as usize;
        for i in 0..count {
            let mut cell = self.cells[i];
            let original = cell;
            cell.marker = Self::swap_marker_color(cell.marker, c1, c2);
            if cell != original {
                self.cells[i] = cell;
            }
        }
    }

    pub fn swap_marker_shapes(&mut self, s1: MarkerShape, s2: MarkerShape) {
        let count = self.cell_count() as usize;
        for i in 0..count {
            let mut cell = self.cells[i];
            let original = cell;
            cell.marker = Self::swap_marker_shape(cell.marker, s1, s2);
            if cell != original {
                self.cells[i] = cell;
            }
        }
    }

    pub fn swap_colors(&mut self, c1: Color, c2: Color) {
        let count = self.cell_count() as usize;
        for i in 0..count {
            let mut cell = self.cells[i];
            let original = cell;
            cell.color = Self::swap_color(cell.color, c1, c2);
            if cell != original {
                self.cells[i] = cell;
            }
        }
    }

    #[inline(always)]
    pub fn swap_marker_shape(m: Marker, s1: MarkerShape, s2: MarkerShape) -> Marker {
        if !m.is_present() {
            return m;
        }

        let s = m.shape().unwrap();
        let c = m.color().unwrap();

        if s == s1 {
            return Marker::from_shape_and_color(s2, c);
        }

        if s == s2 {
            return Marker::from_shape_and_color(s1, c);
        }

        m
    }

    #[inline(always)]
    pub fn swap_marker_color(m: Marker, c1: Color, c2: Color) -> Marker {
        if !m.is_present() {
            return m;
        }

        let s = m.shape().unwrap();
        let c = m.color().unwrap();

        if c == c1 {
            return Marker::from_shape_and_color(s, c2);
        }

        if c == c2 {
            return Marker::from_shape_and_color(s, c1);
        }

        m
    }

    #[inline(always)]
    pub fn swap_color(c: Color, c1: Color, c2: Color) -> Color {
        if c == c1 {
            return c2;
        }

        if c == c2 {
            return c1;
        }

        c
    }

    fn detect_empty_edges(&self) -> EmptyEdges {
        let mut e = EmptyEdges {
            l: true,
            r: true,
            t: true,
            b: true,
        };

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

    pub(crate) fn sparse(&self, empty: Cell, threshold: f32) -> Option<Sparse> {
        let (density, occupied_count) = self.calculate_density(empty);
        if density >= threshold {
            return None;
        }

        let occupied_cells = self.collect_occupied_cells(empty, occupied_count);

        Some(Sparse {
            occupied_cells,
            density,
            occupied_count,
            empty,
        })
    }

    pub fn calculate_density(&self, empty_cell: Cell) -> (f32, u16) {
        let mut occupied: u16 = 0;
        for cell in self.cells.iter() {
            if *cell != empty_cell {
                occupied += 1;
            }
        }
        let density = occupied as f32 / self.cells.len() as f32;
        (density, occupied)
    }

    pub(crate) fn collect_occupied_cells(&self, empty_cell: Cell, capacity: u16) -> Vec<SparseCell> {
        let mut occupied_cells = Vec::<SparseCell>::with_capacity(capacity as usize);
        let s = self.size;
        for y in 0..s.y {
            for x in 0..s.x {
                let position = Vec2::new(x, y);
                let cell = self.get_cell(position);
                if cell != empty_cell {
                    occupied_cells.push(SparseCell { position, cell });
                }
            }
        }
        occupied_cells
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
