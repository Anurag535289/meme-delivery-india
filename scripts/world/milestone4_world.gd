extends Node3D

# Milestone 4: Dynamic Monsoon Weather + Wet Reflections, Procedural Audio Engine
# (Engine RPM, Indian Dual-Tone Horn, Drift Screech, Crash, Chime), Live Minimap Radar,
# Nitro Boost + Exhaust Flames, In-Game Garage & Unlockable Vehicles

const MAX_STEER := 0.48
const BASE_ENGINE_POWER := 1520.0
const REVERSE_POWER := 800.0
const BRAKE_FORCE := 48.0
const BASE_TOP_SPEED := 175.0

const TIME_MODES := ["SUNSET", "NIGHT", "DAY"]
const WEATHER_MODES := ["CLEAR", "RAIN", "MIST"]

const PAINT_PRESETS := [
	{"name": "BLACK", "color": Color(0.025, 0.025, 0.035), "metallic": 0.9, "roughness": 0.13, "clearcoat": 1.0, "iridescent": false},
	{"name": "MATTE", "color": Color(0.09, 0.1, 0.11), "metallic": 0.15, "roughness": 0.84, "clearcoat": 0.0, "iridescent": false},
	{"name": "IRID", "color": Color(0.04, 0.42, 0.52), "metallic": 0.96, "roughness": 0.12, "clearcoat": 1.0, "iridescent": true},
	{"name": "PATINA", "color": Color(0.36, 0.25, 0.16), "metallic": 0.72, "roughness": 0.48, "clearcoat": 0.2, "iridescent": false},
	{"name": "RED", "color": Color(0.72, 0.04, 0.05), "metallic": 0.86, "roughness": 0.15, "clearcoat": 1.0, "iridescent": false}
]

const CRASH_ROASTS := [
	"Auto Wala Chacha: Andha hai kya?! Paint kharab kar diya!",
	"Traffic Police: Seedha chala bhai, bumper tod diya tune!",
	"Biker Bro: Brake lagana bhool gaya kya hero?",
	"Local Uncle: Gaadi chalani aati nahi, GTA khel raha hai!"
]

const HORN_ROASTS := [
	"Pedestrian: Bhai horn se traffic udh thodi jayega!",
	"Auto Wala: Peep peep kam kar, sabko jaldi hai!",
	"Traffic Uncle: Horn baja ke rocket banega kya?"
]

const ORDERS := [
	{"food": "2x Hyderabadi Dum Biryani + Raita", "customer": "Sharma Ji", "line": "Bhai itna time laga diya? Biryani thandi ho gayi toh rating 1 star dunga!"},
	{"food": "4x Cutting Chai + Hot Samosa", "customer": "Bunty Gamer", "line": "Bro clutch match chal raha hai, jaldi packet de aur nikal!"},
	{"food": "1x Butter Chicken + Garlic Naan", "customer": "Riya (Hostel Gate)", "line": "OMG finally! Warden gate band karne wali thi, thanks yaar!"},
	{"food": "2x Tandoori Paneer Pizza", "customer": "Chachi Ji", "line": "Beta extra oregano laaye ho na? Warna paise kaat lungi!"}
]


class MinimapControl extends Control:
	var player_pos: Vector2 = Vector2.ZERO
	var player_yaw: float = 0.0
	var target_pos: Vector2 = Vector2.ZERO
	var target_color: Color = Color(1.0, 0.75, 0.1)
	var show_target: bool = true
	var traffic_pts: Array[Vector2] = []
	var rest_pts: Array[Vector2] = []
	var map_extent: float = 265.0

	func _to_map(world_xz: Vector2) -> Vector2:
		var half: Vector2 = size * 0.5
		var norm: Vector2 = world_xz / map_extent
		return Vector2(half.x - norm.x * (half.x - 8.0), half.y - norm.y * (half.y - 8.0))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.1, 0.82), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.72, 0.25, 0.8), false, 2.0)

		var road_col := Color(0.32, 0.35, 0.42, 0.9)
		for rc in [-180.0, 0.0, 180.0]:
			var r: float = float(rc)
			draw_line(_to_map(Vector2(r, -250.0)), _to_map(Vector2(r, 250.0)), road_col, 3.0)
			draw_line(_to_map(Vector2(-250.0, r)), _to_map(Vector2(250.0, r)), road_col, 3.0)

		for rp in rest_pts:
			var mp: Vector2 = _to_map(rp)
			draw_rect(Rect2(mp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(1.0, 0.62, 0.12), true)

		for tp in traffic_pts:
			draw_circle(_to_map(tp), 2.2, Color(0.85, 0.88, 0.95, 0.85))

		if show_target:
			var tpos: Vector2 = _to_map(target_pos)
			draw_circle(tpos, 6.0, Color(target_color.r, target_color.g, target_color.b, 0.35))
			draw_circle(tpos, 3.5, target_color)

		var p: Vector2 = _to_map(player_pos)
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var right := Vector2(-fwd.y, fwd.x)
		var tri := PackedVector2Array([
			p + fwd * 7.5,
			p - fwd * 5.0 + right * 4.5,
			p - fwd * 5.0 - right * 4.5
		])
		draw_colored_polygon(tri, Color(0.18, 0.98, 0.58))


var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: PhysicalSkyMaterial
var _sun: DirectionalLight3D
var _ground_body: StaticBody3D
var _asphalt_mat: StandardMaterial3D

var _car: VehicleBody3D
var _chassis_holder: Node3D
var _rear_wheels: Array[VehicleWheel3D] = []
var _all_wheels: Array[VehicleWheel3D] = []
var _body_mat: StandardMaterial3D
var _brake_mat: StandardMaterial3D
var _headlights: Array[SpotLight3D] = []
var _underglow_light: OmniLight3D
var _underglow_mesh: MeshInstance3D
var _cam: Camera3D
var _gps_arrow: Node3D
var _gps_mat: StandardMaterial3D

var _smoke_particles: CPUParticles3D
var _spark_particles: CPUParticles3D
var _dust_particles: CPUParticles3D
var _nitro_particles: CPUParticles3D
var _rain_particles: CPUParticles3D

var _street_cones: Array[MeshInstance3D] = []
var _lamp_mats: Array[StandardMaterial3D] = []
var _traffic: Array[Dictionary] = []
var _pedestrians: Array[Dictionary] = []
var _restaurants: Array[Dictionary] = []
var _customer_spots: Array[Dictionary] = []
var _active_customer_npc: Node3D
var _beacon_node: Node3D
var _beacon_mat: StandardMaterial3D

# Audio Synthesis State
var _audio_player: AudioStreamPlayer
var _audio_playback: AudioStreamGeneratorPlayback
var _audio_mix_rate := 22050.0
var _sfx_enabled := true
var _eng_phase := 0.0
var _sub_phase := 0.0
var _horn_phase_a := 0.0
var _horn_phase_b := 0.0
var _screech_phase := 0.0
var _crash_sfx_env := 0.0
var _chime_sfx_env := 0.0
var _chime_phase := 0.0
var _cur_rpm_hz := 44.0
var _cur_throttle := 0.0
var _cur_drifting := false
var _cur_honking := false
var _cur_nitro := false

# World & Gameplay State
var _time_idx := 0 # SUNSET
var _weather_idx := 0 # CLEAR
var _paint_idx := 0
var _cam_mode := 0 # 0=Chase, 1=Hood, 2=Hero, 3=Far
var _delivery_mode := true
var _fx_enabled := true
var _mission_stage := 0
var _current_restaurant_idx := 0
var _current_customer_idx := 0
var _current_order: Dictionary = {}
var _dialogue_open := false
var _garage_open := false
var _cash := 650
var _deliveries := 0
var _nitro_fuel := 100.0
var _roast_timer := 0.0
var _crash_cooldown := 0.0
var _horn_cooldown := 0.0
var _lightning_timer := 5.0
var _lightning_flash := 0.0
var _spawn_pos := Vector3(0.0, 1.15, -15.0)

# Garage Upgrades & Vehicles
var _has_turbo := false
var _has_grip := false
var _has_underglow := false
var _unlocked_gt := false
var _unlocked_truck := false
var _vehicle_class := 0 # 0=SUV, 1=GT Coupe, 2=Heavy Truck

# HUD & Touch
var _touch_controls: Dictionary = {}
var _active_touches: Dictionary = {}
var _fx_rect: ColorRect
var _minimap: MinimapControl
var _speed_label: Label
var _nitro_bar: ProgressBar
var _stats_label: Label
var _objective_label: Label
var _roast_panel: PanelContainer
var _roast_label: Label
var _dialogue_panel: PanelContainer
var _dlg_title: Label
var _dlg_body: Label
var _garage_panel: PanelContainer
var _garage_cash_lbl: Label
var _btn_turbo: Button
var _btn_grip: Button
var _btn_glow: Button
var _btn_suv: Button
var _btn_gt: Button
var _btn_truck: Button
var _time_btn: Button
var _weather_btn: Button
var _mode_btn: Button
var _cam_btn: Button
var _paint_btn: Button
var _sfx_btn: Button
var _fx_btn: Button


func _ready() -> void:
	_setup_lighting_and_sky()
	_build_open_world_city()
	_build_restaurants_and_customers()
	_build_ai_traffic()
	_build_pedestrians()
	_build_vehicle()
	_setup_particles()
	_setup_gps_and_beacon()
	_setup_camera()
	_setup_audio_engine()
	_build_post_fx_and_hud()
	_apply_atmosphere()
	_start_new_delivery_job()


func _setup_lighting_and_sky() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	_sky_mat = PhysicalSkyMaterial.new()
	_sky_mat.rayleigh_coefficient = 2.2
	_sky_mat.mie_coefficient = 0.008
	_sky_mat.turbidity = 9.0
	_sky_mat.sun_disk_scale = 1.6
	sky.sky_material = _sky_mat
	_env.sky = sky

	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.08
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.6

	_env.fog_enabled = true
	_env.fog_density = 0.0022
	_env.fog_aerial_perspective = 0.85
	_env.fog_sky_affect = 0.15

	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_bloom = 0.2
	_env.glow_strength = 0.9

	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.14
	_env.adjustment_saturation = 1.18
	_env.adjustment_brightness = 1.02

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 135.0
	_sun.shadow_bias = 0.05
	add_child(_sun)


func _apply_atmosphere() -> void:
	var t_mode: String = TIME_MODES[_time_idx]
	var w_mode: String = WEATHER_MODES[_weather_idx]
	var lights_on := false

	match t_mode:
		"DAY":
			_sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
			_sun.light_color = Color(1.0, 0.97, 0.91)
			_sun.light_energy = 2.4
			_sky_mat.energy_multiplier = 1.35
			_sky_mat.turbidity = 6.0
			_env.fog_light_color = Color(0.72, 0.8, 0.9)
			_env.fog_density = 0.0014
			_env.ambient_light_energy = 0.95
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 1.14
			_env.glow_bloom = 0.12
			lights_on = false
		"SUNSET":
			_sun.rotation_degrees = Vector3(-11.0, -58.0, 0.0)
			_sun.light_color = Color(1.0, 0.62, 0.34)
			_sun.light_energy = 2.1
			_sky_mat.energy_multiplier = 1.1
			_sky_mat.turbidity = 14.0
			_env.fog_light_color = Color(0.95, 0.56, 0.34)
			_env.fog_density = 0.0026
			_env.ambient_light_energy = 0.72
			_env.adjustment_contrast = 1.18
			_env.adjustment_saturation = 1.24
			_env.glow_bloom = 0.24
			lights_on = true
		"NIGHT":
			_sun.rotation_degrees = Vector3(-55.0, 140.0, 0.0)
			_sun.light_color = Color(0.26, 0.38, 0.68)
			_sun.light_energy = 0.42
			_sky_mat.energy_multiplier = 0.08
			_sky_mat.turbidity = 4.0
			_env.fog_light_color = Color(0.05, 0.07, 0.13)
			_env.fog_density = 0.0034
			_env.ambient_light_energy = 0.28
			_env.adjustment_contrast = 1.24
			_env.adjustment_saturation = 1.22
			_env.glow_bloom = 0.34
			lights_on = true

	# Weather overrides: Monsoon Rain creates wet reflective roads & storm mood
	if w_mode == "RAIN":
		_sun.light_energy *= 0.55
		_sky_mat.energy_multiplier *= 0.45
		_env.fog_density = 0.0055
		_env.fog_light_color = _env.fog_light_color.lerp(Color(0.18, 0.24, 0.32), 0.65)
		_env.glow_bloom = maxf(_env.glow_bloom, 0.3)
		lights_on = true
		if _asphalt_mat:
			_asphalt_mat.albedo_color = Color(0.055, 0.06, 0.07)
			_asphalt_mat.roughness = 0.14
			_asphalt_mat.metallic = 0.48
			_asphalt_mat.clearcoat_enabled = true
			_asphalt_mat.clearcoat = 0.92
			_asphalt_mat.clearcoat_roughness = 0.08
	elif w_mode == "MIST":
		_env.fog_density = 0.0085
		_env.fog_light_color = _env.fog_light_color.lerp(Color(0.75, 0.8, 0.85), 0.55)
		if _asphalt_mat:
			_asphalt_mat.albedo_color = Color(0.09, 0.095, 0.105)
			_asphalt_mat.roughness = 0.45
			_asphalt_mat.metallic = 0.18
			_asphalt_mat.clearcoat_enabled = false
	else:
		if _asphalt_mat:
			_asphalt_mat.albedo_color = Color(0.11, 0.115, 0.125)
			_asphalt_mat.roughness = 0.72
			_asphalt_mat.metallic = 0.08
			_asphalt_mat.clearcoat_enabled = false

	if _rain_particles:
		_rain_particles.emitting = (w_mode == "RAIN")
	if _dust_particles:
		_dust_particles.emitting = _fx_enabled and (w_mode != "RAIN")

	for cone in _street_cones:
		cone.visible = lights_on
	for lm in _lamp_mats:
		lm.emission_energy_multiplier = 4.4 if lights_on else 0.4
	for hl in _headlights:
		hl.visible = lights_on
	if _time_btn:
		_time_btn.text = t_mode
	if _weather_btn:
		_weather_btn.text = w_mode


func _make_noise_normal(freq: float, strength: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = freq
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = strength
	tex.noise = noise
	return tex


func _build_open_world_city() -> void:
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.2, 0.28, 0.14)
	ground_mat.roughness = 0.94
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = _make_noise_normal(0.07, 3.2)
	ground_mat.normal_scale = 0.45
	ground_mat.uv1_triplanar = true
	ground_mat.uv1_scale = Vector3(0.15, 0.15, 0.15)

	_ground_body = StaticBody3D.new()
	_ground_body.name = "Ground"
	_ground_body.position = Vector3(0.0, -1.0, 0.0)
	var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(840.0, 2.0, 840.0)
	gcol.shape = gshape
	_ground_body.add_child(gcol)

	var gmesh := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(840.0, 2.0, 840.0)
	gmesh.mesh = gbox
	gmesh.material_override = ground_mat
	_ground_body.add_child(gmesh)
	add_child(_ground_body)

	_asphalt_mat = StandardMaterial3D.new()
	_asphalt_mat.albedo_color = Color(0.11, 0.115, 0.125)
	_asphalt_mat.roughness = 0.72
	_asphalt_mat.metallic = 0.08
	_asphalt_mat.normal_enabled = true
	_asphalt_mat.normal_texture = _make_noise_normal(0.22, 5.0)
	_asphalt_mat.normal_scale = 0.55
	_asphalt_mat.uv1_triplanar = true
	_asphalt_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)

	var yellow_line := StandardMaterial3D.new()
	yellow_line.albedo_color = Color(0.96, 0.72, 0.06)
	yellow_line.roughness = 0.5

	var white_line := StandardMaterial3D.new()
	white_line.albedo_color = Color(0.92, 0.92, 0.92)
	white_line.roughness = 0.55

	var sidewalk_mat := StandardMaterial3D.new()
	sidewalk_mat.albedo_color = Color(0.54, 0.53, 0.5)
	sidewalk_mat.roughness = 0.88
	sidewalk_mat.normal_enabled = true
	sidewalk_mat.normal_texture = _make_noise_normal(0.15, 2.5)
	sidewalk_mat.uv1_triplanar = true

	for rc in [-180.0, 0.0, 180.0]:
		var rpos: float = float(rc)
		_add_visual_box(Vector3(rpos, 0.015, 0.0), Vector3(18.0, 0.03, 520.0), _asphalt_mat)
		_add_visual_box(Vector3(0.0, 0.016, rpos), Vector3(520.0, 0.03, 18.0), _asphalt_mat)

		for step in range(-240, 241, 16):
			var sp: float = float(step)
			if absf(sp) > 12.0 and absf(sp - 180.0) > 12.0 and absf(sp + 180.0) > 12.0:
				_add_visual_box(Vector3(rpos, 0.036, sp), Vector3(0.24, 0.02, 6.0), yellow_line)
				_add_visual_box(Vector3(sp, 0.037, rpos), Vector3(6.0, 0.02, 0.24), yellow_line)

		_add_visual_box(Vector3(rpos + 8.4, 0.035, 0.0), Vector3(0.2, 0.02, 518.0), white_line)
		_add_visual_box(Vector3(rpos - 8.4, 0.035, 0.0), Vector3(0.2, 0.02, 518.0), white_line)
		_add_visual_box(Vector3(0.0, 0.036, rpos + 8.4), Vector3(518.0, 0.02, 0.2), white_line)
		_add_visual_box(Vector3(0.0, 0.036, rpos - 8.4), Vector3(518.0, 0.02, 0.2), white_line)

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.76, 0.78, 0.8)
	rail_mat.metallic = 0.75
	rail_mat.roughness = 0.35
	_add_solid_box(Vector3(0.0, 0.75, 265.0), Vector3(535.0, 1.5, 1.5), rail_mat)
	_add_solid_box(Vector3(0.0, 0.75, -265.0), Vector3(535.0, 1.5, 1.5), rail_mat)
	_add_solid_box(Vector3(265.0, 0.75, 0.0), Vector3(1.5, 1.5, 535.0), rail_mat)
	_add_solid_box(Vector3(-265.0, 0.75, 0.0), Vector3(1.5, 1.5, 535.0), rail_mat)

	_populate_city_blocks(sidewalk_mat)


func _populate_city_blocks(sidewalk_mat: Material) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.26, 0.17, 0.1)
	trunk_mat.roughness = 0.94

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.13, 0.33, 0.11)
	leaf_mat.roughness = 0.85

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.28, 0.3, 0.34)
	pole_mat.metallic = 0.8
	pole_mat.roughness = 0.3

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.94, 0.8)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.86, 0.58)
	lamp_mat.emission_energy_multiplier = 4.0
	_lamp_mats.append(lamp_mat)

	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.82, 0.45, 0.11)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.06, 0.14, 0.22)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.1
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.95, 0.78, 0.46)
	glass_mat.emission_energy_multiplier = 0.35

	var b_colors := [
		Color(0.82, 0.75, 0.66),
		Color(0.74, 0.6, 0.5),
		Color(0.64, 0.68, 0.72),
		Color(0.84, 0.68, 0.52),
		Color(0.58, 0.62, 0.64)
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 202604

	for z_i in range(-7, 8):
		var z: float = float(z_i) * 32.0
		if absf(z) < 16.0 or absf(z - 180.0) < 22.0 or absf(z + 180.0) < 22.0:
			continue
		for side in [-1.0, 1.0]:
			var s: float = float(side)
			_spawn_streetlight(Vector3(s * 10.6, 0.0, z), -s, pole_mat, lamp_mat, cone_mat)
			_spawn_solid_tree(Vector3(s * 15.2, 0.0, z + 11.0), trunk_mat, leaf_mat)

	for x_i in range(-7, 8):
		var x: float = float(x_i) * 32.0
		if absf(x) < 16.0 or absf(x - 180.0) < 22.0 or absf(x + 180.0) < 22.0:
			continue
		for side in [-1.0, 1.0]:
			var s: float = float(side)
			_spawn_streetlight(Vector3(x, 0.0, s * 10.6), 0.0, pole_mat, lamp_mat, cone_mat)
			_spawn_solid_tree(Vector3(x + 11.0, 0.0, s * 15.2), trunk_mat, leaf_mat)

	var quadrants := [
		Vector2(90.0, 90.0),
		Vector2(-90.0, 90.0),
		Vector2(90.0, -90.0),
		Vector2(-90.0, -90.0)
	]
	for qv in quadrants:
		var q: Vector2 = qv
		_add_visual_box(Vector3(q.x, 0.08, q.y), Vector3(152.0, 0.16, 152.0), sidewalk_mat)

		for bx_i in [-44.0, 0.0, 44.0]:
			for bz_i in [-44.0, 0.0, 44.0]:
				var wx: float = q.x + float(bx_i)
				var wz: float = q.y + float(bz_i)
				if absf(wx) < 55.0 and absf(wz) < 55.0:
					continue
				var bw: float = rng.randf_range(18.0, 26.0)
				var bd: float = rng.randf_range(18.0, 26.0)
				var bh: float = rng.randf_range(10.0, 34.0)
				var bmat := StandardMaterial3D.new()
				bmat.albedo_color = b_colors[rng.randi() % b_colors.size()]
				bmat.roughness = 0.84
				_add_solid_box(Vector3(wx, bh * 0.5, wz), Vector3(bw, bh, bd), bmat)
				_add_visual_box(Vector3(wx, bh * 0.55, wz), Vector3(bw + 0.16, bh * 0.52, bd * 0.72), glass_mat)
				_add_visual_box(Vector3(wx, bh * 0.55, wz), Vector3(bw * 0.72, bh * 0.52, bd + 0.16), glass_mat)

	var hill_mat := StandardMaterial3D.new()
	hill_mat.albedo_color = Color(0.14, 0.21, 0.14)
	hill_mat.roughness = 0.96
	for a_i in range(20):
		var a: float = float(a_i) * (TAU / 20.0)
		var hm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(50.0, 82.0)
		sm.height = rng.randf_range(44.0, 75.0)
		hm.mesh = sm
		hm.material_override = hill_mat
		hm.position = Vector3(cos(a) * 345.0, -12.0, sin(a) * 345.0)
		add_child(hm)


func _spawn_streetlight(pos: Vector3, arm_dir_x: float, pole_mat: Material, lamp_mat: Material, cone_mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.22
	cs.height = 6.8
	col.shape = cs
	col.position = Vector3(0.0, 3.4, 0.0)
	sb.add_child(col)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.16
	pm.height = 6.8
	pole.mesh = pm
	pole.material_override = pole_mat
	pole.position = Vector3(0.0, 3.4, 0.0)
	sb.add_child(pole)

	var offset_x: float = arm_dir_x * 1.35 if arm_dir_x != 0.0 else 0.0
	var offset_z: float = (-1.35 if pos.z > 0.0 else 1.35) if arm_dir_x == 0.0 else 0.0

	var arm := MeshInstance3D.new()
	var ab := BoxMesh.new()
	ab.size = Vector3(absf(offset_x) + 0.35, 0.14, absf(offset_z) + 0.35)
	arm.mesh = ab
	arm.material_override = pole_mat
	arm.position = Vector3(offset_x * 0.5, 6.7, offset_z * 0.5)
	sb.add_child(arm)

	var lamp := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.65, 0.16, 0.38)
	lamp.mesh = lb
	lamp.material_override = lamp_mat
	lamp.position = Vector3(offset_x, 6.58, offset_z)
	sb.add_child(lamp)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 3.2
	cm.height = 6.5
	cm.radial_segments = 14
	cone.mesh = cm
	cone.material_override = cone_mat
	cone.position = Vector3(offset_x, 3.3, offset_z)
	sb.add_child(cone)
	_street_cones.append(cone)

	add_child(sb)


func _spawn_solid_tree(pos: Vector3, trunk_mat: Material, leaf_mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.42
	cs.height = 3.8
	col.shape = cs
	col.position = Vector3(0.0, 1.9, 0.0)
	sb.add_child(col)

	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.22
	tm.bottom_radius = 0.36
	tm.height = 3.6
	trunk.mesh = tm
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0.0, 1.8, 0.0)
	sb.add_child(trunk)

	for offset in [Vector3(0.0, 4.1, 0.0), Vector3(0.85, 4.7, 0.45), Vector3(-0.75, 4.9, -0.5)]:
		var crown := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 1.9
		cm.height = 2.9
		cm.radial_segments = 10
		cm.rings = 7
		crown.mesh = cm
		crown.material_override = leaf_mat
		crown.position = offset
		sb.add_child(crown)

	add_child(sb)


func _build_restaurants_and_customers() -> void:
	var rest_defs := [
		{"name": "CHACHA BIRYANI HUB", "pos": Vector3(32.0, 0.0, 32.0), "pickup": Vector3(16.0, 0.0, 32.0), "neon": Color(1.0, 0.58, 0.08)},
		{"name": "GWALIOR CHAI POINT", "pos": Vector3(-32.0, 0.0, 32.0), "pickup": Vector3(-16.0, 0.0, 32.0), "neon": Color(0.08, 0.92, 0.72)},
		{"name": "ROYAL TANDOOR", "pos": Vector3(32.0, 0.0, -32.0), "pickup": Vector3(16.0, 0.0, -32.0), "neon": Color(1.0, 0.2, 0.28)},
		{"name": "DESI PIZZA DHABA", "pos": Vector3(-32.0, 0.0, -32.0), "pickup": Vector3(-16.0, 0.0, -32.0), "neon": Color(0.98, 0.82, 0.14)}
	]

	for rd in rest_defs:
		var d: Dictionary = rd
		var rpos: Vector3 = d["pos"]
		var neon_col: Color = d["neon"]
		var rname: String = d["name"]

		var wall_mat := StandardMaterial3D.new()
		wall_mat.albedo_color = Color(0.16, 0.15, 0.18)
		wall_mat.roughness = 0.7
		_add_solid_box(rpos + Vector3(0.0, 4.0, 0.0), Vector3(18.0, 8.0, 18.0), wall_mat)

		var neon_mat := StandardMaterial3D.new()
		neon_mat.albedo_color = neon_col
		neon_mat.emission_enabled = true
		neon_mat.emission = neon_col
		neon_mat.emission_energy_multiplier = 3.2
		_add_visual_box(rpos + Vector3(0.0, 5.6, 0.0), Vector3(19.0, 0.55, 19.0), neon_mat)

		var lbl := Label3D.new()
		lbl.text = rname
		lbl.font_size = 64
		lbl.outline_size = 14
		lbl.modulate = neon_col
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = rpos + Vector3(0.0, 9.6, 0.0)
		add_child(lbl)

		_restaurants.append(d)

	_customer_spots = [
		{"area": "MG Road Plaza", "pos": Vector3(166.0, 0.0, 75.0)},
		{"area": "Lashkar Apartments", "pos": Vector3(-166.0, 0.0, 95.0)},
		{"area": "City Center Mall", "pos": Vector3(120.0, 0.0, -166.0)},
		{"area": "Tech Park Gate", "pos": Vector3(-125.0, 0.0, -166.0)},
		{"area": "Station Boulevard", "pos": Vector3(166.0, 0.0, -70.0)}
	]

	_active_customer_npc = _create_human_npc(Color(0.95, 0.55, 0.12), Color(0.15, 0.25, 0.65))
	var clbl := Label3D.new()
	clbl.text = "CUSTOMER"
	clbl.font_size = 42
	clbl.outline_size = 10
	clbl.modulate = Color(0.25, 1.0, 0.45)
	clbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	clbl.position = Vector3(0.0, 2.4, 0.0)
	_active_customer_npc.add_child(clbl)
	add_child(_active_customer_npc)


func _create_human_npc(shirt_col: Color, pants_col: Color) -> Node3D:
	var npc := Node3D.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.76, 0.56, 0.42)
	skin.roughness = 0.75

	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = shirt_col
	shirt.roughness = 0.82

	var pants := StandardMaterial3D.new()
	pants.albedo_color = pants_col
	pants.roughness = 0.88

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.2
	hm.height = 0.4
	head.mesh = hm
	head.material_override = skin
	head.position = Vector3(0.0, 1.62, 0.0)
	npc.add_child(head)

	var torso := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.48, 0.62, 0.26)
	torso.mesh = tm
	torso.material_override = shirt
	torso.position = Vector3(0.0, 1.12, 0.0)
	npc.add_child(torso)

	for lx in [-0.12, 0.12]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.18, 0.78, 0.2)
		leg.mesh = lm
		leg.material_override = pants
		leg.position = Vector3(float(lx), 0.4, 0.0)
		npc.add_child(leg)

	return npc


func _build_ai_traffic() -> void:
	var car_colors := [
		Color(0.85, 0.86, 0.9),
		Color(0.12, 0.32, 0.68),
		Color(0.95, 0.74, 0.05),
		Color(0.68, 0.14, 0.14),
		Color(0.16, 0.48, 0.34)
	]
	var configs := [
		{"axis": "z", "lane": 4.2, "pos": 70.0, "dir": 1.0, "speed": 14.0},
		{"axis": "z", "lane": -4.2, "pos": 150.0, "dir": -1.0, "speed": 15.5},
		{"axis": "z", "lane": 184.2, "pos": -80.0, "dir": 1.0, "speed": 16.0},
		{"axis": "z", "lane": -175.8, "pos": 60.0, "dir": -1.0, "speed": 13.5},
		{"axis": "x", "lane": 4.2, "pos": -90.0, "dir": 1.0, "speed": 14.5},
		{"axis": "x", "lane": -4.2, "pos": 110.0, "dir": -1.0, "speed": 15.0},
		{"axis": "x", "lane": 184.2, "pos": 40.0, "dir": 1.0, "speed": 16.5},
		{"axis": "x", "lane": -175.8, "pos": -120.0, "dir": -1.0, "speed": 14.0}
	]

	var head_m := StandardMaterial3D.new()
	head_m.albedo_color = Color(1.0, 0.96, 0.84)
	head_m.emission_enabled = true
	head_m.emission = Color(1.0, 0.94, 0.8)
	head_m.emission_energy_multiplier = 2.6

	var tail_m := StandardMaterial3D.new()
	tail_m.albedo_color = Color(0.9, 0.05, 0.05)
	tail_m.emission_enabled = true
	tail_m.emission = Color(1.0, 0.08, 0.05)
	tail_m.emission_energy_multiplier = 2.2

	var idx := 0
	for cfg_raw in configs:
		var cfg: Dictionary = cfg_raw
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.85, 1.35, 4.1)
		col.shape = sh
		col.position = Vector3(0.0, 0.72, 0.0)
		body.add_child(col)

		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = car_colors[idx % car_colors.size()]
		cmat.metallic = 0.72
		cmat.roughness = 0.24
		cmat.clearcoat_enabled = true
		cmat.clearcoat = 0.8

		_add_child_box(body, Vector3(0.0, 0.62, 0.0), Vector3(1.85, 0.68, 4.1), cmat)
		_add_child_box(body, Vector3(0.0, 1.22, -0.2), Vector3(1.62, 0.56, 2.2), cmat)
		_add_child_box(body, Vector3(0.62, 0.7, 2.06), Vector3(0.32, 0.18, 0.06), head_m)
		_add_child_box(body, Vector3(-0.62, 0.7, 2.06), Vector3(0.32, 0.18, 0.06), head_m)
		_add_child_box(body, Vector3(0.62, 0.7, -2.06), Vector3(0.36, 0.18, 0.06), tail_m)
		_add_child_box(body, Vector3(-0.62, 0.7, -2.06), Vector3(0.36, 0.18, 0.06), tail_m)

		add_child(body)
		cfg["body"] = body
		_traffic.append(cfg)
		idx += 1


func _build_pedestrians() -> void:
	var shirt_cols := [Color(0.9, 0.22, 0.25), Color(0.18, 0.68, 0.85), Color(0.95, 0.75, 0.12), Color(0.65, 0.25, 0.82)]
	for i in range(12):
		var side: float = 1.0 if (i % 2 == 0) else -1.0
		var npc := _create_human_npc(shirt_cols[i % shirt_cols.size()], Color(0.14, 0.16, 0.22))
		var start_z: float = -150.0 + float(i) * 26.0
		npc.position = Vector3(side * 12.6, 0.08, start_z)
		add_child(npc)
		_pedestrians.append({
			"node": npc,
			"x": side * 12.6,
			"z": start_z,
			"dir": 1.0 if (i % 3 == 0) else -1.0,
			"speed": 1.8 + float(i % 3) * 0.4,
			"phase": float(i) * 1.1
		})


func _build_vehicle() -> void:
	_car = VehicleBody3D.new()
	_car.name = "PlayerCar"
	_car.position = _spawn_pos
	_car.mass = 1380.0
	_car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	_car.center_of_mass = Vector3(0.0, -0.36, 0.05)
	_car.linear_damp = 0.07
	_car.angular_damp = 0.28
	_car.contact_monitor = true
	_car.max_contacts_reported = 4
	_car.body_entered.connect(_on_car_collision)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.94, 1.18, 4.48)
	col.shape = sh
	col.position = Vector3(0.0, 0.84, 0.0)
	_car.add_child(col)

	var probe := ReflectionProbe.new()
	probe.size = Vector3(26.0, 14.0, 26.0)
	probe.position = Vector3(0.0, 1.6, 0.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_car.add_child(probe)

	_body_mat = StandardMaterial3D.new()
	_body_mat.clearcoat_enabled = true
	_body_mat.rim_enabled = true
	_body_mat.rim = 0.45
	_body_mat.rim_tint = 0.35

	_brake_mat = StandardMaterial3D.new()
	_brake_mat.albedo_color = Color(0.7, 0.02, 0.02)
	_brake_mat.emission_enabled = true
	_brake_mat.emission = Color(1.0, 0.05, 0.05)
	_brake_mat.emission_energy_multiplier = 1.0

	_chassis_holder = Node3D.new()
	_car.add_child(_chassis_holder)
	_rebuild_vehicle_body()
	_apply_paint_preset(0)

	# Neon Underglow (unlocked in Garage)
	_underglow_light = OmniLight3D.new()
	_underglow_light.position = Vector3(0.0, 0.22, 0.0)
	_underglow_light.light_color = Color(0.08, 0.92, 1.0)
	_underglow_light.light_energy = 3.8
	_underglow_light.omni_range = 6.5
	_underglow_light.visible = false
	_car.add_child(_underglow_light)

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.08, 0.92, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.08, 0.92, 1.0)
	glow_mat.emission_energy_multiplier = 4.0
	_underglow_mesh = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.65, 0.06, 3.6)
	_underglow_mesh.mesh = gm
	_underglow_mesh.material_override = glow_mat
	_underglow_mesh.position = Vector3(0.0, 0.3, 0.0)
	_underglow_mesh.visible = false
	_car.add_child(_underglow_mesh)

	# Dual working SpotLight3D Headlights
	for hx in [-0.68, 0.68]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(float(hx), 0.9, 2.32)
		spot.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
		spot.light_color = Color(1.0, 0.96, 0.86)
		spot.light_energy = 8.0
		spot.spot_range = 52.0
		spot.spot_angle = 40.0
		spot.spot_attenuation = 1.4
		_car.add_child(spot)
		_headlights.append(spot)

	var wheel_cfgs := [
		{"pos": Vector3(0.96, 0.42, 1.44), "steer": true},
		{"pos": Vector3(-0.96, 0.42, 1.44), "steer": true},
		{"pos": Vector3(0.96, 0.42, -1.38), "steer": false},
		{"pos": Vector3(-0.96, 0.42, -1.38), "steer": false}
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.05, 0.05, 0.055)
	tire_mat.roughness = 0.88

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.84, 0.86, 0.9)
	rim_mat.metallic = 0.95
	rim_mat.roughness = 0.14

	for wc_raw in wheel_cfgs:
		var wc: Dictionary = wc_raw
		var w := VehicleWheel3D.new()
		w.position = wc["pos"]
		w.use_as_steering = wc["steer"]
		w.use_as_traction = true
		w.wheel_radius = 0.42
		w.wheel_rest_length = 0.22
		w.wheel_friction_slip = 3.3
		w.suspension_travel = 0.28
		w.suspension_stiffness = 50.0
		w.suspension_max_force = 9800.0
		w.damping_compression = 0.45
		w.damping_relaxation = 0.65
		w.wheel_roll_influence = 0.14

		var tire := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.42
		tm.bottom_radius = 0.42
		tm.height = 0.28
		tm.radial_segments = 24
		tire.mesh = tm
		tire.material_override = tire_mat
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		w.add_child(tire)

		var rim := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.27
		rm.bottom_radius = 0.27
		rm.height = 0.30
		rm.radial_segments = 16
		rim.mesh = rm
		rim.material_override = rim_mat
		rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		w.add_child(rim)

		_car.add_child(w)
		_all_wheels.append(w)
		if not wc["steer"]:
			_rear_wheels.append(w)

	add_child(_car)


func _rebuild_vehicle_body() -> void:
	for child in _chassis_holder.get_children():
		child.queue_free()

	# Auto-loads your custom .glb 3D model if uploaded to assets/models/player_vehicle.glb
	var glb_path := "res://assets/models/player_vehicle.glb"
	if _vehicle_class == 0 and ResourceLoader.exists(glb_path):
		var packed: PackedScene = load(glb_path)
		if packed:
			_chassis_holder.add_child(packed.instantiate())
			return

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.06, 0.06, 0.07)
	trim_mat.roughness = 0.72

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.9, 0.92, 0.95)
	chrome_mat.metallic = 0.98
	chrome_mat.roughness = 0.08

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.03, 0.06, 0.09)
	glass_mat.metallic = 0.75
	glass_mat.roughness = 0.06

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.9)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.82)
	head_mat.emission_energy_multiplier = 3.2

	if _vehicle_class == 0:
		# Classic 4x4 SUV
		_add_child_box(_chassis_holder, Vector3(0.0, 0.74, 0.0), Vector3(1.94, 0.68, 4.46), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.38, -0.42), Vector3(1.78, 0.66, 2.56), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.09, 1.32), Vector3(1.82, 0.14, 1.35), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 0.44, 2.25), Vector3(1.98, 0.34, 0.24), trim_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 0.44, -2.25), Vector3(1.98, 0.34, 0.24), trim_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.36, 0.88), Vector3(1.64, 0.54, 0.12), glass_mat, Vector3(-22.0, 0.0, 0.0))
		_add_child_box(_chassis_holder, Vector3(0.0, 1.38, -1.7), Vector3(1.62, 0.52, 0.1), glass_mat, Vector3(8.0, 0.0, 0.0))
		_add_child_box(_chassis_holder, Vector3(0.9, 1.38, -0.42), Vector3(0.04, 0.48, 2.2), glass_mat)
		_add_child_box(_chassis_holder, Vector3(-0.9, 1.38, -0.42), Vector3(0.04, 0.48, 2.2), glass_mat)
		for gx in [-0.42, -0.25, -0.08, 0.08, 0.25, 0.42]:
			_add_child_box(_chassis_holder, Vector3(float(gx), 0.84, 2.25), Vector3(0.06, 0.36, 0.06), chrome_mat)
		_add_child_box(_chassis_holder, Vector3(0.7, 0.86, 2.25), Vector3(0.38, 0.2, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(-0.7, 0.86, 2.25), Vector3(0.38, 0.2, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(0.8, 1.08, -2.25), Vector3(0.18, 0.64, 0.06), _brake_mat)
		_add_child_box(_chassis_holder, Vector3(-0.8, 1.08, -2.25), Vector3(0.18, 0.64, 0.06), _brake_mat)
		_add_child_box(_chassis_holder, Vector3(0.76, 1.76, -0.45), Vector3(0.08, 0.08, 2.2), chrome_mat)
		_add_child_box(_chassis_holder, Vector3(-0.76, 1.76, -0.45), Vector3(0.08, 0.08, 2.2), chrome_mat)
	elif _vehicle_class == 1:
		# GT Sports Coupe (low, wide, rear carbon wing)
		_add_child_box(_chassis_holder, Vector3(0.0, 0.58, 0.0), Vector3(2.04, 0.48, 4.55), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.02, -0.35), Vector3(1.66, 0.44, 1.95), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 0.82, 1.35), Vector3(1.9, 0.14, 1.45), _body_mat, Vector3(5.0, 0.0, 0.0))
		_add_child_box(_chassis_holder, Vector3(0.0, 1.0, 0.68), Vector3(1.56, 0.42, 0.1), glass_mat, Vector3(-38.0, 0.0, 0.0))
		_add_child_box(_chassis_holder, Vector3(0.0, 1.0, -1.35), Vector3(1.54, 0.4, 0.1), glass_mat, Vector3(32.0, 0.0, 0.0))
		# Rear Wing Spoiler
		_add_child_box(_chassis_holder, Vector3(0.0, 1.18, -2.1), Vector3(1.98, 0.07, 0.34), trim_mat)
		_add_child_box(_chassis_holder, Vector3(0.62, 0.98, -2.06), Vector3(0.08, 0.36, 0.18), trim_mat)
		_add_child_box(_chassis_holder, Vector3(-0.62, 0.98, -2.06), Vector3(0.08, 0.36, 0.18), trim_mat)
		# Sleek LED strip lights
		_add_child_box(_chassis_holder, Vector3(0.74, 0.64, 2.28), Vector3(0.42, 0.12, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(-0.74, 0.64, 2.28), Vector3(0.42, 0.12, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 0.68, -2.28), Vector3(1.88, 0.14, 0.06), _brake_mat)
	else:
		# Heavy Indian Delivery Truck ("HORN OK PLEASE" cargo vibe)
		var cargo_mat := StandardMaterial3D.new()
		cargo_mat.albedo_color = Color(0.86, 0.64, 0.14)
		cargo_mat.roughness = 0.55
		_add_child_box(_chassis_holder, Vector3(0.0, 0.95, 1.35), Vector3(2.05, 1.25, 1.65), _body_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.48, -0.82), Vector3(2.14, 1.85, 2.75), cargo_mat)
		_add_child_box(_chassis_holder, Vector3(0.0, 1.22, 2.19), Vector3(1.82, 0.58, 0.08), glass_mat)
		_add_child_box(_chassis_holder, Vector3(0.75, 0.65, 2.19), Vector3(0.36, 0.22, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(-0.75, 0.65, 2.19), Vector3(0.36, 0.22, 0.06), head_mat)
		_add_child_box(_chassis_holder, Vector3(0.82, 0.68, -2.21), Vector3(0.36, 0.22, 0.06), _brake_mat)
		_add_child_box(_chassis_holder, Vector3(-0.82, 0.68, -2.21), Vector3(0.36, 0.22, 0.06), _brake_mat)


func _apply_paint_preset(idx: int) -> void:
	_paint_idx = idx % PAINT_PRESETS.size()
	var p: Dictionary = PAINT_PRESETS[_paint_idx]
	if _body_mat:
		_body_mat.albedo_color = p["color"]
		_body_mat.metallic = p["metallic"]
		_body_mat.roughness = p["roughness"]
		_body_mat.clearcoat = p["clearcoat"]
	if _paint_btn:
		_paint_btn.text = p["name"]


func _setup_particles() -> void:
	# 1. Tire Drift Smoke
	_smoke_particles = CPUParticles3D.new()
	_smoke_particles.position = Vector3(0.0, 0.25, -1.65)
	_smoke_particles.emitting = false
	_smoke_particles.amount = 28
	_smoke_particles.lifetime = 0.75
	_smoke_particles.local_coords = false
	_smoke_particles.direction = Vector3(0.0, 0.6, -1.0)
	_smoke_particles.spread = 35.0
	_smoke_particles.gravity = Vector3(0.0, 1.8, 0.0)
	_smoke_particles.initial_velocity_min = 2.5
	_smoke_particles.initial_velocity_max = 5.5
	_smoke_particles.scale_amount_min = 0.55
	_smoke_particles.scale_amount_max = 1.45
	var sm_mat := StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.86, 0.86, 0.88, 0.45)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sm_mesh := SphereMesh.new()
	sm_mesh.radius = 0.32
	sm_mesh.height = 0.64
	sm_mesh.radial_segments = 8
	sm_mesh.rings = 6
	sm_mesh.material = sm_mat
	_smoke_particles.mesh = sm_mesh
	_car.add_child(_smoke_particles)

	# 2. Collision Sparks
	_spark_particles = CPUParticles3D.new()
	_spark_particles.position = Vector3(0.0, 0.7, 1.8)
	_spark_particles.emitting = false
	_spark_particles.one_shot = true
	_spark_particles.explosiveness = 0.92
	_spark_particles.amount = 24
	_spark_particles.lifetime = 0.55
	_spark_particles.local_coords = false
	_spark_particles.direction = Vector3(0.0, 1.0, 0.0)
	_spark_particles.spread = 110.0
	_spark_particles.gravity = Vector3(0.0, -14.0, 0.0)
	_spark_particles.initial_velocity_min = 6.0
	_spark_particles.initial_velocity_max = 13.0
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(1.0, 0.72, 0.16)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.6, 0.08)
	sp_mat.emission_energy_multiplier = 4.0
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(0.09, 0.09, 0.24)
	sp_mesh.material = sp_mat
	_spark_particles.mesh = sp_mesh
	_car.add_child(_spark_particles)

	# 3. Nitro Exhaust Flame
	_nitro_particles = CPUParticles3D.new()
	_nitro_particles.position = Vector3(0.0, 0.42, -2.35)
	_nitro_particles.emitting = false
	_nitro_particles.amount = 24
	_nitro_particles.lifetime = 0.22
	_nitro_particles.local_coords = false
	_nitro_particles.direction = Vector3(0.0, 0.05, -1.0)
	_nitro_particles.spread = 14.0
	_nitro_particles.gravity = Vector3.ZERO
	_nitro_particles.initial_velocity_min = 9.0
	_nitro_particles.initial_velocity_max = 15.0
	var nf_mat := StandardMaterial3D.new()
	nf_mat.albedo_color = Color(0.18, 0.78, 1.0)
	nf_mat.emission_enabled = true
	nf_mat.emission = Color(0.15, 0.75, 1.0)
	nf_mat.emission_energy_multiplier = 5.0
	nf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var nf_mesh := SphereMesh.new()
	nf_mesh.radius = 0.18
	nf_mesh.height = 0.36
	nf_mesh.radial_segments = 6
	nf_mesh.rings = 4
	nf_mesh.material = nf_mat
	_nitro_particles.mesh = nf_mesh
	_car.add_child(_nitro_particles)

	# 4. Floating Dust Motes
	_dust_particles = CPUParticles3D.new()
	_dust_particles.position = Vector3(0.0, 3.0, 4.0)
	_dust_particles.emitting = true
	_dust_particles.amount = 34
	_dust_particles.lifetime = 3.5
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust_particles.emission_box_extents = Vector3(14.0, 4.0, 14.0)
	_dust_particles.gravity = Vector3(0.0, 0.08, 0.0)
	_dust_particles.initial_velocity_min = 0.1
	_dust_particles.initial_velocity_max = 0.35
	var dm_mat := StandardMaterial3D.new()
	dm_mat.albedo_color = Color(1.0, 0.95, 0.82, 0.5)
	dm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm_mat.emission_enabled = true
	dm_mat.emission = Color(1.0, 0.9, 0.68)
	dm_mat.emission_energy_multiplier = 1.4
	dm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dm_mesh := SphereMesh.new()
	dm_mesh.radius = 0.045
	dm_mesh.height = 0.09
	dm_mesh.radial_segments = 6
	dm_mesh.rings = 4
	dm_mesh.material = dm_mat
	_dust_particles.mesh = dm_mesh
	_car.add_child(_dust_particles)

	# 5. Monsoon Rain Streaks
	_rain_particles = CPUParticles3D.new()
	_rain_particles.position = Vector3(0.0, 14.0, 6.0)
	_rain_particles.emitting = false
	_rain_particles.amount = 110
	_rain_particles.lifetime = 0.85
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(22.0, 2.0, 24.0)
	_rain_particles.direction = Vector3(0.0, -1.0, 0.0)
	_rain_particles.spread = 4.0
	_rain_particles.gravity = Vector3(0.0, -28.0, 0.0)
	_rain_particles.initial_velocity_min = 16.0
	_rain_particles.initial_velocity_max = 22.0
	var rn_mat := StandardMaterial3D.new()
	rn_mat.albedo_color = Color(0.72, 0.84, 0.98, 0.42)
	rn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rn_mesh := BoxMesh.new()
	rn_mesh.size = Vector3(0.025, 0.85, 0.025)
	rn_mesh.material = rn_mat
	_rain_particles.mesh = rn_mesh
	_car.add_child(_rain_particles)


func _setup_audio_engine() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _audio_mix_rate
	gen.buffer_length = 0.08
	_audio_player = AudioStreamPlayer.new()
	_audio_player.stream = gen
	_audio_player.volume_db = -7.0
	add_child(_audio_player)
	_audio_player.play()
	_audio_playback = _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _fill_audio_buffer() -> void:
	if not _sfx_enabled or _audio_playback == null:
		return
	var frames: int = _audio_playback.get_frames_available()
	if frames <= 0:
		return

	var inv_rate: float = 1.0 / _audio_mix_rate
	for i in range(frames):
		# Warm throaty engine (fundamental + sub-octave + mild harmonic)
		_eng_phase = fmod(_eng_phase + _cur_rpm_hz * inv_rate, 1.0)
		_sub_phase = fmod(_sub_phase + (_cur_rpm_hz * 0.5) * inv_rate, 1.0)
		var saw: float = (_eng_phase * 2.0 - 1.0) * 0.22
		var sub: float = sin(_sub_phase * TAU) * 0.32
		var eng_gain: float = 0.16 + _cur_throttle * 0.18 + (0.12 if _cur_nitro else 0.0)
		var sample: float = (saw + sub) * eng_gain

		# Indian Dual-Tone Car Horn (420 Hz + 530 Hz)
		if _cur_honking:
			_horn_phase_a = fmod(_horn_phase_a + 420.0 * inv_rate, 1.0)
			_horn_phase_b = fmod(_horn_phase_b + 530.0 * inv_rate, 1.0)
			sample += (sin(_horn_phase_a * TAU) + sin(_horn_phase_b * TAU)) * 0.22

		# Tire Drift Screech
		if _cur_drifting:
			_screech_phase = fmod(_screech_phase + 980.0 * inv_rate, 1.0)
			sample += sin(_screech_phase * TAU) * 0.085

		# Crash Thud Envelope
		if _crash_sfx_env > 0.002:
			sample += (randf() * 2.0 - 1.0) * _crash_sfx_env * 0.55
			_crash_sfx_env *= 0.9992

		# Delivery Success Chime
		if _chime_sfx_env > 0.002:
			_chime_phase = fmod(_chime_phase + 880.0 * inv_rate, 1.0)
			sample += sin(_chime_phase * TAU) * _chime_sfx_env * 0.25
			_chime_sfx_env *= 0.9996

		sample = clampf(sample, -0.9, 0.9)
		_audio_playback.push_frame(Vector2(sample, sample))


func _setup_gps_and_beacon() -> void:
	_gps_arrow = Node3D.new()
	_gps_mat = StandardMaterial3D.new()
	_gps_mat.albedo_color = Color(1.0, 0.72, 0.1)
	_gps_mat.emission_enabled = true
	_gps_mat.emission = Color(1.0, 0.72, 0.1)
	_gps_mat.emission_energy_multiplier = 2.8
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.36
	cone.height = 1.15
	tip.mesh = cone
	tip.material_override = _gps_mat
	tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_gps_arrow.add_child(tip)
	add_child(_gps_arrow)

	_beacon_node = Node3D.new()
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.7, 0.1, 0.45)
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.7, 0.1)
	_beacon_mat.emission_energy_multiplier = 2.4
	var bmesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.8
	cyl.bottom_radius = 2.8
	cyl.height = 20.0
	bmesh.mesh = cyl
	bmesh.material_override = _beacon_mat
	bmesh.position = Vector3(0.0, 10.0, 0.0)
	_beacon_node.add_child(bmesh)
	add_child(_beacon_node)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.far = 480.0
	_cam.position = Vector3(0.0, 3.6, -24.0)
	add_child(_cam)
	_cam.make_current()


func _build_post_fx_and_hud() -> void:
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 1
	add_child(fx_layer)

	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float ca_strength = 0.0018;
uniform float vignette_strength = 0.34;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float dist = length(dir);
	float r = texture(screen_texture, uv + dir * ca_strength * dist).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - dir * ca_strength * dist).b;
	vec3 col = vec3(r, g, b);
	float vig = smoothstep(0.95, 0.38, dist);
	col *= mix(1.0 - vignette_strength, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
"""
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = sh
	_fx_rect.material = sh_mat
	fx_layer.add_child(_fx_rect)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)

	# Top-Left: Live Minimap Radar + Cash + Objective
	_minimap = MinimapControl.new()
	_minimap.position = Vector2(14, 12)
	_minimap.size = Vector2(138, 138)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in _restaurants:
		var rp: Vector3 = r["pos"]
		_minimap.rest_pts.append(Vector2(rp.x, rp.z))
	root.add_child(_minimap)

	_stats_label = _make_pill("Rs. 650 | Orders: 0 | FPS: 60")
	_stats_label.position = Vector2(162, 12)
	root.add_child(_stats_label)

	_objective_label = _make_pill("GPS: Drive to Restaurant")
	_objective_label.position = Vector2(162, 52)
	_objective_label.add_theme_font_size_override("font_size", 15)
	root.add_child(_objective_label)

	# Top-Right: 2 neat rows of compact toggle buttons (never overflows mobile screens)
	var btn_rows := VBoxContainer.new()
	btn_rows.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_rows.offset_left = -450
	btn_rows.offset_right = -14
	btn_rows.offset_top = 12
	btn_rows.offset_bottom = 96
	btn_rows.add_theme_constant_override("separation", 6)
	root.add_child(btn_rows)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_END
	row1.add_theme_constant_override("separation", 6)
	btn_rows.add_child(row1)

	_time_btn = _make_btn("SUNSET")
	_time_btn.pressed.connect(func():
		_time_idx = (_time_idx + 1) % TIME_MODES.size()
		_apply_atmosphere()
	)
	row1.add_child(_time_btn)

	_weather_btn = _make_btn("CLEAR")
	_weather_btn.pressed.connect(func():
		_weather_idx = (_weather_idx + 1) % WEATHER_MODES.size()
		_apply_atmosphere()
	)
	row1.add_child(_weather_btn)

	_mode_btn = _make_btn("DELIVERY")
	_mode_btn.pressed.connect(_toggle_game_mode)
	row1.add_child(_mode_btn)

	var garage_btn := _make_btn("GARAGE")
	garage_btn.pressed.connect(_toggle_garage)
	row1.add_child(garage_btn)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_END
	row2.add_theme_constant_override("separation", 6)
	btn_rows.add_child(row2)

	_cam_btn = _make_btn("CHASE")
	_cam_btn.pressed.connect(_cycle_camera)
	row2.add_child(_cam_btn)

	_paint_btn = _make_btn("BLACK")
	_paint_btn.pressed.connect(func(): _apply_paint_preset(_paint_idx + 1))
	row2.add_child(_paint_btn)

	_sfx_btn = _make_btn("SFX:ON")
	_sfx_btn.pressed.connect(_toggle_sfx)
	row2.add_child(_sfx_btn)

	_fx_btn = _make_btn("FX:ON")
	_fx_btn.pressed.connect(_toggle_fx)
	row2.add_child(_fx_btn)

	var reset_btn := _make_btn("RESET")
	reset_btn.pressed.connect(_reset_car)
	row2.add_child(reset_btn)

	# Bottom-Center: Speedometer + Nitro Meter
	_speed_label = _make_pill("0 KM/H")
	_speed_label.add_theme_font_size_override("font_size", 24)
	_speed_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed_label.offset_left = -95
	_speed_label.offset_right = 95
	_speed_label.offset_top = -84
	_speed_label.offset_bottom = -38
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_speed_label)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0
	_nitro_bar.max_value = 100.0
	_nitro_bar.value = 100.0
	_nitro_bar.show_percentage = false
	_nitro_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_nitro_bar.offset_left = -95
	_nitro_bar.offset_right = 95
	_nitro_bar.offset_top = -30
	_nitro_bar.offset_bottom = -14
	var nb_fill := StyleBoxFlat.new()
	nb_fill.bg_color = Color(0.12, 0.78, 1.0)
	nb_fill.set_corner_radius_all(6)
	_nitro_bar.add_theme_stylebox_override("fill", nb_fill)
	root.add_child(_nitro_bar)

	# Roast Toast Banner
	_roast_panel = PanelContainer.new()
	var rp := StyleBoxFlat.new()
	rp.bg_color = Color(0.05, 0.06, 0.09, 0.86)
	rp.border_color = Color(0.96, 0.72, 0.1, 0.92)
	rp.set_border_width_all(2)
	rp.set_corner_radius_all(12)
	rp.content_margin_left = 14
	rp.content_margin_right = 14
	rp.content_margin_top = 8
	rp.content_margin_bottom = 8
	_roast_panel.add_theme_stylebox_override("panel", rp)
	_roast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_roast_panel.offset_left = -280
	_roast_panel.offset_right = 280
	_roast_panel.offset_top = 102
	_roast_panel.offset_bottom = 148
	_roast_label = Label.new()
	_roast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roast_label.add_theme_font_size_override("font_size", 16)
	_roast_panel.add_child(_roast_label)
	_roast_panel.visible = false
	root.add_child(_roast_panel)

	# Customer Dialogue Modal
	_build_dialogue_modal(root)

	# In-Game Garage Modal
	_build_garage_modal(root)

	# Multi-Touch Controls (Left: Steer + Horn | Right: Gas + Brake + Drift + Nitro)
	_touch_controls["left"] = _make_pad(root, "<", Control.PRESET_BOTTOM_LEFT, Vector2(22, -142), Vector2(114, 114), Color(0.08, 0.1, 0.14, 0.72))
	_touch_controls["right"] = _make_pad(root, ">", Control.PRESET_BOTTOM_LEFT, Vector2(152, -142), Vector2(114, 114), Color(0.08, 0.1, 0.14, 0.72))
	_touch_controls["horn"] = _make_pad(root, "HORN", Control.PRESET_BOTTOM_LEFT, Vector2(22, -230), Vector2(114, 74), Color(0.62, 0.42, 0.06, 0.76))

	_touch_controls["gas"] = _make_pad(root, "GAS", Control.PRESET_BOTTOM_RIGHT, Vector2(-136, -172), Vector2(114, 144), Color(0.06, 0.45, 0.22, 0.78))
	_touch_controls["brake"] = _make_pad(root, "BRK", Control.PRESET_BOTTOM_RIGHT, Vector2(-268, -134), Vector2(114, 106), Color(0.55, 0.1, 0.1, 0.78))
	_touch_controls["drift"] = _make_pad(root, "DRIFT", Control.PRESET_BOTTOM_RIGHT, Vector2(-268, -224), Vector2(114, 76), Color(0.76, 0.48, 0.05, 0.78))
	_touch_controls["nitro"] = _make_pad(root, "NOS", Control.PRESET_BOTTOM_RIGHT, Vector2(-136, -262), Vector2(114, 76), Color(0.06, 0.48, 0.76, 0.82))


func _build_dialogue_modal(root: Control) -> void:
	_dialogue_panel = PanelContainer.new()
	var dp := StyleBoxFlat.new()
	dp.bg_color = Color(0.05, 0.07, 0.11, 0.95)
	dp.border_color = Color(0.18, 0.88, 0.55, 0.95)
	dp.set_border_width_all(3)
	dp.set_corner_radius_all(16)
	dp.content_margin_left = 20
	dp.content_margin_right = 20
	dp.content_margin_top = 16
	dp.content_margin_bottom = 16
	_dialogue_panel.add_theme_stylebox_override("panel", dp)
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER)
	_dialogue_panel.offset_left = -280
	_dialogue_panel.offset_right = 280
	_dialogue_panel.offset_top = -170
	_dialogue_panel.offset_bottom = 170
	_dialogue_panel.visible = false

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_dialogue_panel.add_child(vbox)

	_dlg_title = Label.new()
	_dlg_title.add_theme_font_size_override("font_size", 20)
	vbox.add_child(_dlg_title)

	_dlg_body = Label.new()
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_dlg_body.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_dlg_body)

	var b1 := _make_btn("1. Sorry Sir! Fresh order laya hoon (+Rs. 250)")
	b1.custom_minimum_size = Vector2(0, 44)
	b1.pressed.connect(func(): _finish_customer_chat(250, "Customer: Good boy! 5-star rating de di!"))
	vbox.add_child(b1)

	var b2 := _make_btn("2. City mein full traffic tha bro! (+Rs. 300)")
	b2.custom_minimum_size = Vector2(0, 44)
	b2.pressed.connect(func(): _finish_customer_chat(300, "Customer: Haha sahi bola, extra tip le le!"))
	vbox.add_child(b2)

	var b3 := _make_btn("3. Roast Back: Khud bana leta bhai! (+Rs. 400)")
	b3.custom_minimum_size = Vector2(0, 44)
	b3.pressed.connect(func(): _finish_customer_chat(400, "Customer: Aree legend nikla tu toh! Full tip!"))
	vbox.add_child(b3)

	root.add_child(_dialogue_panel)


func _build_garage_modal(root: Control) -> void:
	_garage_panel = PanelContainer.new()
	var gp := StyleBoxFlat.new()
	gp.bg_color = Color(0.04, 0.06, 0.1, 0.96)
	gp.border_color = Color(0.95, 0.72, 0.14, 0.95)
	gp.set_border_width_all(3)
	gp.set_corner_radius_all(16)
	gp.content_margin_left = 20
	gp.content_margin_right = 20
	gp.content_margin_top = 16
	gp.content_margin_bottom = 16
	_garage_panel.add_theme_stylebox_override("panel", gp)
	_garage_panel.set_anchors_preset(Control.PRESET_CENTER)
	_garage_panel.offset_left = -310
	_garage_panel.offset_right = 310
	_garage_panel.offset_top = -205
	_garage_panel.offset_bottom = 205
	_garage_panel.visible = false

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_garage_panel.add_child(vb)

	_garage_cash_lbl = Label.new()
	_garage_cash_lbl.text = "GWALIOR MOD GARAGE  |  Balance: Rs. 650"
	_garage_cash_lbl.add_theme_font_size_override("font_size", 20)
	vb.add_child(_garage_cash_lbl)

	_btn_turbo = _make_btn("Buy Turbo Engine (+25% Speed) - Rs. 400")
	_btn_turbo.custom_minimum_size = Vector2(0, 42)
	_btn_turbo.pressed.connect(_buy_turbo)
	vb.add_child(_btn_turbo)

	_btn_grip = _make_btn("Buy Pro Drift Tires (Better Control) - Rs. 350")
	_btn_grip.custom_minimum_size = Vector2(0, 42)
	_btn_grip.pressed.connect(_buy_grip)
	vb.add_child(_btn_grip)

	_btn_glow = _make_btn("Buy Cyan Neon Underglow - Rs. 300")
	_btn_glow.custom_minimum_size = Vector2(0, 42)
	_btn_glow.pressed.connect(_buy_underglow)
	vb.add_child(_btn_glow)

	var veh_row := HBoxContainer.new()
	veh_row.add_theme_constant_override("separation", 8)
	vb.add_child(veh_row)

	_btn_suv = _make_btn("SUV (EQUIPPED)")
	_btn_suv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_suv.custom_minimum_size = Vector2(0, 44)
	_btn_suv.pressed.connect(func(): _select_vehicle(0))
	veh_row.add_child(_btn_suv)

	_btn_gt = _make_btn("GT Coupe (Rs. 600)")
	_btn_gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gt.custom_minimum_size = Vector2(0, 44)
	_btn_gt.pressed.connect(func(): _select_vehicle(1))
	veh_row.add_child(_btn_gt)

	_btn_truck = _make_btn("Truck (Rs. 800)")
	_btn_truck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_truck.custom_minimum_size = Vector2(0, 44)
	_btn_truck.pressed.connect(func(): _select_vehicle(2))
	veh_row.add_child(_btn_truck)

	var close_btn := _make_btn("CLOSE GARAGE & DRIVE")
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.pressed.connect(_toggle_garage)
	vb.add_child(close_btn)

	root.add_child(_garage_panel)


func _refresh_garage_ui() -> void:
	_garage_cash_lbl.text = "GWALIOR MOD GARAGE  |  Balance: Rs. %d" % _cash
	_btn_turbo.text = "Turbo Engine: INSTALLED" if _has_turbo else "Buy Turbo Engine (+25% Speed) - Rs. 400"
	_btn_grip.text = "Pro Drift Tires: INSTALLED" if _has_grip else "Buy Pro Drift Tires (Better Control) - Rs. 350"
	_btn_glow.text = ("Neon Underglow: ON (Tap to Toggle)" if _underglow_light.visible else "Neon Underglow: OFF (Tap to Toggle)") if _has_underglow else "Buy Cyan Neon Underglow - Rs. 300"
	_btn_suv.text = "SUV (ACTIVE)" if _vehicle_class == 0 else "Equip SUV"
	_btn_gt.text = ("GT Coupe (ACTIVE)" if _vehicle_class == 1 else "Equip GT Coupe") if _unlocked_gt else "Buy GT Coupe (Rs. 600)"
	_btn_truck.text = ("Truck (ACTIVE)" if _vehicle_class == 2 else "Equip Truck (+Rs.150)") if _unlocked_truck else "Buy Truck (Rs. 800)"


func _toggle_garage() -> void:
	if _dialogue_open:
		return
	_garage_open = not _garage_open
	_active_touches.clear()
	_garage_panel.visible = _garage_open
	if _garage_open:
		_refresh_garage_ui()


func _buy_turbo() -> void:
	if _has_turbo or _cash < 400:
		return
	_cash -= 400
	_has_turbo = true
	_chime_sfx_env = 0.8
	_refresh_garage_ui()
	_show_roast("Garage: Turbo Charger fitted! Full power unlocked!")


func _buy_grip() -> void:
	if _has_grip or _cash < 350:
		return
	_cash -= 350
	_has_grip = true
	_chime_sfx_env = 0.8
	_refresh_garage_ui()
	_show_roast("Garage: Pro Grip Tires installed!")


func _buy_underglow() -> void:
	if _has_underglow:
		var next_vis: bool = not _underglow_light.visible
		_underglow_light.visible = next_vis
		_underglow_mesh.visible = next_vis
		_refresh_garage_ui()
		return
	if _cash < 300:
		return
	_cash -= 300
	_has_underglow = true
	_underglow_light.visible = true
	_underglow_mesh.visible = true
	_chime_sfx_env = 0.8
	_refresh_garage_ui()
	_show_roast("Garage: Cyan Neon Underglow installed! Try NIGHT mode!")


func _select_vehicle(v_idx: int) -> void:
	if v_idx == 1 and not _unlocked_gt:
		if _cash < 600:
			return
		_cash -= 600
		_unlocked_gt = true
		_chime_sfx_env = 0.8
	elif v_idx == 2 and not _unlocked_truck:
		if _cash < 800:
			return
		_cash -= 800
		_unlocked_truck = true
		_chime_sfx_env = 0.8

	_vehicle_class = v_idx
	_rebuild_vehicle_body()
	_refresh_garage_ui()
	var vnames := ["Classic SUV", "GT Sports Coupe", "Heavy Delivery Truck"]
	_show_roast("Garage: Equipped " + vnames[v_idx] + "!")


func _start_new_delivery_job() -> void:
	_current_restaurant_idx = _deliveries % _restaurants.size()
	_current_customer_idx = (_deliveries + 1) % _customer_spots.size()
	_current_order = ORDERS[_deliveries % ORDERS.size()]
	_mission_stage = 0
	var rest: Dictionary = _restaurants[_current_restaurant_idx]
	var cspot: Dictionary = _customer_spots[_current_customer_idx]
	_active_customer_npc.position = cspot["pos"]
	_update_mission_markers()
	_show_roast("New Order! Pick up %s from %s!" % [_current_order["food"], rest["name"]])


func _update_mission_markers() -> void:
	var show_markers := _delivery_mode
	_gps_arrow.visible = show_markers
	_beacon_node.visible = show_markers
	if _minimap:
		_minimap.show_target = show_markers
	if not show_markers:
		_objective_label.text = "FREE ROAM: Test Rain, Night, Garage & Nitro!"
		return

	if _mission_stage == 0:
		var rest: Dictionary = _restaurants[_current_restaurant_idx]
		var target_pos: Vector3 = rest["pickup"]
		_beacon_node.position = target_pos
		_beacon_mat.albedo_color = Color(1.0, 0.72, 0.08, 0.48)
		_beacon_mat.emission = Color(1.0, 0.72, 0.08)
		_gps_mat.albedo_color = Color(1.0, 0.72, 0.08)
		_gps_mat.emission = Color(1.0, 0.72, 0.08)
		_objective_label.text = "PICKUP: %s" % rest["name"]
		if _minimap:
			_minimap.target_pos = Vector2(target_pos.x, target_pos.z)
			_minimap.target_color = Color(1.0, 0.74, 0.1)
	else:
		var cspot: Dictionary = _customer_spots[_current_customer_idx]
		var target_pos: Vector3 = cspot["pos"]
		_beacon_node.position = target_pos
		_beacon_mat.albedo_color = Color(0.12, 0.95, 0.45, 0.48)
		_beacon_mat.emission = Color(0.12, 0.95, 0.45)
		_gps_mat.albedo_color = Color(0.12, 0.95, 0.45)
		_gps_mat.emission = Color(0.12, 0.95, 0.45)
		_objective_label.text = "DELIVER: %s (%s)" % [_current_order["customer"], cspot["area"]]
		if _minimap:
			_minimap.target_pos = Vector2(target_pos.x, target_pos.z)
			_minimap.target_color = Color(0.15, 0.95, 0.48)


func _open_customer_dialogue() -> void:
	_dialogue_open = true
	_active_touches.clear()
	_dlg_title.text = "%s (%s)" % [_current_order["customer"], _current_order["food"]]
	_dlg_body.text = "\"%s\"" % _current_order["line"]
	_dialogue_panel.visible = true


func _finish_customer_chat(reward: int, reaction: String) -> void:
	_dialogue_open = false
	_dialogue_panel.visible = false
	var bonus: int = 150 if _vehicle_class == 2 else 0
	var total: int = reward + bonus
	_cash += total
	_deliveries += 1
	_chime_sfx_env = 0.9
	_show_roast(reaction + " (+Rs. %d)" % total)
	_start_new_delivery_job()


func _on_car_collision(body: Node) -> void:
	if body == _ground_body:
		return
	if _car.linear_velocity.length() > 4.2 and _crash_cooldown <= 0.0:
		_spark_particles.restart()
		_spark_particles.emitting = true
		_crash_sfx_env = 0.95
		_show_roast(CRASH_ROASTS[randi() % CRASH_ROASTS.size()])
		_crash_cooldown = 3.0


func _process(delta: float) -> void:
	_fill_audio_buffer()

	# Subtle Monsoon Lightning Flash in Rain mode
	if WEATHER_MODES[_weather_idx] == "RAIN":
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_flash = 1.0
			_lightning_timer = randf_range(6.0, 13.0)
		if _lightning_flash > 0.0:
			_lightning_flash = maxf(0.0, _lightning_flash - delta * 4.5)
			_sun.light_energy = 1.1 + _lightning_flash * 3.8


func _physics_process(delta: float) -> void:
	if not _car:
		return

	_update_traffic(delta)
	_update_pedestrians(delta)

	var forward_dir := _car.global_transform.basis.z
	var forward_speed := _car.linear_velocity.dot(forward_dir)
	var speed_kmh := absf(forward_speed) * 3.6
	var paused := _dialogue_open or _garage_open

	var power_mult := 1.0
	var top_spd := BASE_TOP_SPEED
	if _has_turbo:
		power_mult *= 1.25
		top_spd += 35.0
	if _vehicle_class == 1:
		power_mult *= 1.2
		top_spd += 28.0
	elif _vehicle_class == 2:
		power_mult *= 0.92
		top_spd -= 20.0

	if paused:
		_car.engine_force = 0.0
		_car.brake = BRAKE_FORCE * 1.4
		_smoke_particles.emitting = false
		_nitro_particles.emitting = false
		_cur_throttle = 0.0
		_cur_drifting = false
		_cur_honking = false
		_cur_nitro = false
	else:
		var steer_in: float = (1.0 if _is_held("left") else 0.0) - (1.0 if _is_held("right") else 0.0)
		var spd_fac: float = clampf(1.0 - (speed_kmh / 240.0), 0.35, 1.0)
		_car.steering = move_toward(_car.steering, steer_in * MAX_STEER * spd_fac, delta * 3.5)

		var gas := _is_held("gas")
		var brk := _is_held("brake")
		var drift := _is_held("drift")
		var horn := _is_held("horn")
		var want_nitro := _is_held("nitro") and _nitro_fuel > 3.0 and not brk

		if want_nitro:
			_nitro_fuel = maxf(0.0, _nitro_fuel - delta * 34.0)
			gas = true
		else:
			var recharge: float = 16.0 if (drift and speed_kmh > 30.0) else 6.0
			_nitro_fuel = minf(100.0, _nitro_fuel + delta * recharge)

		var force := 0.0
		var brake_f := 0.0
		var cur_max_spd: float = top_spd + (45.0 if want_nitro else 0.0)
		if gas and speed_kmh < cur_max_spd:
			force = BASE_ENGINE_POWER * power_mult * (1.7 if want_nitro else 1.0)
		elif brk:
			if forward_speed > 2.0:
				brake_f = BRAKE_FORCE
			else:
				force = -REVERSE_POWER

		var base_grip: float = 4.0 if _has_grip else 3.3
		if WEATHER_MODES[_weather_idx] == "RAIN":
			base_grip *= 0.82
		for w in _all_wheels:
			w.wheel_friction_slip = base_grip
		for rw in _rear_wheels:
			rw.wheel_friction_slip = 1.15 if drift else base_grip
		if drift:
			brake_f = maxf(brake_f, 14.0)

		_car.engine_force = force
		_car.brake = brake_f
		if _brake_mat:
			_brake_mat.emission_energy_multiplier = 4.2 if (brk or drift) else 1.0

		_smoke_particles.emitting = drift and speed_kmh > 25.0
		_nitro_particles.emitting = want_nitro

		_cur_throttle = 1.0 if gas else 0.0
		_cur_drifting = drift and speed_kmh > 28.0
		_cur_honking = horn
		_cur_nitro = want_nitro

		if horn and _horn_cooldown <= 0.0:
			_show_roast(HORN_ROASTS[randi() % HORN_ROASTS.size()])
			_horn_cooldown = 4.5

	_cur_rpm_hz = lerpf(_cur_rpm_hz, 42.0 + speed_kmh * 1.1 + _cur_throttle * 26.0 + (22.0 if _cur_nitro else 0.0), delta * 6.0)

	# Iridescent Color Shift
	var preset: Dictionary = PAINT_PRESETS[_paint_idx]
	if preset["iridescent"] and _body_mat:
		var view_dot: float = absf((_cam.global_position - _car.global_position).normalized().dot(forward_dir))
		_body_mat.albedo_color = Color(0.05, 0.45, 0.58).lerp(Color(0.45, 0.12, 0.65), view_dot)

	_update_camera(delta, speed_kmh)
	_update_mission_progress(speed_kmh)
	_update_minimap()

	_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	if _roast_timer > 0.0:
		_roast_timer -= delta
		if _roast_timer <= 0.0:
			_roast_panel.visible = false

	_speed_label.text = "%d KM/H" % int(round(speed_kmh))
	_nitro_bar.value = _nitro_fuel
	_stats_label.text = "Rs. %d | Orders: %d | FPS: %d" % [_cash, _deliveries, Engine.get_frames_per_second()]


func _update_minimap() -> void:
	if not _minimap or not _car:
		return
	_minimap.player_pos = Vector2(_car.global_position.x, _car.global_position.z)
	var fwd := _car.global_transform.basis.z
	_minimap.player_yaw = atan2(fwd.x, fwd.z)
	_minimap.traffic_pts.clear()
	for tc in _traffic:
		var b: AnimatableBody3D = tc["body"]
		_minimap.traffic_pts.append(Vector2(b.position.x, b.position.z))
	_minimap.queue_redraw()


func _update_mission_progress(speed_kmh: float) -> void:
	if not _delivery_mode or _dialogue_open or _garage_open:
		return

	var target_pos: Vector3
	if _mission_stage == 0:
		var rest: Dictionary = _restaurants[_current_restaurant_idx]
		target_pos = rest["pickup"]
	else:
		var cspot: Dictionary = _customer_spots[_current_customer_idx]
		target_pos = cspot["pos"]

	var arrow_pos := _car.global_position + Vector3(0.0, 2.95, 0.0)
	_gps_arrow.global_position = arrow_pos
	var flat_target := Vector3(target_pos.x, arrow_pos.y, target_pos.z)
	if arrow_pos.distance_to(flat_target) > 1.0:
		_gps_arrow.look_at(flat_target, Vector3.UP)

	var dist := _car.global_position.distance_to(target_pos)
	if _mission_stage == 0 and dist < 10.5:
		_mission_stage = 1
		_chime_sfx_env = 0.7
		_update_mission_markers()
		_show_roast("Order Picked Up! %s leke %s ke paas bhaag!" % [_current_order["food"], _current_order["customer"]])
	elif _mission_stage == 1 and dist < 11.5 and speed_kmh < 28.0:
		_open_customer_dialogue()


func _update_traffic(delta: float) -> void:
	for tc in _traffic:
		var body: AnimatableBody3D = tc["body"]
		var axis: String = tc["axis"]
		var dir: float = tc["dir"]
		var lane: float = tc["lane"]
		var spd: float = tc["speed"]
		var pos_val: float = tc["pos"]

		var blocked := false
		if _car and body.global_position.distance_to(_car.global_position) < 9.5:
			blocked = true

		if not blocked:
			pos_val += dir * spd * delta
			if pos_val > 240.0:
				pos_val = -240.0
			elif pos_val < -240.0:
				pos_val = 240.0
			tc["pos"] = pos_val

		if axis == "z":
			body.position = Vector3(lane, 0.0, pos_val)
			body.rotation_degrees = Vector3(0.0, 0.0 if dir > 0.0 else 180.0, 0.0)
		else:
			body.position = Vector3(pos_val, 0.0, lane)
			body.rotation_degrees = Vector3(0.0, 90.0 if dir > 0.0 else -90.0, 0.0)


func _update_pedestrians(delta: float) -> void:
	for p in _pedestrians:
		var node: Node3D = p["node"]
		var z: float = p["z"]
		var dir: float = p["dir"]
		var spd: float = p["speed"]
		var ph: float = p["phase"] + delta * 8.0
		z += dir * spd * delta
		if z > 155.0:
			dir = -1.0
		elif z < -155.0:
			dir = 1.0
		p["z"] = z
		p["dir"] = dir
		p["phase"] = ph
		node.position = Vector3(p["x"], 0.08 + absf(sin(ph)) * 0.08, z)
		node.rotation_degrees = Vector3(0.0, 0.0 if dir > 0.0 else 180.0, 0.0)


func _update_camera(delta: float, speed_kmh: float) -> void:
	var basis := _car.global_transform.basis
	var target_pos: Vector3
	var look_target: Vector3

	match _cam_mode:
		0: # Chase
			target_pos = _car.global_position - basis.z * 7.8 + Vector3(0.0, 3.1, 0.0)
			look_target = _car.global_position + basis.z * 6.0 + Vector3(0.0, 1.3, 0.0)
		1: # Hood
			target_pos = _car.global_position + basis.z * 0.65 + basis.y * 1.68
			look_target = _car.global_position + basis.z * 18.0 + basis.y * 1.4
		2: # Low-Angle Hero Shot
			target_pos = _car.global_position - basis.z * 5.6 + basis.x * 1.35 + Vector3(0.0, 1.15, 0.0)
			look_target = _car.global_position + basis.z * 4.0 + Vector3(0.0, 1.25, 0.0)
		_: # Far
			target_pos = _car.global_position - basis.z * 12.0 + Vector3(0.0, 5.2, 0.0)
			look_target = _car.global_position + basis.z * 4.0 + Vector3(0.0, 1.2, 0.0)

	var lerp_spd: float = 18.0 if _cam_mode == 1 else 8.0
	_cam.global_position = _cam.global_position.lerp(target_pos, clampf(delta * lerp_spd, 0.0, 1.0))
	_cam.look_at(look_target, Vector3.UP)
	var target_fov: float = clampf(66.0 + speed_kmh * 0.1 + (8.0 if _cur_nitro else 0.0), 66.0, 90.0)
	_cam.fov = lerpf(_cam.fov, target_fov, delta * 4.5)


func _toggle_game_mode() -> void:
	_delivery_mode = not _delivery_mode
	_mode_btn.text = "DELIVERY" if _delivery_mode else "ROAM"
	_update_mission_markers()


func _cycle_camera() -> void:
	_cam_mode = (_cam_mode + 1) % 4
	var names := ["CHASE", "HOOD", "HERO", "FAR"]
	_cam_btn.text = names[_cam_mode]


func _toggle_sfx() -> void:
	_sfx_enabled = not _sfx_enabled
	_sfx_btn.text = "SFX:ON" if _sfx_enabled else "SFX:OFF"
	if _audio_player:
		_audio_player.volume_db = -7.0 if _sfx_enabled else -80.0


func _toggle_fx() -> void:
	_fx_enabled = not _fx_enabled
	_fx_rect.visible = _fx_enabled
	_dust_particles.emitting = _fx_enabled and (WEATHER_MODES[_weather_idx] != "RAIN")
	_fx_btn.text = "FX:ON" if _fx_enabled else "FX:OFF"


func _reset_car() -> void:
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.global_position = _spawn_pos
	_car.rotation = Vector3.ZERO


func _show_roast(msg: String) -> void:
	_roast_label.text = msg
	_roast_panel.visible = true
	_roast_timer = 4.2


func _add_visual_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)


func _add_solid_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	sb.add_child(col)
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	sb.add_child(m)
	add_child(sb)


func _add_child_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot_deg
	parent.add_child(m)


func _make_pill(txt: String) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 15)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.09, 0.76)
	st.set_corner_radius_all(8)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	lbl.add_theme_stylebox_override("normal", st)
	return lbl


func _make_btn(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.add_theme_font_size_override("font_size", 14)
	btn.custom_minimum_size = Vector2(72, 36)
	return btn


func _make_pad(parent: Control, txt: String, preset: Control.LayoutPreset, off: Vector2, sz: Vector2, bg: Color) -> PanelContainer:
	var pad := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(1.0, 1.0, 1.0, 0.35)
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	pad.add_theme_stylebox_override("panel", st)
	pad.set_anchors_preset(preset)
	pad.offset_left = off.x
	pad.offset_top = off.y
	pad.offset_right = off.x + sz.x
	pad.offset_bottom = off.y + sz.y
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	pad.add_child(lbl)
	parent.add_child(pad)
	return pad


func _input(event: InputEvent) -> void:
	if _dialogue_open or _garage_open:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var hit := _find_touch_pad(t.position)
			if hit != "":
				_active_touches[t.index] = hit
		else:
			_active_touches.erase(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _active_touches.has(d.index):
			var hit := _find_touch_pad(d.position)
			if hit != "":
				_active_touches[d.index] = hit
			else:
				_active_touches.erase(d.index)


func _find_touch_pad(pt: Vector2) -> String:
	for k in _touch_controls.keys():
		var ctrl: Control = _touch_controls[k]
		if ctrl.get_global_rect().has_point(pt):
			return k
	return ""


func _is_held(act: String) -> bool:
	if _active_touches.values().has(act):
		return true
	match act:
		"left": return Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		"right": return Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		"gas": return Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
		"brake": return Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		"drift": return Input.is_key_pressed(KEY_SPACE)
		"horn": return Input.is_key_pressed(KEY_H)
		"nitro": return Input.is_key_pressed(KEY_SHIFT)
	return false
