#![allow(deprecated)]

use crate::cap::evaluation::EvaluationState;
use crate::cap::grid::Grid;
use crate::cap::matches::Matches;
use crate::cap::node::Node;
use crate::cap::permutation::Permutation;
use crate::cap::recording::Record;
use crate::cap::rule::{Condition, Rule};
use bytemuck::cast_slice;
use numpy::ndarray::ArrayView;
use numpy::{Ix1, PyArray1, PyArray2, PyArray3, PyArray4};
use pyo3::types::{PyDict, PyList};
use pyo3::{IntoPy, Py, PyErr, PyObject, PyResult, Python};
use std::convert::TryInto;

use crate::BatchOptions;
#[cfg(test)]
use std::mem::size_of;

pub fn load_nodes_from_array(arr: &ArrayView<u64, Ix1>, grids: &Vec<u8>) -> Vec<Node> {
    arr.outer_iter()
        .map(|v| match Node::from_buffer(*v.first().unwrap(), grids) {
            Ok(node) => node,
            Err(msg) => panic!("Failed to load node; {0}; Binary: {1}", msg, hex_dump_u64(*v.first().unwrap())),
        })
        .collect::<Vec<Node>>()
        .try_into()
        .unwrap()
}

pub fn load_permutations_from_array(arr: &ArrayView<u64, Ix1>) -> Vec<Permutation> {
    arr.outer_iter()
        .map(|v| match Permutation::from_buffer(*v.first().unwrap()) {
            Ok(node) => node,
            Err(msg) => panic!("Failed to load permutation; {0}; Binary: {1}", msg, hex_dump_u64(*v.first().unwrap())),
        })
        .collect::<Vec<Permutation>>()
        .try_into()
        .unwrap()
}

pub fn load_children_from_array(arr: &ArrayView<u16, Ix1>) -> Vec<u16> {
    arr.to_vec().try_into().unwrap()
}

#[allow(deprecated)]
pub fn grid_to_numpy(py: Python, grid: &Grid) -> Py<PyArray3<u8>> {
    let cells = grid.cells();
    let x = grid.size().x as usize;
    let y = grid.size().y as usize;
    let bytes: &[u8] = cast_slice(&cells);
    let array = unsafe { PyArray3::<u8>::new(py, [y, x, 2], false) };
    unsafe { array.as_slice_mut().unwrap().copy_from_slice(bytes) }
    array.to_owned()
}

#[allow(deprecated)]
pub fn matches_to_numpy(py: Python, matches: &Matches) -> Py<PyArray1<u32>> {
    let rows: &[u32] = cast_slice(&matches.bitmap);
    let array = unsafe { PyArray1::<u32>::new(py, rows.len(), false) };
    unsafe { array.as_slice_mut().unwrap().copy_from_slice(rows) };
    array.to_owned()
}

#[allow(deprecated)]
pub fn python_from_rule(py: Python, node_index: u16, r: &Rule) -> Py<PyDict> {
    let d = PyDict::new(py);
    d.set_item("node_index", node_index).unwrap();
    d.set_item("flags", r.flags).unwrap();
    d.set_item("output_color", r.output.color.as_u8()).unwrap();
    d.set_item("output_marker", r.output.marker.as_u8()).unwrap();
    d.set_item("neighborhood", grid_to_numpy(py, &r.get_neighborhood())).unwrap();
    d.set_item("conditions", conditions_to_numpy(py, &r.conditions)).unwrap();
    d.into_py(py)
}

#[allow(deprecated)]
pub fn conditions_to_numpy(py: Python, conditions: &Vec<Condition>) -> Py<PyArray2<u8>> {
    let bytes: &[u8] = cast_slice(&conditions);
    let array = unsafe { PyArray2::<u8>::new(py, [conditions.len(), 4], false) };
    unsafe { array.as_slice_mut().unwrap().copy_from_slice(bytes) }
    array.to_owned()
}

pub fn python_from_permutations(py: Python, permutations: &Vec<Permutation>) -> Py<PyList> {
    let l = PyList::empty(py);
    for p in permutations {
        l.append(python_from_permutation(py, p)).unwrap();
    }
    l.into_py(py)
}

pub fn python_from_permutation(py: Python, p: &Permutation) -> Py<PyDict> {
    let d = PyDict::new(py);
    d.set_item("color1", p.a.color.as_u8()).unwrap();
    d.set_item("marker1", p.a.marker.as_u8()).unwrap();
    d.set_item("color2", p.b.color.as_u8()).unwrap();
    d.set_item("marker2", p.b.marker.as_u8()).unwrap();
    d.set_item("orientation", p.orientation.as_u8()).unwrap();
    d.into_py(py)
}

pub fn python_from_record(py: Python<'_>, record: &Record) -> Py<PyDict> {
    let d = PyDict::new(py);
    d.set_item("iteration_index", record.iteration_index).unwrap();
    d.set_item("match_index", record.match_index).unwrap();
    d.set_item("change_index", record.change_index).unwrap();
    d.set_item("rule_index", record.rule_index).unwrap();
    d.set_item("permuted_rule", python_from_rule(py, record.rule_index, &record.permuted_rule)).unwrap();
    d.set_item("permutations_applied", python_from_permutations(py, &record.permutations_applied)).unwrap();
    d.set_item("input", grid_to_numpy(py, &record.input)).unwrap();
    d.set_item("output", grid_to_numpy(py, &record.output)).unwrap();
    d.set_item("matches", matches_to_numpy(py, &record.matches)).unwrap();
    d.set_item("matched", record.matched).unwrap();
    d.set_item("changed", record.changed).unwrap();
    d.set_item("resized", record.resized).unwrap();
    d.into_py(py)
}

pub fn python_from_evaluation_state(py: Python, metadata: PyObject, state: &EvaluationState) -> Result<Py<PyDict>, PyErr> {
    let recording: Vec<Py<PyDict>> = state.recording.iter().map(|step| python_from_record(py, &step)).collect();

    let d = PyDict::new(py);
    d.set_item("metadata", metadata)?;
    d.set_item("result", &state.result.name())?;
    d.set_item("output", grid_to_numpy(py, &state.buffer.current()))?;
    d.set_item("recording", PyList::new(py, recording))?;
    d.set_item("iteration_count", state.iteration_count)?;
    d.set_item("match_count", state.match_count)?;
    d.set_item("change_count", state.change_count)?;
    d.set_item("duration", 1e-9 * state.duration.as_nanos() as f64)?;
    Ok(d.into_py(py))
}

pub fn hex_dump_u64(v: u64) -> String {
    format!(
        "{:02x} {:02x} {:02x} {:02x} {:02x} {:02x} {:02x} {:02x}",
        v as u8,
        (v >> 8) as u8,
        (v >> 16) as u8,
        (v >> 24) as u8,
        (v >> 32) as u8,
        (v >> 40) as u8,
        (v >> 48) as u8,
        (v >> 56) as u8,
    )
}

#[cfg(test)]
pub trait FromLeBytes: Sized {
    fn from_le_bytes(bytes: &[u8]) -> Self;
}

#[cfg(test)]
macro_rules! impl_from_le_bytes {
    ($t:ty, $n:expr) => {
        impl FromLeBytes for $t {
            fn from_le_bytes(bytes: &[u8]) -> Self {
                <$t>::from_le_bytes(bytes.try_into().expect("invalid length"))
            }
        }
    };
}

#[cfg(test)]
impl_from_le_bytes!(u16, 2);
#[cfg(test)]
impl_from_le_bytes!(u32, 4);
#[cfg(test)]
impl_from_le_bytes!(u64, 8);
#[cfg(test)]
impl_from_le_bytes!(i16, 2);
#[cfg(test)]
impl_from_le_bytes!(i32, 4);
#[cfg(test)]
impl_from_le_bytes!(i64, 8);

#[cfg(test)]
pub fn convert_binary<T>(data: Vec<u8>) -> Vec<T>
where
    T: FromLeBytes,
{
    let size = size_of::<T>();
    let mut result = Vec::<T>::with_capacity(data.len() / size);
    for chunk in data.chunks_exact(size) {
        result.push(T::from_le_bytes(chunk));
    }
    result
}

pub fn verify_contiguous(grids: &PyArray4<u16>, expected: &PyArray3<u16>, rules: &PyArray2<u32>, nbs: &PyArray4<u16>, matches: &PyArray3<u32>, costs: &PyArray3<f32>) -> Option<PyResult<()>> {
    if !grids.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("grids must be C-contiguous")));
    }
    if !expected.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("expected must be C-contiguous")));
    }
    if !rules.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("rules must be C-contiguous")));
    }
    if !nbs.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("nbs must be C-contiguous")));
    }
    if !matches.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("matches must be C-contiguous")));
    }
    if !costs.is_c_contiguous() {
        return Some(Err(pyo3::exceptions::PyValueError::new_err("costs must be C-contiguous")));
    }
    None
}

pub fn verify_array_sizes(grids: &PyArray4<u16>, expected: &PyArray3<u16>, rules: &PyArray2<u32>, nbs: &PyArray4<u16>, matches: &PyArray3<u32>, costs: &PyArray3<f32>, options: BatchOptions) {
    assert_eq!(grids.shape()[0], options.batch_size as usize);
    assert_eq!(grids.shape()[1], options.sample_count as usize);
    assert_eq!(grids.shape()[2], options.max_grid_size as usize);
    assert_eq!(grids.shape()[3], options.max_grid_size as usize);

    assert_eq!(expected.shape()[0], options.sample_count as usize);
    assert_eq!(expected.shape()[1], options.max_grid_size as usize);
    assert_eq!(expected.shape()[2], options.max_grid_size as usize);

    assert_eq!(rules.shape()[0], options.batch_size as usize);
    assert_eq!(rules.shape()[1], options.rule_count as usize);

    assert_eq!(nbs.shape()[0], options.batch_size as usize);
    assert_eq!(nbs.shape()[1], options.rule_count as usize);
    assert_eq!(nbs.shape()[2], options.max_nb_size as usize);
    assert_eq!(nbs.shape()[3], options.max_nb_size as usize);

    assert_eq!(matches.shape()[0], options.batch_size as usize);
    assert_eq!(matches.shape()[1], options.sample_count as usize);
    assert_eq!(matches.shape()[2], 32);

    assert_eq!(costs.shape()[0], options.batch_size as usize);
    assert_eq!(costs.shape()[1], options.sample_count as usize);
}
