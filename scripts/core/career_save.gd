extends RefCounted
## What the coach has built across every season: which race results the shed
## can point to, the kit it keeps, and which clients have been welcomed. Its
## own file under user://, so a new season never clears it. A finished or
## saved season can always rebuild results and kit, so a failed write loses
## nothing for good.
const JsonSave = preload("res://addons/hatchery/storage/json_save.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const Catalog = preload("res://scripts/core/catalog.gd")

const PATH: String = "user://personal_best_career.json"
const VERSION: int = 1

var store: JsonSave
var catalog: Catalog
var errors: Array[String] = []


## `path` is only changed by checks, which keep to their own files.
func _init(source: Catalog, path: String = PATH) -> void:
	catalog = source
	store = JsonSave.new(path, VERSION, _valid)
	store.schema_key = "schema_version"
	store.noun = "the coaching record"


## Fills `game`'s achievements, kit and welcomed clients (empty on a first run).
func load_into(game: RefCounted) -> void:
	var data: Dictionary = store.load_data()
	game.achievements = (data.get("achievements", []) as Array).duplicate()
	game.kit = (data.get("kit", []) as Array).duplicate()
	game.announced = (data.get("announced", []) as Array).duplicate()


func save(game: RefCounted) -> bool:
	return store.save_data({
		"schema_version": VERSION,
		"achievements": game.achievements.duplicate(),
		"kit": game.kit.duplicate(),
		"announced": game.announced.duplicate(),
	})


func last_error() -> String:
	return store.last_error


func _valid(data: Dictionary) -> bool:
	errors = []
	if not data.get("achievements") is Array:
		errors.append("career: no achievements list")
		return false
	# `kit` and `announced` came after the first records, so may be missing.
	errors.append_array(Unlocks.list().save_problems(data.achievements, "career"))
	_check_ids(data.get("kit", []), catalog.shop_order, "kit")
	_check_ids(data.get("announced", []), catalog.clients.map(func(entry: Dictionary) -> String: return entry.id), "client")
	return errors.is_empty()


func _check_ids(values: Variant, known: Array, noun: String) -> void:
	if not values is Array:
		errors.append("career: %s must be a list" % noun)
		return
	var seen: Array = []
	for id in values:
		if not id is String or not known.has(id):
			errors.append("career: unknown %s %s" % [noun, str(id)])
		elif seen.has(id):
			errors.append("career: %s listed twice %s" % [noun, str(id)])
		seen.append(id)
