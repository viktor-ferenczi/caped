#![allow(deprecated)]
#![allow(unsafe_op_in_unsafe_fn)]

use crate::cap::evaluation::{EvaluationOptions, EvaluationState};
use crate::cap::grid::Grid;
use crate::cap::program::Program;
use crate::cap::step::Step;
use crate::utils::conversion::{
    grid_to_numpy, load_children_from_array, load_nodes_from_array, load_permutations_from_array, matches_to_numpy, python_from_permutations, python_from_rule,
};
use numpy::PyArray1;
use numpy::PyArrayMethods;
use pyo3::prelude::*;
use pyo3::types::{PyDict, PyList};

mod cap;
mod utils;

#[pyfunction]
fn run_cap<'py>(
    py: Python,
    nodes: Bound<'py, PyArray1<u64>>,
    permutations: Bound<'py, PyArray1<u64>>,
    children: Bound<'py, PyArray1<u16>>,
    grids: Bound<'py, PyArray1<u8>>,
    input_grid_offset: u32,
    max_steps: u32,
    max_repetitions: u16,
    max_depth: u16,
    max_iterations: u32,
    record_steps: bool,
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
        record_steps,
    };

    let input = Grid::from_buffer(&grids, input_grid_offset).expect("Valid input grid");
    let state = EvaluationState::new(input, options);
    let state = run_in_worker_thread(program, state);

    let response = PyDict::new_bound(py);
    response.set_item("result", &state.result.name())?;
    response.set_item("output", grid_to_numpy(py, &state.grid))?;

    if record_steps {
        let formatted_steps: Vec<Py<PyDict>> = state.steps.iter().map(|step| format_step(py, &step)).collect();
        response.set_item("steps", PyList::new(py, formatted_steps))?;
    }

    Ok(response.into())
}

fn run_in_worker_thread(program: Program, mut state: EvaluationState) -> EvaluationState {
    std::thread::scope(|s| {
        s.spawn(|| {
            program.run(&mut state);
        })
        .join()
        .unwrap();
    });
    state
}

fn format_step(py: Python<'_>, step: &Step) -> Py<PyDict> {
    let d = PyDict::new(py);
    d.set_item("node_index", step.node_index).expect("Dict setter works [node_index]");
    d.set_item("input", grid_to_numpy(py, &step.input)).expect("Dict setter works [input]");
    d.set_item("output", grid_to_numpy(py, &step.output)).expect("Dict setter works [output]");
    d.set_item("matches", matches_to_numpy(py, &step.matches)).expect("Dict setter works [matches]");
    d.set_item("permutations_applied", python_from_permutations(py, &step.permutations_applied))
        .expect("Dict setter works [effective_permutations]");
    d.set_item("permuted_rule", python_from_rule(py, step.node_index, &step.permuted_rule))
        .expect("Dict setter works [effective_rule]");
    d.into_py(py)
}

#[allow(unused_variables)]
#[pymodule]
fn cap_engine(py: Python, module: &PyModule) -> PyResult<()> {
    module.add_function(wrap_pyfunction!(run_cap, module)?)?;
    Ok(())
}
