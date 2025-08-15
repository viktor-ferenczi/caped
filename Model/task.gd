extends Object
class_name Task

# FIXME: Make this configurable
const MAX_VERSIONS = 100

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
	Worked,
}

var tid: String

var train_samples: Array[Sample]
var test_samples: Array[Sample]
var program: Program

var size_kind: SizeKind = SizeKind.Any
var color_kind: ColorKind = ColorKind.Any
var program_kind: ProgramKind = ProgramKind.Any

# Runtime only undo buffer
var versions: Array[Program] = []
var next_version: int = 0


func get_train_count() -> int:
	return len(self.train_samples)

func get_test_count() -> int:
	return len(self.test_samples)

func get_size_kind_name() -> String:
	return SizeKind.keys()[self.size_kind-1]

func get_color_kind_name() -> String:
	return ColorKind.keys()[self.color_kind-1]

func get_program_kind_name() -> String:
	return ProgramKind.keys()[self.program_kind-1]

func get_sort_tuple() -> Array:
	return [tid, len(train_samples), len(test_samples), size_kind, color_kind, program_kind]


func to_json() -> Variant:
	return {
		"application": "CAPED",
		"format_version": Application.FORMAT_VERSION,
		"type": "Task",
		"tid": tid,
		"size_kind": size_kind,
		"color_kind": color_kind,
		"program_kind": program_kind,
		"train_samples": save_samples(train_samples),
		"test_samples": save_samples(test_samples),
		"program": program.to_json(),
	}


static func from_json(data: Variant) -> Task:
	assert(data["application"] == "CAPED", "Not CAPED JSON data")
	assert(data[	"format_version"] == Application.FORMAT_VERSION, "Unsupported format version %s, current format version is %d" % [data[	"format_version"], Application.FORMAT_VERSION])
	assert(data["type"] == "Task", "Not a task")
	
	var task = Task.new()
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
		samples.append(Sample.from_json(sample_data))
	return samples


static func save_samples(samples: Array[Sample]) -> Variant:
	var data = []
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
	while next_version > MAX_VERSIONS:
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


### Evaluation


func run() -> void:
	for sample in train_samples:
		program.run(sample)
	for sample in test_samples:
		program.run(sample)


func is_solved() -> bool:
	for sample in train_samples:
		if not sample.is_solved():
			return false
	for sample in test_samples:
		if not sample.is_solved():
			return false
	return true


func has_evaluated(node: ProgNode) -> bool:
	for sample in train_samples:
		if sample.states.has(node.pnid):
			return true
		break
	return false


### Storage


func try_load_program() -> bool:
	var filename := "%s.program.caped.json" % tid
	var path := "%s/%s" % [Application.program_dir, filename]
	if not FileAccess.file_exists(path):
		return false
		
	var program_json := FileAccess.get_file_as_string(path)
	var program_data = JSON.parse_string(program_json)
	program = Program.from_json(program_data)
	
	return true


func save_program() -> bool:
	if program == null:
		return false
	
	var filename := "%s.program.caped.json" % tid
	var path := "%s/%s" % [Application.program_dir, filename]
	var path_bak := "%s.bak" % path

	var program_data = program.to_json()
	var program_json := JSON.stringify(program_data, "  ", false)
	
	if not DirAccess.dir_exists_absolute(Application.program_dir):
		DirAccess.make_dir_recursive_absolute(Application.program_dir)
	
	if FileAccess.file_exists(path):
		var existing_json := FileAccess.get_file_as_string(path)
		if existing_json == program_json:
			return false
		var file_bak := FileAccess.open(path_bak, FileAccess.WRITE)
		file_bak.store_string(existing_json)
		file_bak.close()

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(program_json)
	file.close()
	
	return true
