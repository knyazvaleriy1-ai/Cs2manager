extends Node
## Автолоад "Game": глобальное состояние, сейвы, доступ к миру карьеры.

signal world_changed

var main: Control = null
var world: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	DirAccess.make_dir_recursive_absolute(save_dir())
	DirAccess.make_dir_recursive_absolute(db_dir())


## Папка сохранений — рядом с игрой (в папке игры), как просил дизайн.
func save_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://saves")
	return OS.get_executable_path().get_base_dir().path_join("saves")


## Папка пользовательских баз данных.
func db_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://databases")
	return OS.get_executable_path().get_base_dir().path_join("databases")


func list_saves() -> Array:
	var out: Array = []
	var dir := DirAccess.open(save_dir())
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".cs2save"):
			var path := save_dir().path_join(fname)
			var meta := _read_save_meta(path)
			meta["path"] = path
			meta["file"] = fname
			meta["mtime"] = FileAccess.get_modified_time(path)
			out.append(meta)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return a["mtime"] > b["mtime"])
	return out


func _read_save_meta(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"name": path.get_file(), "date_str": "?", "team": "?"}
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {"name": path.get_file(), "date_str": "?", "team": "?"}
	var meta: Dictionary = data.get("meta", {})
	return {
		"name": meta.get("name", path.get_file()),
		"date_str": meta.get("date_str", "?"),
		"team": meta.get("team", "?"),
	}


## Сохраняет ВЕСЬ мир в файл .cs2save (JSON) в папке игры.
func save_world(save_name: String = "") -> String:
	if world.is_empty():
		return ""
	if save_name == "":
		save_name = str(world.get("save_name", "career"))
	world["save_name"] = save_name
	var team_name := "—"
	var team: Dictionary = get_player_team()
	if not team.is_empty():
		team_name = str(team["name"])
	var payload := {
		"meta": {
			"name": save_name,
			"version": 1,
			"date_str": Cal.date_str(world["date"]),
			"team": team_name,
			"saved_at": Time.get_datetime_string_from_system(),
		},
		"world": world,
	}
	var fname := save_name.validate_filename() + ".cs2save"
	var path := save_dir().path_join(fname)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось записать сейв: " + path)
		return ""
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return path


func load_world(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY or not data.has("world"):
		return false
	world = data["world"]
	world_changed.emit()
	return true


func latest_save_path() -> String:
	var saves := list_saves()
	if saves.is_empty():
		return ""
	return saves[0]["path"]


func get_player_team() -> Dictionary:
	if world.is_empty():
		return {}
	var tid: int = int(world.get("player_team_id", -1))
	return get_team(tid)


func get_team(team_id: int) -> Dictionary:
	for t: Dictionary in world.get("teams", []):
		if int(t["id"]) == team_id:
			return t
	return {}


func money_str(amount: float) -> String:
	var neg := amount < 0
	var n := int(round(absf(amount)))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	if neg:
		return "-$" + out
	return "$" + out
