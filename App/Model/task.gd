extends Object
class_name Task

enum SizeKind {
	Any=0,
	Same,
	Fixed,
	Varying,
}

enum ColorKind {
	Any=0,
	Same,
	Fixed,
	Subset,
	Varying,
}

enum ProgramKind {
	Any=0,
	Missing,
	Failed,
	Solved,
	Example,
}

var tid: String

var train_samples: Array[Sample]
var test_samples: Array[Sample]

var program: Program

var size_kind: SizeKind = SizeKind.Any
var color_kind: ColorKind = ColorKind.Any
var program_kind: ProgramKind = ProgramKind.Any

# Undo buffer
var versions: Array[Program] = []
var next_version: int

# Best complexity retrieved from the server
var best_complexity: int = -1


func get_train_count() -> int:
	return len(train_samples)

func get_test_count() -> int:
	return len(test_samples)

func get_size_kind_name() -> String:
	return SizeKind.keys()[size_kind-1]

func get_color_kind_name() -> String:
	return ColorKind.keys()[color_kind-1]

func get_program_kind_name() -> String:
	return ProgramKind.keys()[program_kind-1]

func get_sort_tuple() -> Array[Variant]:
	return [
		tid, 
		len(train_samples), 
		len(test_samples), 
		size_kind, 
		color_kind, 
		program_kind,
		program.complexity if program != null and program.complexity >= 0 else 999999999,
		best_complexity if best_complexity >= 0 else 999999999,
	]


func to_json() -> Variant:
	return {
		"tid": tid,
		"size_kind": size_kind,
		"color_kind": color_kind,
		"program_kind": program_kind,
		"train_samples": save_samples(train_samples),
		"test_samples": save_samples(test_samples),
		"program": program.to_json(),
	}


static func from_json(data: Variant) -> Task:
	var task := Task.new()
	task.tid = data["tid"]
	task.size_kind = data["size_kind"]
	task.color_kind = data["color_kind"]
	task.program_kind = data["program_kind"]
	task.train_samples = samples_from_json(data["train_samples"])
	task.test_samples = samples_from_json(data["test_samples"])
	task.program = Program.from_json(data["program"]) if data["program"] != null else null
	return task


static func samples_from_json(data: Array) -> Array[Sample]:
	var samples: Array[Sample] = []
	for sample_data in data:
		var sample: Sample = Sample.from_json(sample_data)
		samples.append(sample)
	return samples


static func save_samples(samples: Array[Sample]) -> Variant:
	var data: Array[Variant] = []
	for sample in samples:
		data.append(sample.to_json())
	return data


### Undo/redo


func save_version():
	# Remove any redo versions
	while len(versions) > next_version:
		versions.pop_back()
	
	# Record the current version
	versions.append(program.clone())
	next_version += 1
	
	# Remove the oldest version if the buffer is full
	while next_version > Application.max_undo_buffer_size:
		versions.pop_front()
		next_version -= 1


func undo():
	if next_version > 1:
		next_version -= 1
		program = versions[next_version - 1]
	

func redo():
	if next_version < len(versions):
		next_version += 1
		program = versions[next_version - 1]


### Storage


func try_load_program() -> bool:
	var filename := "%s.program.caped.json" % tid
	var path := "%s/%s" % [Application.program_dir, filename]
	if not FileAccess.file_exists(path):
		program_kind = ProgramKind.Missing
		return false
		
	var json := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(json)
	if data == null:
		program_kind = ProgramKind.Missing
		return false
		
	program = Program.from_json(data)
	if program.root.child_count() == 0:
		program = null
		program_kind = ProgramKind.Missing
		return false
	
	if program.root.children.is_empty():
		set_missing()
	else:
		set_solved(program.solved)
		
	return true


func try_load_example() -> bool:
	var path := "res://Resources/Data/Examples/%s.program.caped.json" % tid
	if not FileAccess.file_exists(path):
		return false

	var json := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(json)
	if data == null:
		program_kind = ProgramKind.Missing
		return false
		
	program = Program.from_json(data)
	program_kind = ProgramKind.Example
	return true


func has_example() -> bool:
	var path := "res://Resources/Data/Examples/%s.program.caped.json" % tid
	return FileAccess.file_exists(path)


func set_solved(solved: bool):
	program.solved = solved
	program_kind = ProgramKind.Solved if solved else ProgramKind.Failed


func set_missing():
	program.solved = false
	program.program_kind = Task.ProgramKind.Missing


func save_program() -> bool:
	if program == null:
		if Application.DEBUG:
			print("No program to save for task %s" % tid)
		return false
	
	var filename := "%s.program.caped.json" % tid
	var path := "%s/%s" % [Application.program_dir, filename]
	var path_bak := "%s.bak" % path

	var program_data = program.to_json()
	Application.add_data_version(program_data, "Program")
	var program_json := JSON.stringify(program_data, "  ")
	
	if not DirAccess.dir_exists_absolute(Application.program_dir):
		DirAccess.make_dir_recursive_absolute(Application.program_dir)
	
	if FileAccess.file_exists(path):
		var existing_json := FileAccess.get_file_as_string(path)
		if existing_json == program_json:
			if Application.DEBUG:
				print("Program already saved for task %s" % tid)
			return false
		var file_bak := FileAccess.open(path_bak, FileAccess.WRITE)
		file_bak.store_string(existing_json)
		file_bak.close()

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(program_json)
	file.close()	
	
	if Application.DEBUG:
		print("Program saved for task %s" % tid)
		
	return true
