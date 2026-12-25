extends Node

const SAVE_PATH := "user://meme_delivery_save.json"
const SAVE_VERSION := 1

var _data: Dictionary = {}


func _ready() -> void:
	load_game()


func _create_default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"player": {
			"money": 500,
			"xp": 0,
			"reputation": 1,
			"current_bike_id": "commuter_100",
			"owned_bikes": ["commuter_100"],
			"unlocked_districts": ["district_01_market"],
			"completed_missions": 0
		},
		"settings": {
			"graphics_tier": -1,
			"humor_tier": 1,
			"language": "hinglish",
			"sfx_volume": 0.9,
			"music_volume": 0.7,
			"control_scheme": "buttons"
		}
	}


func load_game() -> void:
	_data = _create_default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("[SaveManager] Could not open save file for reading.")
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if typeof(parsed) == TYPE_DICTIONARY:
		_merge_dict(_data, parsed)


func save_game() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SaveManager] Failed to open save file for writing.")
		return false

	file.store_string(JSON.stringify(_data, "\t"))
	file.close()
	return true


func get_setting(key: String, default_value = null):
	var settings: Dictionary = _data.get("settings", {})
	return settings.get(key, default_value)


func set_setting(key: String, value) -> void:
	if not _data.has("settings"):
		_data["settings"] = {}
	_data["settings"][key] = value
	save_game()


func get_player_stat(key: String, default_value = null):
	var player: Dictionary = _data.get("player", {})
	return player.get(key, default_value)


func set_player_stat(key: String, value) -> void:
	if not _data.has("player"):
		_data["player"] = {}
	_data["player"][key] = value
	save_game()


func reset_save() -> void:
	_data = _create_default_data()
	save_game()


func _merge_dict(target: Dictionary, source: Dictionary) -> void:
	for k in source.keys():
		if target.has(k) and typeof(target[k]) == TYPE_DICTIONARY and typeof(source[k]) == TYPE_DICTIONARY:
			_merge_dict(target[k], source[k])
		else:
			target[k] = source[k]
