use bytemuck::{Pod, Zeroable};
use std::fmt::{Display, Formatter, Write};

unsafe impl Pod for Color {}
unsafe impl Zeroable for Color {}
unsafe impl Pod for Marker {}
unsafe impl Zeroable for Marker {}
unsafe impl Pod for Cell {}
unsafe impl Zeroable for Cell {}

// 0..9: ARC AGI 2 colors
// 0xe: Empty cell
// 0xf: Rule cell with no condition on color (free)
#[repr(transparent)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Color(u8);

impl Color {
    pub const EMPTY: Color = Color(0xe);
    pub const NONE: Color = Color(0xf);
    pub const CHARACTERS: &'static str = r"0123456789abcd□•";

    #[inline(always)]
    pub fn from_u8(value: u8) -> Result<Self, String> {
        if value < 10 || value == 0xe || value == 0xf {
            Ok(Color(value))
        } else {
            Err("Invalid color value".into())
        }
    }

    #[inline(always)]
    pub fn as_u8(self) -> u8 {
        self.0
    }
}

// 0..249: 25 markers in 10 colors
// 0xfd: Rule output marker command to delete the marker on the target cell
// 0xfe: Rule neighborhood cell marker to require a cell with no marker (empty)
// 0xff: Rule cell with no condition on marker (free)
#[repr(transparent)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Marker(u8);

impl Marker {
    pub const DELETE: Marker = Marker(0xfd);
    pub const MISSING: Marker = Marker(0xfe);
    pub const NONE: Marker = Marker(0xff);
    pub const SPECIAL_CHARACTERS: &'static str = r"ABCD-•"; // 250..255

    #[inline(always)]
    pub fn from_u8(value: u8) -> Result<Self, String> {
        if value < 250 || value >= 0xfd {
            Ok(Marker(value))
        } else {
            Err("Invalid marker value".into())
        }
    }

    #[inline(always)]
    pub fn from_shape_and_color(shape: MarkerShape, color: Color) -> Marker {
        Marker(shape.as_u8() + 25 * color.as_u8())
    }

    #[inline(always)]
    pub fn as_u8(self) -> u8 {
        self.0
    }

    #[inline(always)]
    pub fn has_shape_and_color(self) -> bool {
        self.0 < 250
    }

    #[inline(always)]
    pub fn shape(self) -> Option<MarkerShape> {
        if self.has_shape_and_color() { Some(MarkerShape(self.0 % 25)) } else { None }
    }

    #[inline(always)]
    pub fn color(self) -> Option<Color> {
        if self.has_shape_and_color() { Some(Color(self.0 / 25)) } else { None }
    }
}

// We use 25 different marker shapes
#[repr(transparent)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct MarkerShape(u8);

impl MarkerShape {
    pub const INVALID: MarkerShape = MarkerShape(0xff);
    pub const CHARACTERS: &'static str = r"0123456789←→↑↓↖↗↙↘-|+/\XO";

    // #[inline(always)]
    // pub fn new(value: u8) -> Option<Self> {
    //     if value < 25 { Some(MarkerShape(value)) } else { None }
    // }

    #[inline(always)]
    pub fn as_u8(self) -> u8 {
        self.0
    }
}

// This layout does not match the packed representation Grid and Permutation are using,
// this is only used to represent rule cells in registers and call stack
#[repr(C, packed)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Cell {
    pub color: Color,
    pub marker: Marker,
}

impl Cell {
    pub const EMPTY: Self = Self {
        color: Color::EMPTY,
        marker: Marker::NONE,
    };

    pub const UNCONSTRAINED: Self = Self {
        color: Color::NONE,
        marker: Marker::NONE,
    };

    #[inline(always)]
    pub fn from_u16(v: u16) -> Result<Self, String> {
        Self::from_u8_pair(v as u8, (v >> 8) as u8)
    }

    #[inline(always)]
    pub fn as_u16(self) -> u16 {
        self.color.as_u8() as u16 | (self.marker.as_u8() as u16) << 8
    }

    #[inline(always)]
    pub fn from_u8_pair(c: u8, m: u8) -> Result<Self, String> {
        let color = Color::from_u8(c)?;
        let marker = Marker::from_u8(m)?;
        Ok(Cell { color, marker })
    }
}

impl Display for Color {
    fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
        f.write_char(Color::CHARACTERS.chars().nth(self.0 as usize).unwrap_or('?'))
    }
}

impl Display for Marker {
    fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
        match self.shape() {
            Some(shape) => {
                Display::fmt(&shape, f)?;
                if let Some(c) = self.color() { Display::fmt(&c, f) } else { Ok(()) }
            }
            None => {
                if self.0 == Marker::DELETE.0 {
                    f.write_char(Marker::SPECIAL_CHARACTERS.chars().nth(0xfd - 250).unwrap_or('?'))
                } else if self.0 == Marker::MISSING.0 {
                    f.write_char(Marker::SPECIAL_CHARACTERS.chars().nth(0xfe - 250).unwrap_or('?'))
                } else {
                    f.write_char(' ')
                }
            }
        }
    }
}

impl Display for MarkerShape {
    fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
        f.write_char(MarkerShape::CHARACTERS.chars().nth(self.0 as usize).unwrap_or('?'))
    }
}

impl Display for Cell {
    fn fmt(&self, f: &mut Formatter<'_>) -> std::fmt::Result {
        Display::fmt(&self.color, f)?;
        f.write_str(" ")?;
        Display::fmt(&self.marker, f)
    }
}

/* Keeping it for later, should we need to optimize the grid memory layout further

#[repr(transparent)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct ColorPair(u8);

// Packed pair of colors
impl ColorPair {
    #[inline(always)]
    pub fn new(c0: Color, c1: Color) -> ColorPair {
        Self {
            0: c0.as_u8() | (c1.as_u8() << 4),
        }
    }

    #[inline(always)]
    pub fn from_u8(byte: u8) -> Self {
        Self { 0: byte }
    }

    #[inline(always)]
    pub fn as_u8(self) -> u8 {
        self.0
    }

    #[inline(always)]
    pub fn c0(self) -> Color {
        Color(self.0 & 0xf)
    }

    #[inline(always)]
    pub fn c1(self) -> Color {
        Color(self.0 >> 4)
    }

    #[inline(always)]
    pub fn get_indexed(self, x: i8) -> Color {
        if x & 1 == 0 { self.c0() } else { self.c1() }
    }

    #[inline(always)]
    pub fn set_c0(&mut self, c: Color) {
        self.0 = (self.0 & 0xf0) | c.as_u8();
    }

    #[inline(always)]
    pub fn set_c1(&mut self, c: Color) {
        self.0 = (self.0 & 0x0f) | (c.as_u8() << 4);
    }

    #[inline(always)]
    pub fn set_indexed(&mut self, x: i8, c: Color) {
        if x & 1 == 0 {
            self.set_c0(c);
        } else {
            self.set_c1(c);
        }
    }
}

*/
