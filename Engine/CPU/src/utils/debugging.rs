#[macro_export]
#[cfg(feature = "debug-print")]
macro_rules! dprintln {
    ($($arg:tt)*) => {
        println!($($arg)*);
    };
}

#[macro_export]
#[cfg(not(feature = "debug-print"))]
macro_rules! dprintln {
    ($($arg:tt)*) => {};
}

#[macro_export]
#[cfg(feature = "trace-print")]
macro_rules! tprintln {
    ($($arg:tt)*) => {
        println!($($arg)*);
    };
}

#[macro_export]
#[cfg(not(feature = "trace-print"))]
macro_rules! tprintln {
    ($($arg:tt)*) => {};
}
