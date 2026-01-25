# Cellular Automata Program Editor

**CAPED** is a **puzzle game** and a **research tool** for the manual design and debugging of [Cellular Automata](https://en.wikipedia.org/wiki/Cellular_automaton) (CA) programs solving the tasks from the ARC AGI 2 challenge.

- [Play online](https://caped.ferenczi.eu) on self-hosted server
- [Play online](https://ferenczi.itch.io/caped) on Itch.io
- [Tutorial Video](https://www.youtube.com/watch?v=OvytgbT2PYg&list=PL9gL_LOqYFFococNtgs4-LCLQHqR_fNom)
- [ARC Prize](https://arcprize.org/)
- [ARC AGI 2](https://www.kaggle.com/competitions/arc-prize-2025) competition on Kaggle 

If you like my work, please consider [supporting me](https://www.paypal.com/paypalme/vferenczi/).

Please feel free to reach out directly if you need specific software development work.

Contact: [viktor@ferenczi.eu](mailto:viktor@ferenczi.eu)

[LinkedIn](https://www.linkedin.com/in/viktorferenczi/)

Thank you for playing or doing your research work! Enjoy!


## Task

A task is a grid transformation demonstrated by a set of training samples. A sample is a pair of input and output grids.

The solution for the task is a program successfully transforming all samples. The correctness of the solution is verified on one or more test samples.

These tasks generalize to a greater domain, lousily defined as "easy to solve by humans". It is non-trivial to encode this "human prior" in a way efficient for program synthesis.

In this application I attempt to implement a simple CA variation, which allows solving the ARC AGI 2 tasks in a concise, interpretable way. This should serve as a research and debugging tool while working on a machine learning solution which automates the writing of such CA programs.

### Sources

By default, the ARC AGI 2 Training and Evaluation tasks are provided.

Currently, there is no way to load a different set of tasks.

### Sample

A pair of input and output grids. Each cell of the input and the output has a valid color and no marker. All cells are part of the grid, there are no holes. 

The size of the input and output grids may differ. Resizing of the grid may be part of the transformation.


## Grid

A square shaped, 2D arrangement of cells from 1x1 to 32x32 in size.

### Grid cell

Each grid cell independently have a color and a marker.

#### Cell color

- 0..9: Specific color
- 14 (0x0e): Empty cell (has no color)

No cells of the sample input and output grids are empty. Empty cells may only happen in internal states during program execution, they allow for changing the grid size (pad and crop).

#### Cell marker

- 0..249: Specific marker
- 255 (0xff): No marker

Input and output grids have no markers. During program execution some cells may be empty or have markers. Markers are ignored while verifying the program's output, however it is nice to clear the markers at the end of program for easier comprehension by humans.

NOTE: It seems logical to use 254 (0xfe) for the missing marker for consistency. However, then grids and rules cannot be rendered with the same tiles in a meaningful way. This is because the constraint on a missing marker in rules requires an easy to distinguish icon, while the no marker case in grids don't need to be rendered at all (transparent). So we stick with this difference and use 255 (0xff) in grids for the "no marker" case. 


## Rule

A rule matches a neighborhood of cells anywhere in the grid, including cells outside the grid. On match the color and/or the marker on the target (center) cell may be modified according to the rule's output.

Each rule is applied in each position independently, taking the previous step's output as input. (The first rule takes the sample's input.) For each matching position the target cell is updated according to the rule's output specifications.

Each rule has only a single target cell. However, it does not reduce generality. The rule can set a marker on the target cell, then use subsequent rules to write any pattern around the target cell. 

See also: [Rule options](#Rule options)


### Neighborhood

Cell rules are a square of cells of an odd number:

- 1x1
- 3x3
- ...
- 31x31

Since cell rules can be unconstrained, it does not reduce generality at all. Distances greater than 15 can be bridged using markers, but it should be a really rare case. Large neighborhoods are expected to be sparse, but this is not a requirement. 

The maximum grid and rule sizes are designed to fit in 32x32, allowing for more efficient CA engine implementations. This also allows a single cell of padding around the maximum ARC AGI grid size of 30x30.

#### Cell rule

- 0..9: Condition on a specific color
- 14 (0x0e): Empty cell
- 15 (0x0f): Unconditional (free)

#### Marker rule

- 0..249: Specific marker
- 254 (0xfe): No marker
- 255 (0xff): Unconditional (free)

Cells outside the grid are treated as empty cells (no color) with no marker.

See also: [Rule options](#Rule options)

### Output

The center cell of the neighborhood is the target cell. Where the rule matches the target cell is overwritten according to the rule's output.

No output (no color, no marker) is allowed, because it is useful for padding or cropping the grid without making any other changes. 

#### Output color

Specifies how to change the color of the target cell on a rule match.

- 0..9: Set a specific color
- 14 (0x0e): Empty the cell
- 15 (0x0f): Do not change the color

#### Output marker

Specifies how to change the marker of the target cell on a rule match.

- 0..249: Set a specific marker
- 253 (0xfd): Delete the marker (if any)
- 255 (0xff): Do not change the marker


### Rule options

#### Title

Free text field for human explanation of the node. Maximum 100 characters. (If you enter more it will be cropped.)

#### Enabled

Allows for toggling a single rule. It allows for experimenting with different approaches in the same tree without having to remove anything.

#### Invert

Inverts the match result. The rule's action will only be taken at positions which do not match the neighborhood.

#### Single

Matches only a single position, which is the first matching one in top-to-bottom, left-to-right order. It allows for processing each matching cell separately by placing a unique marker on it. 

#### Wrap

By default, any neighborhood cells which lie outside the grid's boundary are considered as empty (no color, no marker).  Enabling the wrap flag causes the neighborhood to wrap around on the edges instead.

#### Keep, pad or crop

After each evaluation of the rule the grid's size may be changed by up to one cell:

- Keep: No change
- Pad: Add a row/column of empty cells along each non-empty edge
- Crop: Remove a row/column of empty cells along each empty edge

An edge is empty if it consists only of empty cells. Each edge in the four directions are processed separately.

Padding won't happen in a direction if the grid has already reached it maximum size of 31. Cropping will not happen in a direction where the grid size is already 1.

In order to pad by multiple rows/columns something (a color or marker) has to be placed on each newly added row/column of cells, so the repeated padding is effective. This allows for the precise control of padding.

#### Repeat

If enabled, the rule will be applied repeatedly as long as there is a change. There is a sanity limit of 1024 repetitions.


## Group

Rules are stored inside a nested tree of groups. There is a root group (the program itself), which cannot be deleted. 

Each group may contain a sequence of rules and groups. On running the program each enabled group and rule is applied to each sample in a depth first, left to right order of tree traversal.

### Group options

#### Enable

Allows for toggling a group of rules. This flag allows for working on multiple approaches inside the same program.

#### Repeat

If enabled, the group is repeated as there is any change. There is a configurable sanity limit of 1024 repetitions.

#### Permutations

If the group has no permutations defined, then the group will run its children once with no change.

If there are permutations listed, then the group will run its children once for each permutation.

Each permutation may swap two colors (including the markers colors), two markers (applied after the color change) or change the orientation of the rule.

There are 8 orientations in total:

- Each of the 4 directions
- Normal or mirrored along the X axis (Y symmetry plane)

The UI provides some convenience in adding the typical list of color, digit marker and direction permutations.

CTRL-click on direction permutations mirror them. Right click resets them.


## Program

A CA programs consists of rules arranged in a tree of groups. The program is represented by the contents of its root group. A program (or a group) with zero rules reproduces its input as output. 

The program execution is fully deterministic by design.

Practicality prefers small, explainable programs.

Technical upper limits established by the CA execution engine and UI usability:
- 1024 groups and rules in total in one program (too much to be explainable)
- Maximum group depth of 15
- Maximum 255 children per group
- Maximum 1024 evaluation steps per node (runtime and memory limit)

### Saving/loading programs

On desktop platforms use the Open and Save buttons to load/save a local JSON file.

On the Web it can only be done via the clipboard, which provides JSON output.

### Autosave

The application automatically saves the program on change, but at most once every 10 seconds or when the task's tab or the application is closed. For each program a backup (`.bak`) file is also kept.

Autosave locations:

#### Linux

`~/.local/share/CAPED/Programs/`

#### Windows

`%APPDATA%\CAPED\Programs\`


## Turing completeness

The CAP specification above is Turing complete:
- The Rule 110 elementary cellular automata is know to be Turing complete: https://en.wikipedia.org/wiki/Rule_110
- We can emulate Rule 110 with 2 colors and 8 rules, with these rules in a group set to repeat.
- It will evaluate Rule 110 row-by-row, therefore the CAP can emulate it.

Group to paste into CAPED: [Rule-110.group.caped.json](https://github.com/viktor-ferenczi/caped-private/tree/main/App/Resources/Data/Patterns/Rule-110.group.caped.json)

(The rules in the preparation group will only clear and extend the grid, then put down a seed cell for Rule 110 to grow from.) 

## CLI/API

An CLI or API is planned to connect this application to an automated program synthesis system. This will be useful for machine learning research.

Please reach out if you're interested in integrating this application as a debugging tool or developing it into a full game.


## Configuration

Configuration files are saved into the respective folder when the program is first run.

Commented out (`#`) configuration variables will have their default values.
If you customize a configuration variable, then please uncomment it first.

Changes to the configuration files take effect on starting the program. It is recommended
to edit them only while the program is not running, so your changes are not overwritten.

### Linux

`~/.local/share/CAPED/config.cfg`

### Windows

`%AppData%\CAPED\config.cfg`


## Known issues

- Rarely the game crashes
- The CAP engine is written in GDScript and despite the extensive optimizations it is still slow for heavy programs.


## Future work

There is a very fast CAP engine written in Rust in the `Engine` folder. It works well and tested, but has never been
integrated with the Godot game. The `Engine` has a Python API, which is optimized for research and competition code.

Integrating with the game would be possible by providing a GDExtension binding, possibly by communicating via `Image`
objects for the binary data instead of the numpy arrays. PRs are welcome.