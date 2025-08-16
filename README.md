# Cellular Automata Program Editor

A research tool for the manual design of cellular automata (CA) programs.

It is useful while working on the ARC 1 and 2 reasoning challenges:
- [ARC Prize](https://arcprize.org/) Home
- [ARC AGI 2](https://www.kaggle.com/competitions/arc-prize-2025) Kaggle competition

This application allows for the development of CA programs to solve ARC tasks.

## Task

A task is a grid transformation demonstrated by a set of training samples.
A sample is a pair of input and output grids.

The solution for the task is a program successfully transforming all samples.
The correctness of the solution is verified on the test samples.

The program should generalize to a greater domain, lousily defined as
"easy to solve by humans". It is non-trivial to encode this "human prior"
in a way efficient for program synthesis. 

### Sources

Tasks can be loaded from multiple sources as configured in the `sources.json`
configuration file.

By default, the ARC AGI 2 Train and Evaluation tasks are provided.

### Sample

A pair of input and output grids. Each cell of the input and the output
has a valid color and no marker. All cells are part of the grid,
there are no holes. 

The size of the input and output grids may differ. Resizing of the grid
may be part of the transformation.

## Grid

A square shaped, 2D arrangement of cells from 1x1 to 32x32 in size.

### Grid cell

Each grid call may have a color and a marker independently.

#### Cell color

- 0..9: Specific color
- 14: Empty cell (has no color)

No cells of the sample input and output grids are empty.
Empty cells may happen in internal states during program execution.

#### Cell marker

- 0: No marker
- 1..216: Markers

Input and output grids have no markers.
During program execution some cells may be empty or have markers.
Markers are ignored while comparing the program state to the expected output.

## Rule

A rule matches neighborhoods anywhere in the grid, including cells
outside the grid. On a match the target (center) cell is modified
according to the rule's output.

A rule is first matches everywhere, then the matching target cells
are updated. A rule is repeated as long as there is any change or
up to the maximum repetition specified by the rule.

### Neighborhood

Square of cell rules of an odd number:

- 1x1
- 3x3
- ...
- 31x31

#### Cell rule

- 0..9: Condition on a specific color
- 14: Empty cell (no color)
- 15: Unconditional (anything)

#### Marker rule

- 0: No marker
- 1..216: Specific marker
- 255: Unconditional (anything)

Cells outside the grid are accounted for as empty cells (no color)
with no marker.

### Output

The center cell of the neighborhood is the target cell. Where the rule
matches the target cell is overwritten according to the rule's output.

No output (no color, no marker) is allowed, because it is useful
for padding or cropping the grid without making any other changes. 

#### Output color

Specifies how to change the color of the target cell on a rule match.

- 0..9: Set the color
- 14: Set the cell empty
- 15: Do not change the color

#### Output marker

Specifies how to change the marker of the target cell on a rule match.

- 0: Clear the marker
- 1..216: Set the marker
- 255: Do not change the marker

### Rule options

#### Enable

Allows for toggling a single rule.

#### Repeat

Allow for repeating the rule as there is any change.

There is a configurable sanity limit of 1024 repetitions. The
program fails with a clear error message on reaching this limit.

#### Wrap

Neighborhood cells outside the grid are considered empty (no color, no marker) by default.
Enabling the wrap flag causes the neighborhood to wrap around on the edges instead.

#### Pad

Before each evaluation of this rule the input grid is padded by empty cells along
each edge which contains at least one cell with a color. Markers are ignored. 

Up to one pixel of padding is added along each of the four directions.
Padding is skipped along an axis if the grid size has reached the maximum of 32.

Padding happens before each evaluation of the rule, therefore the same rule can
gradually grow of the grid.

#### Crop

After each evaluation of this rule the output grid is cropped by removing any edge
which contains no color. Markers are ignored. Up to one pixel wide edge is removed
along each of the four directions after each evaluation. 

The resulting grid may still contain holes of empty cells, they are not filled. 
The minimum grid size of 1x1 is honored.

Cropping happens after each evaluation of the rule, therefore the same rule can
gradually shrink of the grid.

## Group

Rules are stored inside a nested tree of groups. There is a Root group
(hidden in the UI), which cannot be deleted. Each group contains
a sequence of rules and groups. On running the program each
enabled group and rule is applied to each sample in 
depth first, left to right order of tree traversal. 

### Group options

#### Enable

Allows for toggling a group of rules. This flag allows for working on
multiple approaches inside the same program.

#### Repeat

Allow for repeating the group as long as there is any change.

There is a configurable sanity limit of 1024 repetitions. The
program fails with a clear error message on reaching this limit.

## Program

A CA programs consists of a sequence of rules. 
A program with zero rules reproduces its input as output. 
There is no hardcoded upper limit on the number of rules in a program.

### Evaluation

Programs opened in the editor are evaluated automatically on load and after each change to the rules.

## Configuration

Configuration files are saved into the respective folder when the program is first run.

Commented out (`#`) configuration variables will have their default values.
If you customize a configuration variable, then please uncomment it first.

Changes to the configuration files take effect on starting the program. It is recommended
to edit them only while the program is not running, so your changes are not overwritten.

### Linux

- `~/.config/caped`

### Windows

- `%AppData%\caped`

## API

TBD: Connecting Python code as client or server to the program for automated program synthesis
or to replace the CA evaluation with custom rules.
