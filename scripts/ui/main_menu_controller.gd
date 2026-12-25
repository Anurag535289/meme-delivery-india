extends Control

@onready var fps_label: Label = $SafeMargin/TopBar/DiagnosticsLabel
@onready var roast_speaker_label: Label = $SafeMargin/RoastPreviewCard/VBox/SpeakerLabel
@onready var roast_text_label: Label = $SafeMargin/RoastPreviewCard/VBox/LineLabel
@onready var graphics_btn: Button = $SafeMargin/BottomPanel/HBox/GraphicsButton
@onready var humor_btn: Button = $SafeMargin/BottomPanel/HBox/HumorButton
@onready var lang_btn: Button = $SafeMargin/BottomPanel/HBox/LanguageButton
@onready var test_roast_btn: Button = $SafeMargin/BottomPanel/HBox/TestRoastButton
@onready var camera_pivot: Node3D = $Backdrop3D/CameraPivot

const HUMOR_LABELS := ["CLEAN", "DESI", "UNCENSORED"]
const LANGUAGES := ["hinglish", "hindi", "english"]


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.MAIN_MENU)
	graphics_btn.pressed.connect(_on_cycle_graphics)
	humor_btn.pressed.connect(_on_cycle_humor)
	lang_btn.pressed.connect(_on_cycle_language)
	test_roast_btn.pressed.connect(_on_test_roast)
	_refresh_labels()
	_on_test_roast()


func _process(delta: float) -> void:
	if camera_pivot != null:
		camera_pivot.rotate_y(delta * 0.12)
	var cfg := GraphicsManager.get_active_config()
	fps_label.text = "FPS: %d | Tier: %s | GPU: %s | Rs.%d" % [
		Engine.get_frames_per_second(),
		str(cfg.get("name", "MED")),
		RenderingServer.get_video_adapter_name().left(18),
		int(SaveManager.get_player_stat("money", 500))
	]


func _on_cycle_graphics() -> void:
	var next_tier := (int(GraphicsManager.current_tier) + 1) % 3
	GraphicsManager.apply_tier(next_tier as GraphicsManager.GraphicsTier)
	_refresh_labels()


func _on_cycle_humor() -> void:
	var next_humor := (int(MemeDialogueManager.active_humor_tier) + 1) % 3
	MemeDialogueManager.set_humor_tier(next_humor as MemeDialogueManager.HumorTier)
	_refresh_labels()
	_on_test_roast()


func _on_cycle_language() -> void:
	var idx := LANGUAGES.find(MemeDialogueManager.active_language)
	var next_lang: String = LANGUAGES[(idx + 1) % LANGUAGES.size()]
	MemeDialogueManager.set_language(next_lang)
	_refresh_labels()
	_on_test_roast()


func _on_test_roast() -> void:
	var result := MemeDialogueManager.get_contextual_line("any")
	roast_speaker_label.text = "%s  [%s]" % [
		str(result.get("speaker", "NPC")),
		HUMOR_LABELS[clampi(int(result.get("tier", 0)), 0, 2)]
	]
	roast_text_label.text = "\"%s\"" % str(result.get("text", ""))


func _refresh_labels() -> void:
	var cfg := GraphicsManager.get_active_config()
	graphics_btn.text = "GFX: " + str(cfg.get("name", "MEDIUM"))
	humor_btn.text = "HUMOR: " + HUMOR_LABELS[int(MemeDialogueManager.active_humor_tier)]
	lang_btn.text = "LANG: " + MemeDialogueManager.active_language.to_upper()
