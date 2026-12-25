extends Node

enum GraphicsTier {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2
}

signal tier_applied(tier: GraphicsTier, config: Dictionary)

const TIER_CONFIGS := {
	GraphicsTier.LOW: {
		"name": "LOW",
		"target_fps": 30,
		"render_scale": 0.70,
		"msaa": Viewport.MSAA_DISABLED,
		"shadow_size": 1024,
		"max_traffic": 10,
		"max_npcs": 12
	},
	GraphicsTier.MEDIUM: {
		"name": "MEDIUM",
		"target_fps": 60,
		"render_scale": 0.85,
		"msaa": Viewport.MSAA_2X,
		"shadow_size": 2048,
		"max_traffic": 18,
		"max_npcs": 24
	},
	GraphicsTier.HIGH: {
		"name": "HIGH",
		"target_fps": 60,
		"render_scale": 1.00,
		"msaa": Viewport.MSAA_4X,
		"shadow_size": 4096,
		"max_traffic": 28,
		"max_npcs": 40
	}
}

var current_tier: GraphicsTier = GraphicsTier.MEDIUM


func _ready() -> void:
	var saved_tier: int = int(SaveManager.get_setting("graphics_tier", -1))
	if saved_tier in [GraphicsTier.LOW, GraphicsTier.MEDIUM, GraphicsTier.HIGH]:
		apply_tier(saved_tier as GraphicsTier, false)
	else:
		apply_tier(detect_recommended_tier(), false)


func detect_recommended_tier() -> GraphicsTier:
	var cores := OS.get_processor_count()
	if cores <= 4:
		return GraphicsTier.LOW
	return GraphicsTier.MEDIUM


func apply_tier(tier: GraphicsTier, persist: bool = true) -> void:
	if not TIER_CONFIGS.has(tier):
		tier = GraphicsTier.MEDIUM
	current_tier = tier
	var cfg: Dictionary = TIER_CONFIGS[tier]

	Engine.max_fps = int(cfg["target_fps"])
	var viewport := get_viewport()
	if viewport != null:
		viewport.scaling_3d_scale = float(cfg["render_scale"])
		viewport.msaa_3d = cfg["msaa"]

	if persist:
		SaveManager.set_setting("graphics_tier", int(tier))

	tier_applied.emit(tier, cfg)


func get_active_config() -> Dictionary:
	return TIER_CONFIGS.get(current_tier, TIER_CONFIGS[GraphicsTier.MEDIUM])
