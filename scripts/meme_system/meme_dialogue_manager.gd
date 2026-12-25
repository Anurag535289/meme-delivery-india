extends Node

enum HumorTier {
	CLEAN = 0,
	DESI = 1,
	UNCENSORED = 2
}

const DIALOGUE_PACK_PATH := "res://data/dialogues/starter_roasts.json"

var active_humor_tier: HumorTier = HumorTier.DESI
var active_language: String = "hinglish"
var _entries: Array = []
var _recent_ids: Array[String] = []
const MAX_RECENT_HISTORY := 4


func _ready() -> void:
	active_humor_tier = clampi(int(SaveManager.get_setting("humor_tier", 1)), 0, 2) as HumorTier
	active_language = str(SaveManager.get_setting("language", "hinglish"))
	load_dialogue_pack(DIALOGUE_PACK_PATH)


func load_dialogue_pack(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_warning("[MemeDialogueManager] Pack missing: " + path)
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("entries") and typeof(parsed["entries"]) == TYPE_ARRAY:
		_entries = parsed["entries"]
		return true
	return false


func set_humor_tier(tier: HumorTier) -> void:
	active_humor_tier = tier
	SaveManager.set_setting("humor_tier", int(tier))


func set_language(lang: String) -> void:
	if lang in ["hinglish", "hindi", "english"]:
		active_language = lang
		SaveManager.set_setting("language", lang)


func get_contextual_line(context_tag: String = "any") -> Dictionary:
	var candidates: Array = []
	for entry in _entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var entry_tier := int(entry.get("tier", 0))
		if entry_tier > int(active_humor_tier):
			continue
		var entry_ctx := str(entry.get("context", ""))
		if context_tag != "any" and entry_ctx != context_tag:
			continue
		candidates.append(entry)

	if candidates.is_empty():
		return {
			"id": "fallback",
			"speaker": "Street Bystander",
			"text": "Bhai, delivery time pe kar!"
		}

	var non_recent := candidates.filter(func(item): return not _recent_ids.has(str(item.get("id", ""))))
	var pool: Array = non_recent if not non_recent.is_empty() else candidates
	var chosen: Dictionary = pool[randi() % pool.size()]

	var chosen_id := str(chosen.get("id", ""))
	if chosen_id != "":
		_recent_ids.append(chosen_id)
		if _recent_ids.size() > MAX_RECENT_HISTORY:
			_recent_ids.pop_front()

	var lines: Dictionary = chosen.get("lines", {})
	var text := str(lines.get(active_language, lines.get("hinglish", "")))
	return {
		"id": chosen_id,
		"speaker": str(chosen.get("speaker", "NPC")),
		"context": str(chosen.get("context", "general")),
		"tier": int(chosen.get("tier", 0)),
		"text": text
	}
