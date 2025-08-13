extends Object
class_name Task

const FORMAT_VERSION = 1

enum SizeKind {
	Same=1,
	Fixed,
	Varying,
}

enum ColorKind {
	Same=1,
	Fixed,
	Subset,
	Varying,
}

enum ProgramKind {
	Missing=1,
	Failed,
	Worked,
}

var tid: String

var train_samples: Array[Sample]
var test_samples: Array[Sample]
var program: Program

var size_kind: SizeKind
var color_kind: ColorKind
var program_kind: ProgramKind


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
		"format_version": FORMAT_VERSION,
		"tid": tid,
		"size_kind": size_kind,
		"color_kind": color_kind,
		"program_kind": program_kind,
		"train_samples": save_samples(train_samples),
		"test_samples": save_samples(test_samples),
		"program": program.to_json(),
	}


static func from_json(data: Variant) -> Task:
	# TODO: User visible error once file loading is implemented
	assert(data["application"] == "CAPED", "Not CAPED JSON data")
	
	# TODO: Upgrade from old file version once FORMAT_VERSION is increased
	assert(data[	"format_version"] == FORMAT_VERSION, "Unsupported format version %s, current format version is %d" % [data[	"format_version"], FORMAT_VERSION])
	
	var task = Task.new()
	task.tid = data["tid"]
	task.size_kind = data["size_kind"]
	task.color_kind = data["color_kind"]
	task.program_kind = data["program_kind"]
	task.train_samples = samples_from_json(data["train_samples"])
	task.test_samples = samples_from_json(data["test_samples"])
	task.program = Program.from_json(data["program"])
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


func run() -> bool:
	for sample in train_samples:
		if not program.run(sample):
			return false
	for sample in test_samples:
		if not program.run(sample):
			return false
	return true
