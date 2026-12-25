extends Node

enum GameState {
	BOOT,
	MAIN_MENU,
	FREE_ROAM,
	MISSION_ACTIVE,
	MEME_ENCOUNTER,
	PAUSED,
	MISSION_RESULTS
}

signal state_changed(previous_state: GameState, new_state: GameState)

var current_state: GameState = GameState.BOOT
var _state_before_pause: GameState = GameState.FREE_ROAM


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.screen_set_keep_on(true)


func set_state(new_state: GameState) -> void:
	if current_state == new_state:
		return
	var previous := current_state
	current_state = new_state

	if new_state == GameState.PAUSED:
		_state_before_pause = previous
		get_tree().paused = true
	elif previous == GameState.PAUSED:
		get_tree().paused = false

	state_changed.emit(previous, new_state)


func toggle_pause() -> void:
	if current_state == GameState.PAUSED:
		set_state(_state_before_pause)
	elif current_state in [GameState.FREE_ROAM, GameState.MISSION_ACTIVE, GameState.MEME_ENCOUNTER]:
		set_state(GameState.PAUSED)
