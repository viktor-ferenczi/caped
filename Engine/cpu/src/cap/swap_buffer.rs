use crate::cap::grid::Grid;
use crate::cap::vec2::Vec2;

#[derive(Debug)]
pub(crate) struct SwapBuffer {
    pub input: Option<Box<Grid>>,
    pub output: Option<Box<Grid>>,
    pub size: Vec2,
}

impl SwapBuffer {
    pub fn new(grid: Grid) -> Self {
        Self {
            size: grid.size(),
            input: Some(Box::new(grid.clone())),
            output: Some(Box::new(grid)),
        }
    }

    pub fn current(&self) -> &Box<Grid> {
        self.input.as_ref().unwrap()
    }

    pub fn swap(&mut self) {
        // Take out the grids swapped, so the input and output will be in order for the next rule
        let input = self.output.take().unwrap();
        let mut output = self.input.take().unwrap();

        // If the output grid still has the same size, then it is enough to overwrite its cells
        // from the input in preparation of the next rule application.
        // If the previous rule application resized the grid (pad or crop was effective),
        // then a new output grid has to be cloned to have the same size as the input again.
        // FIXME: Use a pool of grids to avoid repeated allocation.
        let input_size = input.size();
        if input_size == output.size() {
            output.copy_cells_from(&input);
            // Store in order
            self.input = Some(input);
            self.output = Some(output);
        } else {
            // Store in order, the output is a new clone
            self.input = Some(input);
            self.output = self.input.clone();
            self.size = input_size;
        }
    }

    pub fn with_buffers<R>(&mut self, f: impl FnOnce(&Grid, &mut Grid) -> R) -> R {
        let input = self.input.as_deref().unwrap();
        let output = self.output.as_deref_mut().unwrap();
        f(input, output)
    }

    pub fn process_output(&mut self, f: impl FnOnce(&Grid) -> Option<Grid>) -> bool {
        if let Some(output_replacement) = f(self.output.as_deref().unwrap()) {
            self.output.replace(Box::new(output_replacement));
            true
        } else {
            false
        }
    }
}
