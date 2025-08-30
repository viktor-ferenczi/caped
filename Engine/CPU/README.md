# Cellular Automata Program Engine for CPU

- Written in Rust as a Python extension
- Interoperable with numpy arrays
- Runs CA programs in parallel on the CPU
- Optionally provides detailed information
- Calculates program complexity

The API documentation is in the Python docstrings.

## Memory layout

A program is a tree of Node instances. Each node is either a Group or a Rule (union type). The root node is always a Group.

Program objects are packed into multiple arrays:

- `nodes: [MAX_NODES, 8] of u8`
  - Each row encodes a single Node.
  - The node type (Group or Rule) is encoded in the first `options` byte. Zero value means no node is there. 
  - The first node (at index zero) is always the root group.
- `children: [MAX_NODES] of u16`
  - Each item is a node index.
  - Children are referenced from groups by a starting index and a count.
- `permutations: [MAX_PERMUTATIONS, 5] of u8`
  - Each item encodes a single Permutation.
  - Permutations are referenced from groups by a starting index and a count.
- `grids: [GRID_ARENA_SIZE] of u8`
  - Append-only arena of grids. Rule neighborhoods are also stored as grids.
  - The first 4 bytes of the current length of the arena in bytes (same as the offset of the free space).
  - Grids are identified by the `u32` offset into this arena (0 means no grid, since a zero offset is invalid).
  - Each grid is encoded as a `Vec2` size, a packed array of colors and an array of markers.
  - The upper limit of the arana size is `MAX_STEPS * 2 * (2 + 1536)`, which can hold full details.
  - Without details the arena holds only the rule neighborhoods, therefore it won't be appended to by the engine.
- `details: [MAX_STEPS, 3] of u32`: Output buffer for the detailed information on each step when a change was made to the grid.
  - This buffer is appended by the engine only if the collection of details is enabled.
  - `rule_index: u16`
  - `padding: u16`: Zero
  - `input: u32`: Input grid (arena offset) 
  - `output: u32`: Output grid (arena offset)

The same or a similar layout also be suitable for a GPU engine.

The design goal was good cache locality and to avoid wasting too much memory.

Pair of colors are packed into a single byte, both in rules and permutations. No other bitwise packing is used for simplicity.

The Python array buffer is directly mapped to Rust struct instances with zero copying wherever it is reasonable.

The caller is responsible for mapping its own node ID to the node indices of the binary buffer. Such node IDs are useful to track the same node along program evolution.
