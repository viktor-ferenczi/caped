#![allow(deprecated)]
#![allow(unsafe_op_in_unsafe_fn)]

use crate::cap::evaluation::{EvaluationOptions, EvaluationState};
use crate::cap::grid::Grid;
use crate::cap::program::Program;
use crate::utils::conversion::{load_children_from_array, load_nodes_from_array, load_permutations_from_array, python_from_evaluation_state};
use numpy::PyArray1;
use numpy::PyArrayMethods;
use pyo3::prelude::*;
use pyo3::types::PyDict;

mod cap;
mod utils;

#[pyfunction]
fn run_cap<'py>(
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

#[allow(unused_variables)]
#[pymodule]
fn cap_engine(py: Python, module: &PyModule) -> PyResult<()> {
    module.add_function(wrap_pyfunction!(run_cap, module)?)?;
    Ok(())
}
