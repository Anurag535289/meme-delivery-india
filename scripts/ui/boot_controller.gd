extends Control

@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel


func _ready() -> void:
	GameManager.set_state(GameManager.GameState.BOOT)
	status_label.text = "Initializing Meme Delivery India..."
	await get_tree().create_timer(0.35).timeout
	status_label.text = "Applying Android Graphics Preset..."
	await get_tree().create_timer(0.25).timeout
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
