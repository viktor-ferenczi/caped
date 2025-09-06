#![allow(deprecated)]
#![allow(unsafe_op_in_unsafe_fn)]

use crate::cap::array::ARRAY_PADDING;
use crate::cap::costs::Cost;
use crate::cap::evaluation::{EvaluationOptions, EvaluationState};
use crate::cap::flag::Flag;
use crate::cap::grid::Grid;
use crate::cap::group::Group;
use crate::cap::node::Node;
use crate::cap::program::Program;
use crate::cap::rule::Rule;
use crate::cap::vec2::Vec2;
use crate::utils::conversion::{load_children_from_array, load_nodes_from_array, load_permutations_from_array, python_from_evaluation_state, verify_contiguous};
use crate::utils::inplace::{add_one_inplace_impl, add_one_inplace_parallel_impl};
use numpy::{PyArray1, PyArray2, PyArray3};
use numpy::{PyArray4, PyArrayMethods};
use pyo3::prelude::*;
use pyo3::types::PyDict;
use rayon::prelude::*;
use utils::conversion;

mod cap;
mod utils;

#[pyfunction]
pub fn run_cap<'py>(
    py: Python,
    metadata: PyObject,
    nodes: Bound<'py, PyArray1<u64>>,
    permutations: Bound<'py, PyArray1<u64>>,
    children: Bound<'py, PyArray1<u16>>,
    grids: Bound<'py, PyArray1<u8>>,
    input_grid_offset: u32,
    max_iterations: u32,
    max_steps: u32,
    max_repetitions: u16,
    max_depth: u16,
    max_grid_width: i8,
    max_grid_height: i8,
    allow_recording: bool,
) -> PyResult<Py<PyDict>> {
    let nodes = unsafe { nodes.as_array() };
    let children = unsafe { children.as_array() };
    let permutations = unsafe { permutations.as_array() };
    let grids = unsafe { grids.as_array().to_vec() };

    let program = Program {
        nodes: load_nodes_from_array(&nodes, &grids),
        permutations: load_permutations_from_array(&permutations),
        children: load_children_from_array(&children),
    };

    let options = EvaluationOptions {
        max_steps,
        max_repetitions,
        max_depth,
        max_iterations,
        max_grid_size: Vec2::new(max_grid_width, max_grid_height),
        allow_recording,
    };

    let input = Grid::from_buffer(&grids, input_grid_offset).expect("Valid input grid");
    let state = EvaluationState::new(input, options);
    let state = run_in_worker_thread(program, state);
    let response = python_from_evaluation_state(py, metadata, &state)?;

    Ok(response.into())
}

fn run_in_worker_thread(program: Program, mut state: EvaluationState) -> EvaluationState {
    std::thread::scope(|s| {
        s.spawn(|| {
            program.run(&mut state);
        })
        .join()
        .expect("Expect the background thread to be created with no issues");
    });
    state
}

/* Dimensions

- B: Batch size [1..4096] (primarily limited by VRAM size and gradient quality during training)
- S: Number of training samples in the same task (they must be scored together)
- R: Number of next rules to predict (foresight, allows the model to temporarily increase cost)
- N: Maximum neighborhood size
- G: Maximum grid size

*/
#[pyfunction]
pub fn run_batch<'py>(
    py: Python,
    grids: Bound<'py, PyArray4<u16>>,    // (B, S, G, G) with top-left aligned grids (input AND output)
    expected: Bound<'py, PyArray3<u16>>, // (S, G, G) with no markers (0xff) (read only)
    rules: Bound<'py, PyArray2<u32>>,    // (B, R) for the output and the flags (read only)
    nbs: Bound<'py, PyArray4<u16>>,      // (B, R, N, N) with center (target cell) aligned grids (read only)
    matches: Bound<'py, PyArray3<u32>>,  // (B, S, 32) match bitmap enough for 32x32 grid size, aggregated by boolean OR
    costs: Bound<'py, PyArray3<f32>>,    // (B, S, 4) updated in place
    max_iterations: u32,
    max_steps: u32,
    max_repetitions: u16,
) -> PyResult<()> {
    let grids = grids.as_gil_ref();
    let expected = expected.as_gil_ref();
    let rules = rules.as_gil_ref();
    let nbs = nbs.as_gil_ref();
    let matches = matches.as_gil_ref();
    let costs = costs.as_gil_ref();

    // Sanity checks
    let batch_options = BatchOptions {
        batch_size: grids.shape()[0] as u32,
        sample_count: grids.shape()[1] as u8,
        rule_count: rules.shape()[1] as u8,
        max_nb_size: nbs.shape()[2] as u8,
        max_grid_size: grids.shape()[2] as u8,
    };
    conversion::verify_array_sizes(grids, expected, rules, nbs, matches, costs, batch_options);
    if let Some(value) = verify_contiguous(grids, expected, rules, nbs, matches, costs) {
        return value;
    }

    let evaluation_options = EvaluationOptions {
        max_steps,
        max_repetitions,
        max_depth: 1, // Groups are not accepted in this mode
        max_iterations,
        max_grid_size: Vec2::new(batch_options.max_grid_size as i8, batch_options.max_grid_size as i8),
        allow_recording: false, // The recording would not be stored anyway
    };

    // Get raw slices (whole arrays)
    let grids_slice: &mut [u16] = unsafe {
        let mut v = grids.as_array_mut();
        std::slice::from_raw_parts_mut(v.as_mut_ptr(), v.len())
    };
    let expected_slice: &[u16] = unsafe {
        let v = expected.as_array();
        std::slice::from_raw_parts(v.as_ptr(), v.len())
    };
    let rules_slice: &[u32] = unsafe {
        let v = rules.as_array();
        std::slice::from_raw_parts(v.as_ptr(), v.len())
    };
    let nbs_slice: &[u16] = unsafe {
        let v = nbs.as_array();
        std::slice::from_raw_parts(v.as_ptr(), v.len())
    };
    let matches_slice: &mut [u32] = unsafe {
        let mut v = matches.as_array_mut();
        std::slice::from_raw_parts_mut(v.as_mut_ptr(), v.len())
    };
    let costs_slice: &mut [f32] = unsafe {
        let mut v = costs.as_array_mut();
        std::slice::from_raw_parts_mut(v.as_mut_ptr(), v.len())
    };

    // Stride sizes per batch
    let batch_size = batch_options.batch_size as usize;
    let grids_stride = grids.len() / batch_size;
    let rules_stride = rules.len() / batch_size;
    let nbs_stride = nbs.len() / batch_size;
    let matches_stride = matches.len() / batch_size;
    let costs_stride = costs.len() / batch_size;

    py.allow_threads(|| {
        let grids_chunks = grids_slice.par_chunks_mut(grids_stride);
        let rules_chunks = rules_slice.par_chunks(rules_stride);
        let nbs_chunks = nbs_slice.par_chunks(nbs_stride);
        let matches_chunks = matches_slice.par_chunks_mut(matches_stride);
        let costs_chunks = costs_slice.par_chunks_mut(costs_stride);

        // Zip the parallel iterators together
        grids_chunks
            .zip(rules_chunks)
            .zip(nbs_chunks)
            .zip(matches_chunks)
            .zip(costs_chunks)
            .for_each(|((((g, r), n), m), c) | {
                process_program(evaluation_options, batch_options, g, expected_slice, r, n, m, c);
            });
    });

    Ok(())
}

#[derive(Debug, Copy, Clone)]
struct BatchOptions {
    batch_size: u32,
    sample_count: u8,
    max_grid_size: u8,
    rule_count: u8,
    max_nb_size: u8,
}

fn process_program(
    evaluation_options: EvaluationOptions,
    batch_options: BatchOptions,
    a_grids: &mut [u16],   // (B, S, G, G) with top-left aligned grids (input AND output)
    a_expected: &[u16],    // (S, G, G) with no markers (0xff) (read only)
    a_rules: &[u32],       // (B, R) for the output and the flags (read only)
    a_nbs: &[u16],         // (B, R, N, N) with center (target cell) aligned grids (read only)
    a_matches: &mut [u32], // (B, S, 32) match bitmap enough for 32x32 grid size, aggregated by boolean OR
    a_costs: &mut [f32],   // (B, S, 4) updated in place
) {
    let root = Group {
        flags: Flag::GroupType as u16,
        permutations: 0,
        children: 0,
        permutation_count: 0,
        child_count: batch_options.rule_count,
    };

    let grid_area = batch_options.max_grid_size as usize * batch_options.max_grid_size as usize;
    let nb_area = batch_options.max_nb_size as usize * batch_options.max_nb_size as usize;

    let mut program = Program {
        nodes: Vec::<Node>::with_capacity(1 + batch_options.rule_count as usize),
        permutations: vec![], // No groups -> no permutations
        children: Vec::<u16>::with_capacity(batch_options.rule_count as usize),
    };

    program.nodes.push(Node::Group(root));

    for rule_index in 0..batch_options.rule_count {
        let nbo = nb_area * rule_index as usize;
        let nb = Grid::from_array_center_aligned(&a_nbs[nbo..nbo + nb_area], batch_options.max_nb_size as i8).expect("All cells are valid");
        let rule = Rule::from_array(a_rules[rule_index as usize], nb).expect("Serialized rule is valid");
        program.nodes.push(Node::Rule(rule));
        program.children.push(1 + rule_index as u16);
    }

    for sample_index in 0..batch_options.sample_count {
        let grid_offset = grid_area * sample_index as usize;
        let grid = &a_grids[grid_offset..grid_offset + grid_area];
        let input = Grid::from_array_top_left_aligned(&grid, batch_options.max_grid_size as i8).expect("All cells are valid");

        let mut state = EvaluationState::new(input, evaluation_options);
        program.run(&mut state);

        let grid = &mut a_grids[grid_offset..grid_offset + grid_area];
        if state.result.has_halted() {
            let output = state.buffer.current();
            output.to_array_top_left_aligned(grid, batch_options.max_grid_size as i8);
            update_cost(batch_options, a_expected, a_costs, grid_area, &mut program, sample_index, output);
            store_matches(a_matches, sample_index, &mut state);
        } else {
            // Signal a broken program by invalidating the output grid's size
            grid[0] = ARRAY_PADDING;
        }
    }
}

fn update_cost(batch_options: BatchOptions, a_expected: &[u16], a_costs: &mut [f32], grid_area: usize, program: &mut Program, sample_index: u8, output: &Box<Grid>) {
    let eo = sample_index as usize * grid_area;
    let expected = Grid::from_array_top_left_aligned(&a_expected[eo..eo + grid_area], batch_options.max_grid_size as i8).expect("All cells are valid");
    let co = 4 * sample_index as usize;
    let mut cost = Cost::from_array(&a_costs[co..co + 4]);
    cost.update(output, &expected, &program);
    cost.to_array(&mut a_costs[co..co + 4]);
}

fn store_matches(a_matches: &mut [u32], sample_index: u8, state: &mut EvaluationState) {
    let mo = sample_index as usize * 32;
    for i in 0..32 {
        a_matches[mo + i] = state.matches.bitmap[i];
    }
}

#[pyfunction]
pub fn add_one_inplace(py: Python, arr: &PyArray3<f32>) -> PyResult<()> {
    add_one_inplace_impl(py, arr)
}

#[pyfunction]
pub fn add_one_inplace_parallel(py: Python, arr: &PyArray3<f32>) -> PyResult<()> {
    add_one_inplace_parallel_impl(py, arr)
}

#[allow(unused_variables)]
#[pymodule]
fn cap_engine(py: Python, module: &PyModule) -> PyResult<()> {
    module.add_function(wrap_pyfunction!(run_cap, module)?)?;
    module.add_function(wrap_pyfunction!(run_batch, module)?)?;

    // FIXME: Remove these tests
    module.add_function(wrap_pyfunction!(add_one_inplace, module)?)?;
    module.add_function(wrap_pyfunction!(add_one_inplace_parallel, module)?)?;

    Ok(())
}
