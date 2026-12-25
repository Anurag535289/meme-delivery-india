extends SceneTree

func _init() -> void:
	var failures: Array[String] = []

	var roast_file := FileAccess.open("res://data/dialogues/starter_roasts.json", FileAccess.READ)
	if roast_file == null:
		failures.append("Could not open starter_roasts.json")
	else:
		var parsed = JSON.parse_string(roast_file.get_as_text())
		roast_file.close()
		if typeof(parsed) != TYPE_DICTIONARY or parsed.get("entries", []).size() < 6:
			failures.append("starter_roasts.json invalid or incomplete")

	var bike_file := FileAccess.open("res://data/vehicles/starter_bikes.json", FileAccess.READ)
	if bike_file == null:
		failures.append("Could not open starter_bikes.json")
	else:
		var parsed_bikes = JSON.parse_string(bike_file.get_as_text())
		bike_file.close()
		if typeof(parsed_bikes) != TYPE_DICTIONARY or parsed_bikes.get("bikes", []).size() != 5:
			failures.append("starter_bikes.json must define 5 bike classes")

	for scene_path in ["res://scenes/boot/boot.tscn", "res://scenes/main_menu/main_menu.tscn"]:
		var packed := load(scene_path)
		if packed == null:
			failures.append("Failed to load scene: " + scene_path)

	if failures.is_empty():
		print("[UNIT TESTS] ALL MILESTONE 1 GODOT HEADLESS TESTS PASSED.")
		quit(0)
	else:
		for f in failures:
			push_error("[UNIT TEST FAIL] " + f)
		quit(1)
