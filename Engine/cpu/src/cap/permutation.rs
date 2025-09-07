use std::fmt::{Display, Formatter, Write};
use crate::cap::cell::{Cell, Color, Marker, MarkerShape};
use crate::cap::rule::LocatedCell;
use crate::cap::vec2::Vec2;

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

    #[inline(always)]
    pub fn is_mirroring(self) -> bool {
        (self.0 & 4) != 0
    }
}

#[repr(C, packed)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Permutation {
    pub a: Cell,
    pub b: Cell,
    pub orientation: Orientation,
}

impl Permutation {
    #[inline(always)]
    pub fn from_buffer(d: u64) -> Result<Self, String> {
        let mut a = Cell::from_u16(d as u16)?;
        let mut b = Cell::from_u16((d >> 16) as u16)?;
        let orientation = Orientation::from_u8((d >> 32) as u8)?;

        if a.color == Color::NONE || b.color == Color::NONE || a.color == b.color {
            a.color = Color::NONE;
            b.color = Color::NONE;
        }

        if a.marker == Marker::NONE || a.marker == Marker::NONE || a.marker == b.marker {
            a.marker = Marker::NONE;
            b.marker = Marker::NONE;
        }

        Ok(Permutation { a, b, orientation })
    }

    #[inline(always)]
    pub fn is_identity(&self) -> bool {
        self.is_color_identity() && self.is_marker_identity() && self.orientation.is_identity()
    }

    #[inline(always)]
    pub fn is_color_identity(&self) -> bool {
        self.a.color == Color::NONE || self.b.color == Color::NONE || self.a.color == self.b.color
    }

    #[inline(always)]
    pub fn is_marker_identity(&self) -> bool {
        self.a.marker == Marker::NONE || self.b.marker == Marker::NONE || self.a.marker == self.b.marker
    }

    pub fn permute_condition(&self, condition: LocatedCell) -> LocatedCell {
        LocatedCell {
            position: self.permute_position(condition.position),
            cell: self.permute_cell(condition.cell),
        }
    }

    pub fn permute_cell(&self, cell: Cell) -> Cell {
        Cell {
            color: self.permute_color(cell.color),
            marker: self.permute_marker_color(self.permute_marker_shape(self.reorient_marker(cell.marker))),
        }
    }

    #[inline(always)]
    pub fn permute_color(&self, c: Color) -> Color {
        if self.a.color == Color::NONE {
            return c;
        }

        if c == self.a.color {
            return self.b.color;
        }

        if c == self.b.color {
            return self.a.color;
        }

        c
    }

    #[inline(always)]
    pub fn permute_marker_color(&self, m: Marker) -> Marker {
        if self.a.color == Color::NONE || !m.has_shape_and_color() {
            return m;
        }

        let s = m.shape().expect("See the guard condition above");
        let c = m.color().expect("See the guard condition above");

        if c == self.a.color {
            return Marker::from_shape_and_color(s, self.b.color);
        }

        if c == self.b.color {
            return Marker::from_shape_and_color(s, self.a.color);
        }

        m
    }

    #[inline(always)]
    pub fn permute_marker_shape(&self, m: Marker) -> Marker {
        if !self.a.marker.has_shape_and_color() || !m.has_shape_and_color() {
            return m;
        }

        let s = m.shape().expect("See the guard condition above");
        let c = m.color().expect("See the guard condition above");

        let s1 = self.a.marker.shape().expect("See the guard condition above");
        let s2 = self.b.marker.shape().expect("See the guard condition above");

        if s == s1 {
            return Marker::from_shape_and_color(s2, c);
        }

        if s == s2 {
            return Marker::from_shape_and_color(s1, c);
        }

        m
    }

    #[rustfmt::skip]
    const ROTATION_MATRICES: [i8; 32] = [
        1, 0, 0, 1, 
        0, -1, 1, 0, 
        -1, 0, 0, -1,
        0, 1, -1, 0, 
        // ---
        -1, 0, 0, 1, 
        0, -1, -1, 0,
        1, 0, 0, -1,
        0, 1, 1, 0, 
    ];

    #[inline(always)]
    pub fn permute_position(&self, position: Vec2) -> Vec2 {
        let p = position;
        let o = (self.orientation.as_u8() << 2) as usize;
        let mxx = Self::ROTATION_MATRICES[o];
        let mxy = Self::ROTATION_MATRICES[o + 1];
        let myx = Self::ROTATION_MATRICES[o + 2];
        let myy = Self::ROTATION_MATRICES[o + 3];
        Vec2::new(mxx * p.x + mxy * p.y, myx * p.x + myy * p.y)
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
    pub fn reorient_marker(&self, m: Marker) -> Marker {
        match m.shape() {
            None => m,
            Some(s) => Marker::from_u8(m.as_u8() - s.as_u8() + Self::MARKER_ROTATIONS[(25 * self.orientation.as_u8() + s.as_u8()) as usize]).expect("Must succeed if the marker had a shape"),
        }
    }
}

impl Display for Permutation {
    fn fmt(&self, f: &mut Formatter<'_>) -> Result<(), std::fmt::Error> {
        if self.is_marker_identity() {
            f.write_str(" = ")?;
        } else {
            Display::fmt(&self.a.marker.shape().unwrap_or(MarkerShape::INVALID), f)?;
            f.write_char('→')?;
            Display::fmt(&self.b.marker.shape().unwrap_or(MarkerShape::INVALID), f)?;
        }
        f.write_char(' ')?;
        if self.is_color_identity() {
            f.write_str(" = ")?;
        } else {
            Display::fmt(&self.a.color, f)?;
            f.write_char('→')?;
            Display::fmt(&self.b.color, f)?;
        }
        f.write_char(' ')?;
        Display::fmt(&self.orientation, f)
    }
}

impl Display for Orientation {
    fn fmt(&self, f: &mut Formatter<'_>) -> Result<(), std::fmt::Error> {
        f.write_char(if self.is_mirroring() {'M'} else {'R'})?;
        f.write_char("0123".chars().nth(self.as_u8() as usize & 3).expect("Modulo 4"))
    }
}