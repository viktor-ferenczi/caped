#[cfg(test)]
mod tests {
    use crate::cap::cell::Cell;
    use crate::cap::evaluation::{EvaluationOptions, EvaluationResult, EvaluationState};
    use crate::cap::flag::Flag;
    use crate::cap::grid::Grid;
    use crate::cap::group::Group;
    use crate::cap::node::Node;
    use crate::cap::permutation::{Orientation, Permutation};
    use crate::cap::program::Program;
    use crate::cap::rule::Rule;
    use crate::cap::vec2::Vec2;
    use crate::utils::conversion::convert_binary;
    use std::collections::BTreeSet;
    use std::io::Error;
    use std::time::{Duration, Instant};
    use std::{env, fs};

    const TEST_DATA_DIR: &str = "../data/test_data";

    #[rustfmt::skip]
    const CORRECT_ORIENTATIONS: &'static str = "\
1  •  2  |  1↖ •• 2↗ 
•  0  •  |  •• 0X •• 
4  •  3  |  4↙ •• 3↘ 

4  •  1  |  4↖ •• 1↗ 
•  0  •  |  •• 0X •• 
3  •  2  |  3↙ •• 2↘ 

3  •  4  |  3↖ •• 4↗ 
•  0  •  |  •• 0X •• 
2  •  1  |  2↙ •• 1↘ 

2  •  3  |  2↖ •• 3↗ 
•  0  •  |  •• 0X •• 
1  •  4  |  1↙ •• 4↘ 

2  •  1  |  2↖ •• 1↗ 
•  0  •  |  •• 0X •• 
3  •  4  |  3↙ •• 4↘ 

3  •  2  |  3↖ •• 2↗ 
•  0  •  |  •• 0X •• 
4  •  1  |  4↙ •• 1↘ 

4  •  3  |  4↖ •• 3↗ 
•  0  •  |  •• 0X •• 
1  •  2  |  1↙ •• 2↘ 

1  •  4  |  1↖ •• 4↗ 
•  0  •  |  •• 0X •• 
2  •  3  |  2↙ •• 3↘ 
";

    #[test]
    fn test_permutation() {
        let s = 3;
        let mut original = Grid::create(Vec2::new(s, s), Cell::UNCONSTRAINED);

        original.set_cell(Vec2::new(1, 1), Cell::from_u8_pair(0, 23).unwrap());

        original.set_cell(Vec2::new(0, 0), Cell::from_u8_pair(1, 1 * 25 + 14).unwrap());
        original.set_cell(Vec2::new(2, 0), Cell::from_u8_pair(2, 2 * 25 + 15).unwrap());
        original.set_cell(Vec2::new(2, 2), Cell::from_u8_pair(3, 3 * 25 + 17).unwrap());
        original.set_cell(Vec2::new(0, 2), Cell::from_u8_pair(4, 4 * 25 + 16).unwrap());

        println!("Size: {}x{}", s, s);
        println!("");
        println!("Original:");
        println!("{}", original);

        let mut verification: Vec<String> = vec![];
        for orientation in 0..8 {
            let mut rule = Rule::new(0, original.clone(), Cell::EMPTY);

            let permutation = Permutation {
                a: Cell::EMPTY,
                b: Cell::EMPTY,
                orientation: Orientation::from_u8(orientation).unwrap(),
            };

            rule.apply_permutation(&permutation);

            let reoriented = rule.get_neighborhood();
            println!("Reoriented [{}]:", orientation);
            println!("{}", reoriented);

            verification.push(format!("{}", reoriented))
        }

        let verification = verification.join("\n");
        assert_eq!(verification.trim_end(), CORRECT_ORIENTATIONS.trim_end());
    }

    #[test]
    fn test_run_simple_program() {
        let cwd = env::current_dir().unwrap();
        println!("{}", cwd.display());
        let nodes = vec![
            // 0: Root
            Node::Group(Group {
                flags: Flag::GroupType as u16,
                permutations: 0,
                children: 0,
                permutation_count: 0,
                child_count: 1,
            }),
            // 1: Group
            Node::Group(Group {
                flags: Flag::GroupType as u16,
                permutations: 0,
                children: 1,
                permutation_count: 0,
                child_count: 7,
            }),
            // 2: Unconstrained rule, output does nothing => no change, only matches
            Node::Rule(Rule::new(
                Flag::RuleType as u16 | Flag::RecordMatch as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(0xf, 0xff).unwrap()),
                Cell::from_u8_pair(0xf, 0xff).unwrap(),
            )),
            // 3: Rule does not match anywhere => no change, no matches
            Node::Rule(Rule::new(
                Flag::RuleType as u16 | Flag::RecordMatch as u16 | Flag::RecordChange as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(0xf, 234).unwrap()),
                Cell::from_u8_pair(7, 77).unwrap(),
            )),
            // 4: Color 5 => 4, single match
            Node::Rule(Rule::new(
                Flag::RuleType as u16 | Flag::Single as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(5, 0xff).unwrap()),
                Cell::from_u8_pair(4, 0xff).unwrap(),
            )),
            // 5: Marker 24 => 23
            Node::Rule(Rule::new(
                Flag::RuleType as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(0xf, 24).unwrap()),
                Cell::from_u8_pair(0xf, 23).unwrap(),
            )),
            // 6: Color empty => 9
            Node::Rule(Rule::new(
                Flag::RuleType as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(0xe, 0xff).unwrap()),
                Cell::from_u8_pair(9, 24).unwrap(),
            )),
            // 7: Color 4 without marker => color 6 marker 22
            Node::Rule(Rule::new(
                Flag::RuleType as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(4, 0xfe).unwrap()),
                Cell::from_u8_pair(6, 22).unwrap(),
            )),
            // 8: Color 5 and marker 23 => color 8 and delete marker
            Node::Rule(Rule::new(
                Flag::RuleType as u16 | Flag::RecordChange as u16,
                Grid::create(Vec2::new(1, 1), Cell::from_u8_pair(5, 23).unwrap()),
                Cell::from_u8_pair(8, 0xfd).unwrap(),
            )),
        ];

        let permutations = vec![];

        let children = vec![1, 2, 3, 4, 5, 6, 7, 8];

        let program = Program { nodes, permutations, children };

        let options = EvaluationOptions {
            max_iterations: 99,
            max_steps: 99,
            max_repetitions: 99,
            max_depth: 99,
            max_grid_size: Vec2::new(32, 32),
            allow_recording: true,
        };

        let mut input = Grid::create(Vec2::new(3, 2), Cell::from_u8_pair(0xe, 0xff).unwrap());
        input.set_cell(Vec2::new(0, 0), Cell::from_u8_pair(0, 0xff).unwrap());
        input.set_cell(Vec2::new(1, 0), Cell::from_u8_pair(5, 0xff).unwrap());
        input.set_cell(Vec2::new(2, 0), Cell::from_u8_pair(0xe, 0xff).unwrap());
        input.set_cell(Vec2::new(0, 1), Cell::from_u8_pair(0, 24).unwrap());
        input.set_cell(Vec2::new(1, 1), Cell::from_u8_pair(5, 24).unwrap());
        input.set_cell(Vec2::new(2, 1), Cell::from_u8_pair(0xe, 24).unwrap());
        let mut state = EvaluationState::new(input, Vec2::ZERO, options);
        program.run(&mut state);

        match state.result {
            EvaluationResult::Halted => {
                assert!(true)
            }
            _ => {
                assert!(false, "Not halted: {}", state.result.name())
            }
        }

        assert_eq!(state.change_count, 5);
        assert_eq!(state.iteration_count, 7);
        assert_eq!(state.recording.len(), 2);

        let matched = state.recording.first().unwrap();
        let changed = state.recording.last().unwrap();

        assert_eq!(matched.changed, false);
        assert_eq!(matched.rule_index, 2);
        assert_eq!(matched.iteration_index, 0);
        assert_eq!(matched.change_index, 0);

        assert_eq!(changed.changed, true);
        assert_eq!(changed.rule_index, 8);
        assert_eq!(changed.iteration_index, 6);
        assert_eq!(changed.change_index, 4);

        let out = &changed.output;
        assert_eq!(out.get_cell(Vec2::new(0, 0)), Cell::from_u8_pair(0, 0xff).unwrap());
        assert_eq!(out.get_cell(Vec2::new(1, 0)), Cell::from_u8_pair(6, 22).unwrap());
        assert_eq!(out.get_cell(Vec2::new(2, 0)), Cell::from_u8_pair(9, 24).unwrap());
        assert_eq!(out.get_cell(Vec2::new(0, 1)), Cell::from_u8_pair(0, 23).unwrap());
        assert_eq!(out.get_cell(Vec2::new(1, 1)), Cell::from_u8_pair(8, 0xff).unwrap());
        assert_eq!(out.get_cell(Vec2::new(2, 1)), Cell::from_u8_pair(9, 24).unwrap());
    }

    #[test]
    fn test_run_programs() {
        let base_names = get_test_base_names().expect("Found tests in the test_data folder");
        assert_ne!(base_names.len(), 0, "No test data has been saved yet. Run the Python test suite first!");

        for base_name in base_names.iter() {
            test_run_sample(base_name);
        }
    }

    fn test_run_sample(base_name: &str) {
        println!("Testing sample: {}", base_name);
        let program = load_test_program(base_name).expect("Valid test program");

        let options = EvaluationOptions {
            max_iterations: 1000000,
            max_steps: 4096,
            max_repetitions: 4096,
            max_depth: 15,
            max_grid_size: Vec2::new(32, 32),
            allow_recording: true,
        };

        let sample_input = load_test_grid(base_name, "input").expect("Valid grid image");
        let sample_output = load_test_grid(base_name, "output").expect("Valid grid image");

        let mut state = EvaluationState::new(sample_input.clone(), Vec2::ZERO, options);
        program.run(&mut state);

        println!("  Steps: {}", state.change_count);
        println!("  Iterations: {}", state.iteration_count);

        if !state.result.has_halted() {
            println!("  FAILED: {}", state.result.name());
            assert!(false, "Not halted: {}", state.result.name());
        }

        let output = state.grid;
        assert_eq!(output.size(), sample_output.size(), "Wrong output size");

        let has_same_colors = output.has_same_colors(&sample_output);
        if !has_same_colors {
            println!("Wrong output colors");
            println!();
            println!("Actual:\n{}", output);
            println!();
            println!("Expected:\n{}", sample_output);
            println!();
        }
        
        assert_eq!(format!("{}", output), format!("{}", sample_output), "Wrong output colors");

        println!("  PASSED");
        println!("---");
    }

    #[test]
    fn test_benchmark_programs() {
        let base_names = get_test_base_names().expect("Found tests in the test_data folder");
        assert_ne!(base_names.len(), 0, "No test data has been saved yet. Run the Python test suite first!");

        let mut total_duration = Duration::new(0, 0);
        for base_name in base_names.iter() {
            total_duration += test_benchmark_sample(base_name);
        }
        println!();
        println!("Total minimum duration: {:?}", total_duration);
    }

    fn test_benchmark_sample(base_name: &str) -> Duration {
        println!("Benchmarking sample: {}", base_name);
        let program = load_test_program(base_name).expect("Valid test program");
        let sample_input = load_test_grid(base_name, "input").expect("Valid grid image");
        let sample_output = load_test_grid(base_name, "output").expect("Valid grid image");

        let mut options = EvaluationOptions {
            max_iterations: 1000000,
            max_steps: 4096,
            max_repetitions: 4096,
            max_depth: 15,
            max_grid_size: Vec2::new(32, 32),
            allow_recording: true,
        };

        // Warm up the CPU cache and determine the iteration count
        let mut state = EvaluationState::new(sample_input.clone(), Vec2::ZERO, options);
        program.run(&mut state);
        let iteration_count = state.iteration_count;

        // Find the minimum duration of multiple runs
        options.allow_recording = false;
        let mut min_duration: Duration = Duration::from_secs(999);
        for _ in 0..10 {
            let mut state = EvaluationState::new(sample_input.clone(), Vec2::ZERO, options);
            let started = Instant::now();
            program.run(&mut state);
            let finished = Instant::now();
            assert!(state.result.has_halted(), "FAILED: {}", state.result.name());
            assert!(state.grid.has_same_colors(&sample_output), "Wrong output colors");
            let duration = finished.duration_since(started);
            if duration < min_duration {
                min_duration = duration;
            }
        }

        println!("Iterations: {:?}", iteration_count);
        println!("Iteration: {:?}", min_duration / iteration_count);
        println!("Duration: {:?}", min_duration);
        println!("---");
        
        min_duration
    }

    fn load_test_grid(base_name: &str, suffix: &str) -> Result<Grid, Error> {
        let data = fs::read(format!("{TEST_DATA_DIR}/{0}.{1}.bin", base_name, suffix))?;
        let grid = match Grid::from_buffer(&data, 0) {
            Ok(grid) => grid,
            Err(msg) => panic!("{}", msg),
        };
        Ok(grid)
    }

    fn load_test_program(base_name: &str) -> Result<Program, Error> {
        let nodes = fs::read(format!("{TEST_DATA_DIR}/{0}.nodes.bin", base_name))?;
        let permutations = fs::read(format!("{TEST_DATA_DIR}/{0}.permutations.bin", base_name))?;
        let children = fs::read(format!("{TEST_DATA_DIR}/{0}.children.bin", base_name))?;
        let grids = fs::read(format!("{TEST_DATA_DIR}/{0}.grids.bin", base_name))?;

        let nodes = convert_binary::<u64>(nodes);
        let permutations = convert_binary::<u64>(permutations);
        let children = convert_binary::<u16>(children);

        let nodes: Vec<Node> = nodes.iter().map(|d| Node::from_buffer(*d, &grids).expect("Valid test data")).collect();
        let permutations: Vec<Permutation> = permutations.iter().map(|d| Permutation::from_buffer(*d).expect("Valid test data")).collect();

        Ok(Program { nodes, permutations, children })
    }

    fn get_test_base_names() -> Result<Box<Vec<String>>, Error> {
        let dir = TEST_DATA_DIR;
        let mut prefixes = BTreeSet::new();

        for entry in fs::read_dir(dir)? {
            let entry = entry?;
            if entry.file_type()?.is_file() {
                if let Some(name) = entry.file_name().to_str() {
                    if let Some((prefix, _)) = name.split_once('.') {
                        prefixes.insert(prefix.to_string());
                    }
                }
            }
        }

        let mut base_names: Vec<String> = prefixes.iter().map(|s| s.to_owned()).collect();
        base_names.sort();

        Ok(Box::new(base_names))
    }
}
