use crate::cap::grid::Grid;
use crate::cap::node::Node;
use crate::cap::program::Program;
use crate::cap::vec2::Vec2;

#[derive(Debug, Clone, Copy)]
pub struct Cost {
    /// Measured the same as CAPED.
    pub program_complexity: f32,

    /// Number of rules under the root Group; current assumption: flat program (no groups).
    pub program_length: u16,

    /// Signed difference between actual and expected output sizes (positive -> output needs to grow).
    pub size_difference: i16,

    /// Number of cells with the wrong color; zero means a solution is found.
    pub wrong_cells: u16,
}

impl Cost {
    pub fn from_array(a: &[f32]) -> Self {
        Self {
            program_complexity: a[0],
            program_length: a[1] as u16,
            size_difference: a[2] as i16,
            wrong_cells: a[3] as u16,
        }
    }

    pub fn to_array(&self, a: &mut [f32]) {
        a[0] = self.program_complexity;
        a[1] = self.program_length as f32;
        a[2] = self.size_difference as f32;
        a[3] = self.wrong_cells as f32;
    }

    pub fn update(&mut self, actual: &Grid, expected: &Grid, program: &Program) {
        self.program_complexity += program.calculate_complexity();
        self.program_length += program.nodes.len() as u16 - 1;
        self.size_difference = expected.cell_count() as i16 - actual.cell_count() as i16;
        self.wrong_cells = actual.count_wrong_cells(expected);
    }
}

impl Program {
    const RULE_BASE_COMPLEXITY: f32 = 9.584962500721156; // 4.0 + log(48) / log(2)

    fn calculate_complexity(&self) -> f32 {
        // Incomplete, approximate implementation, NOT compatible with CAPED!
        let mut complexity = Self::RULE_BASE_COMPLEXITY * (self.nodes.len() - 1) as f32;

        for node in &self.nodes {
            match node {
                Node::Rule(rule) => {
                    // Counting only the active neighborhood cells as:
                    // 2*3 bits coordinate (up to 7x7 neighborhood size)
                    // 3.5 bits for the color and 2.5 bits for the marker
                    complexity += 12.0 * rule.conditions.len() as f32
                }
                Node::Group(_) => {}
            }
        }

        complexity
    }
}

impl Grid {
    pub fn count_wrong_cells(&self, other: &Grid) -> u16 {
        let mut count: u16 = 0;
        let s = self.size.min(other.size);
        for y in 0..s.y {
            for x in 0..s.x {
                let p = Vec2::new(x, y);
                if self.get_cell(p) != other.get_cell(p) {
                    count += 1;
                }
            }
        }
        count
    }
}
