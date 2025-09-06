import time

import numpy as np
import cap_engine


def test_add_one_inplace():
    a = np.random.rand(256, 32, 32).astype(np.float32)
    a = np.ascontiguousarray(a)
    orig = a.copy()

    cap_engine.add_one_inplace(a)
    assert np.allclose(a, orig + 1.0)


def test_add_one_inplace_parallel():
    a = np.random.rand(256, 32, 32).astype(np.float32)
    a = np.ascontiguousarray(a)
    orig = a.copy()

    # Warmup
    count = 1
    cap_engine.add_one_inplace_parallel(a)

    deadline = time.perf_counter() + 3.0
    for i in range(1000000):
        if time.perf_counter() < deadline:
            cap_engine.add_one_inplace_parallel(a)
            count += 1
        else:
            print(f' {a.size * i * 1e-9:.2f}Gops/s ', end='')
            break

    assert np.allclose(a, orig + count)


def test_non_contiguous_rejected():
    a = np.random.rand(256, 32, 32).astype(np.float32)[:, :, ::2]  # not contiguous
    try:
        cap_engine.add_one_inplace(a)
    except ValueError as e:
        assert "C-contiguous" in str(e)
    else:
        raise AssertionError("non-contiguous array should fail")


if __name__ == "__main__":
    test_add_one_inplace()
    test_add_one_inplace_parallel()
    test_non_contiguous_rejected()
    print("all tests passed")
