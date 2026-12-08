extends RefCounted
## What the coach has achieved across every season (which race results the
## shed can point to), in its own file under user:// so a new season never
## clears it. Saved when the marathon is run; a finished season's save can
## always rebuild it, so a failed write loses nothing for good.
const JsonSave = preload("res://addons/hatchery/storage/json_save.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")

const PATH: String = "user://personal_best_career.json"
const VERSION: int = 1

var store: JsonSave
var errors: Array[String] = []


## `path` is only changed by checks, which keep to their own files.
func _init(path: String = PATH) -> void:
	store = JsonSave.new(path, VERSION, _valid)
	store.schema_key = "schema_version"
	store.noun = "the coaching record"


## Achievement ids earned so far ([] on a first run).
func load_achievements() -> Array:
	var data: Dictionary = store.load_data()
	return (data.get("achievements", []) as Array).duplicate()


func save(achievements: Array) -> bool:
	return store.save_data({"schema_version": VERSION, "achievements": achievements.duplicate()})


func last_error() -> String:
	return store.last_error


func _valid(data: Dictionary) -> bool:
	errors = []
	if not data.get("achievements") is Array:
		errors.append("career: no achievements list")
		return false
	var known: Array = Unlocks.ids()
	var seen: Array = []
	for id in data.achievements:
		if not id is String or not known.has(id):
			errors.append("career: unknown achievement " + str(id))
		elif seen.has(id):
			errors.append("career: achievement listed twice " + str(id))
		seen.append(id)
	return errors.is_empty()
