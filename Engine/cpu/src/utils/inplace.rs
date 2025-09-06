use numpy::PyArray3;
use pyo3::prelude::*;
use rayon::prelude::*;

pub fn add_one_inplace_impl(_py: Python, arr: &PyArray3<f32>) -> PyResult<()> {
    if !arr.is_c_contiguous() {
        return Err(pyo3::exceptions::PyValueError::new_err("array must be C-contiguous"));
    }
    let mut view = unsafe { arr.as_array_mut() };
    for elem in view.iter_mut() {
        *elem += 1.0;
    }
    Ok(())
}

pub fn add_one_inplace_parallel_impl(py: Python, arr: &PyArray3<f32>) -> PyResult<()> {
    if !arr.is_c_contiguous() {
        return Err(pyo3::exceptions::PyValueError::new_err("array must be C-contiguous"));
    }

    let arr_owned = arr.to_owned();

    // SAFETY: C-contiguous, dtype f32, array kept alive by arr_owned
    let mut_slice: &mut [f32] = unsafe {
        let mut view = arr.as_array_mut(); // keep view as a named mutable binding
        let ptr = view.as_mut_ptr();
        let len = view.len();
        std::slice::from_raw_parts_mut(ptr, len)
    };

    py.allow_threads(|| {
        mut_slice.par_iter_mut().for_each(|v| *v += 1.0);
    });

    drop(arr_owned);
    Ok(())
}
