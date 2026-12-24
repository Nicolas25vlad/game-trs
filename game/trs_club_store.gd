extends RefCounted
class_name TRSClubStore

const SAVE_VERSION := 1
const DEFAULT_PATH := "user://trs_clubs.json"

var _path: String
var _overrides: Dictionary = {}
var _custom_clubs: Array[Dictionary] = []
var _read_only := false

func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	_load()

func apply_to_catalog(source_catalog: Dictionary) -> Dictionary:
	var catalog: Dictionary = source_catalog.duplicate(true)
	var clubs: Array[Dictionary] = []
	for source_club: Dictionary in catalog.get("clubs", []):
		var id := str(source_club.get("id", ""))
		if _overrides.has(id):
			var override: Dictionary = _overrides[id].duplicate(true)
			override["builtin"] = true
			override["edited"] = true
			clubs.append(override)
		else:
			clubs.append(source_club)
	for club: Dictionary in _custom_clubs:
		clubs.append(club.duplicate(true))
	catalog["clubs"] = clubs
	return catalog

func save_club(club: Dictionary, source_catalog: Dictionary) -> bool:
	var id := str(club.get("id", ""))
	if id.is_empty() or not club.get("players") is Array or club["players"].size() != 11:
		return false
	var overrides := _overrides.duplicate(true)
	var custom_clubs := _custom_clubs.duplicate(true)
	var stored := club.duplicate(true)
	if _contains_builtin(source_catalog, id):
		stored["builtin"] = true
		stored["edited"] = true
		overrides[id] = stored
	else:
		stored["builtin"] = false
		stored["edited"] = false
		var found := false
		for index in range(custom_clubs.size()):
			if str(custom_clubs[index].get("id", "")) == id:
				custom_clubs[index] = stored
				found = true
				break
		if not found:
			custom_clubs.append(stored)
	return _persist(overrides, custom_clubs)

func delete_club(id: String, source_catalog: Dictionary) -> bool:
	if _contains_builtin(source_catalog, id):
		return false
	var custom_clubs := _custom_clubs.duplicate(true)
	for index in range(custom_clubs.size()):
		if str(custom_clubs[index].get("id", "")) == id:
			custom_clubs.remove_at(index)
			return _persist(_overrides.duplicate(true), custom_clubs)
	return false

func restore_default(id: String, source_catalog: Dictionary) -> bool:
	if not _contains_builtin(source_catalog, id) or not _overrides.has(id):
		return false
	var overrides := _overrides.duplicate(true)
	overrides.erase(id)
	return _persist(overrides, _custom_clubs.duplicate(true))

func _load() -> void:
	for suffix: String in ["", ".bak"]:
		var candidate := _path + suffix
		if not FileAccess.file_exists(candidate):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate)) != OK:
			continue
		var data: Variant = parser.data
		if not data is Dictionary:
			continue
		var version := int(data.get("version", 0))
		if version > SAVE_VERSION:
			_read_only = true
			return
		if version != SAVE_VERSION:
			continue
		_overrides = data.get("overrides", {}).duplicate(true)
		for club: Variant in data.get("clubs", []):
			if club is Dictionary:
				_custom_clubs.append(club)
		return

func _persist(overrides: Dictionary, custom_clubs: Array[Dictionary]) -> bool:
	if _read_only:
		return false
	var data := {"version": SAVE_VERSION, "overrides": overrides, "clubs": custom_clubs}
	var temp_path := _path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(JSON.stringify(data))
	file.close()
	if not written:
		return false
	var absolute_path := ProjectSettings.globalize_path(_path)
	var absolute_temp := ProjectSettings.globalize_path(temp_path)
	var absolute_backup := absolute_path + ".bak"
	if FileAccess.file_exists(absolute_path):
		if FileAccess.file_exists(absolute_backup):
			DirAccess.remove_absolute(absolute_backup)
		var backup_error := DirAccess.rename_absolute(absolute_path, absolute_backup)
		if backup_error != OK:
			return false
	var save_error := DirAccess.rename_absolute(absolute_temp, absolute_path)
	if save_error != OK:
		if FileAccess.file_exists(absolute_backup):
			DirAccess.rename_absolute(absolute_backup, absolute_path)
		return false
	_overrides = overrides
	_custom_clubs = custom_clubs
	return true

func _contains_builtin(catalog: Dictionary, id: String) -> bool:
	for club: Dictionary in catalog.get("clubs", []):
		if str(club.get("id", "")) == id and club.get("builtin", true):
			return true
	return false
