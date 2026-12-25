extends Node3D

# Milestone 2: Sunlit Realistic 3D Driving World + Vehicle Physics + Multi-Touch HUD

const MAX_STEER := 0.48
const ENGINE_POWER := 1450.0
const REVERSE_POWER := 750.0
const BRAKE_FORCE := 42.0
const TOP_SPEED_KMH := 165.0

const PAINT_COLORS := [
	{"name": "BLACK", "color": Color(0.03, 0.03, 0.04)},
	{"name": "WHITE", "color": Color(0.92, 0.93, 0.95)},
	{"name": "RED", "color": Color(0.68, 0.04, 0.05)},
	{"name": "TEAL", "color": Color(0.03, 0.24, 0.26)}
]

const ROASTS := [
	"Auto Wala Chacha: Abe hero! Road tere chacha ka hai kya?",
	"Traffic Uncle: Indicator tera decoration ke liye laga hai?",
	"Delivery Boss: Order thanda ho gaya bhai, accelerator daba!",
	"Street Biker: Drift kam maar, warna chai gir jayegi!",
	"Speed Camera: Chalaan kat gaya, Rs. 0 discount milega!",
	"Gully Legend: Bhai Scorpio vibe full on hai aaj!"
]

var _car: VehicleBody3D
var _wheels: Array[VehicleWheel3D] = []
var _rear_wheels: Array[VehicleWheel3D] = []
var _body_mat: StandardMaterial3D
var _brake_mat: StandardMaterial3D
var _cam: Camera3D
var _checkpoint_node: Node3D
var _checkpoint_pos := Vector3(0.0, 0.0, 120.0)

var _touch_controls: Dictionary = {} # action_name -> Control
var _active_touches: Dictionary = {} # finger_index -> action_name
var _speed_label: Label
var _stats_label: Label
var _roast_panel: PanelContainer
var _roast_label: Label
var _cam_btn: Button
var _paint_btn: Button

var _cam_mode := 0 # 0 = Chase, 1 = Hood, 2 = Far
var _paint_idx := 0
var _cash := 500
var _deliveries := 0
var _roast_timer := 0.0
var _roast_cooldown := 0.0
var _spawn_pos := Vector3(0.0, 1.1, 0.0)


func _ready() -> void:
	_setup_lighting_and_sky()
	_build_world()
	_build_vehicle()
	_setup_camera()
	_setup_checkpoint()
	_build_mobile_hud()
	_show_roast("Delivery Boss: Milestone 2 live! Green checkpoint tak gaadi bhaga!")


func _setup_lighting_and_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := PhysicalSkyMaterial.new()
	sky_mat.rayleigh_coefficient = 2.0
	sky_mat.mie_coefficient = 0.005
	sky_mat.turbidity = 8.0
	sky_mat.sun_disk_scale = 1.2
	sky_mat.energy_multiplier = 1.35
	sky.sky_material = sky_mat
	env.sky = sky

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65

	env.fog_enabled = true
	env.fog_density = 0.002
	env.fog_aerial_perspective = 0.85
	env.fog_sky_affect = 0.0

	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.89)
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 130.0
	sun.shadow_bias = 0.05
	sun.rotation_degrees = Vector3(-36.0, -32.0, 0.0)
	add_child(sun)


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


func _build_world() -> void:
	# Ground terrain with subtle PBR bump
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.24, 0.34, 0.16)
	ground_mat.roughness = 0.94
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = _make_noise_normal(0.06, 3.0)
	ground_mat.normal_scale = 0.45
	ground_mat.uv1_triplanar = true
	ground_mat.uv1_scale = Vector3(0.15, 0.15, 0.15)

	var ground_body := StaticBody3D.new()
	var ground_col := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(700.0, 2.0, 700.0)
	ground_col.shape = ground_shape
	ground_body.position = Vector3(0.0, -1.0, 0.0)
	ground_body.add_child(ground_col)

	var ground_mesh := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(700.0, 2.0, 700.0)
	ground_mesh.mesh = gbox
	ground_mesh.material_override = ground_mat
	ground_body.add_child(ground_mesh)
	add_child(ground_body)

	# Textured PBR Asphalt Highway (Crossroads + Loop)
	var asphalt_mat := StandardMaterial3D.new()
	asphalt_mat.albedo_color = Color(0.13, 0.135, 0.145)
	asphalt_mat.roughness = 0.78
	asphalt_mat.normal_enabled = true
	asphalt_mat.normal_texture = _make_noise_normal(0.18, 4.5)
	asphalt_mat.normal_scale = 0.5
	asphalt_mat.uv1_triplanar = true
	asphalt_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)

	_add_road_strip(Vector3(0.0, 0.015, 0.0), Vector3(16.0, 0.03, 520.0), asphalt_mat)
	_add_road_strip(Vector3(0.0, 0.016, 120.0), Vector3(360.0, 0.03, 14.0), asphalt_mat)
	_add_road_strip(Vector3(0.0, 0.016, -120.0), Vector3(360.0, 0.03, 14.0), asphalt_mat)
	_add_road_strip(Vector3(175.0, 0.017, 0.0), Vector3(14.0, 0.03, 254.0), asphalt_mat)
	_add_road_strip(Vector3(-175.0, 0.017, 0.0), Vector3(14.0, 0.03, 254.0), asphalt_mat)

	# Crisp highway lane markings & curbs
	var white_line := StandardMaterial3D.new()
	white_line.albedo_color = Color(0.92, 0.92, 0.9)
	white_line.roughness = 0.6

	var yellow_line := StandardMaterial3D.new()
	yellow_line.albedo_color = Color(0.95, 0.72, 0.08)
	yellow_line.roughness = 0.55

	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.68, 0.67, 0.64)
	curb_mat.roughness = 0.88

	for z_pos in range(-240, 241, 14):
		_add_box_visual(Vector3(0.0, 0.035, float(z_pos)), Vector3(0.24, 0.02, 5.5), yellow_line)
	_add_box_visual(Vector3(7.4, 0.035, 0.0), Vector3(0.22, 0.02, 515.0), white_line)
	_add_box_visual(Vector3(-7.4, 0.035, 0.0), Vector3(0.22, 0.02, 515.0), white_line)

	# Roadside concrete dividers / footpaths along main boulevard
	for side in [-1.0, 1.0]:
		_add_static_box(Vector3(side * 9.0, 0.14, 0.0), Vector3(1.8, 0.28, 100.0), curb_mat)
		_add_static_box(Vector3(side * 9.0, 0.14, 195.0), Vector3(1.8, 0.28, 110.0), curb_mat)
		_add_static_box(Vector3(side * 9.0, 0.14, -195.0), Vector3(1.8, 0.28, 110.0), curb_mat)

	# Realistic Trees, Buildings & Streetlights
	_populate_city_and_nature()


func _add_road_strip(pos: Vector3, sz: Vector3, mat: Material) -> void:
	_add_box_visual(pos, sz, mat)


func _add_box_visual(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


func _add_static_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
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


func _populate_city_and_nature() -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.28, 0.19, 0.12)
	trunk_mat.roughness = 0.92

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.14, 0.34, 0.12)
	leaf_mat.roughness = 0.85

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.35, 0.37, 0.4)
	pole_mat.metallic = 0.75
	pole_mat.roughness = 0.35

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.95, 0.8)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.9, 0.65)
	lamp_mat.emission_energy_multiplier = 1.6

	var building_palette := [
		Color(0.84, 0.79, 0.72),
		Color(0.76, 0.64, 0.54),
		Color(0.68, 0.72, 0.75),
		Color(0.86, 0.72, 0.58)
	]
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.16, 0.24)
	glass_mat.metallic = 0.8
	glass_mat.roughness = 0.12

	# Roadside trees + streetlights
	for i in range(-9, 10):
		var z := float(i) * 26.0
		if abs(z - 120.0) < 16.0 or abs(z + 120.0) < 16.0:
			continue
		for side in [-1.0, 1.0]:
			# Streetlight
			var px: float = side * 9.2
			var pole := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.08
			pc.bottom_radius = 0.13
			pc.height = 6.5
			pole.mesh = pc
			pole.material_override = pole_mat
			pole.position = Vector3(px, 3.25, z)
			add_child(pole)
			_add_box_visual(Vector3(px - side * 0.9, 6.4, z), Vector3(1.8, 0.15, 0.35), lamp_mat)

			# Tree behind sidewalk
			_spawn_tree(Vector3(side * 14.5, 0.0, z + 9.0), trunk_mat, leaf_mat)

	# Roadside Indian shops & apartments
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(-6, 7):
		var z := float(i) * 38.0
		if abs(z - 120.0) < 24.0 or abs(z + 120.0) < 24.0:
			continue
		for side in [-1.0, 1.0]:
			var w := rng.randf_range(10.0, 16.0)
			var h := rng.randf_range(7.0, 22.0)
			var d := rng.randf_range(12.0, 20.0)
			var b_mat := StandardMaterial3D.new()
			b_mat.albedo_color = building_palette[rng.randi() % building_palette.size()]
			b_mat.roughness = 0.85
			var bx: float = side * (24.0 + w * 0.5)
			_add_static_box(Vector3(bx, h * 0.5, z), Vector3(w, h, d), b_mat)
			# Window band
			_add_box_visual(Vector3(bx - side * (w * 0.5 + 0.06), h * 0.55, z), Vector3(0.12, h * 0.55, d * 0.72), glass_mat)

	# Distant green hills around the perimeter
	var hill_mat := StandardMaterial3D.new()
	hill_mat.albedo_color = Color(0.18, 0.27, 0.16)
	hill_mat.roughness = 0.95
	for angle_i in range(18):
		var a := float(angle_i) * (TAU / 18.0)
		var dist := 295.0
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(42.0, 75.0)
		sm.height = rng.randf_range(38.0, 68.0)
		hill.mesh = sm
		hill.material_override = hill_mat
		hill.position = Vector3(cos(a) * dist, -8.0, sin(a) * dist)
		add_child(hill)


func _spawn_tree(pos: Vector3, trunk_mat: Material, leaf_mat: Material) -> void:
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18
	tm.bottom_radius = 0.28
	tm.height = 3.2
	trunk.mesh = tm
	trunk.material_override = trunk_mat
	trunk.position = pos + Vector3(0.0, 1.6, 0.0)
	add_child(trunk)

	for layer in [Vector3(0.0, 3.8, 0.0), Vector3(0.6, 4.4, 0.4), Vector3(-0.5, 4.7, -0.3)]:
		var crown := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 1.65
		cm.height = 2.6
		cm.radial_segments = 12
		cm.rings = 8
		crown.mesh = cm
		crown.material_override = leaf_mat
		crown.position = pos + layer
		add_child(crown)


func _build_vehicle() -> void:
	_car = VehicleBody3D.new()
	_car.position = _spawn_pos
	_car.mass = 1350.0
	_car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	_car.center_of_mass = Vector3(0.0, -0.35, 0.05)
	_car.linear_damp = 0.08
	_car.angular_damp = 0.28

	# Chassis collider
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.92, 1.15, 4.45)
	col.shape = shape
	col.position = Vector3(0.0, 0.82, 0.0)
	_car.add_child(col)

	# Reflection probe attached to car for real glossy metallic reflections
	var probe := ReflectionProbe.new()
	probe.size = Vector3(24.0, 12.0, 24.0)
	probe.position = Vector3(0.0, 1.6, 0.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_car.add_child(probe)

	# Auto-load custom .glb 3D car if uploaded to res://assets/models/player_vehicle.glb
	var custom_model_path := "res://assets/models/player_vehicle.glb"
	if ResourceLoader.exists(custom_model_path):
		var packed: PackedScene = load(custom_model_path)
		if packed:
			var model_inst := packed.instantiate()
			_car.add_child(model_inst)
	else:
		_build_detailed_suv_mesh(_car)

	# 4 Suspension Wheels (+Z is forward in Godot VehicleBody3D)
	var wheel_configs := [
		{"name": "FL", "pos": Vector3(0.95, 0.42, 1.42), "steer": true, "drive": true},
		{"name": "FR", "pos": Vector3(-0.95, 0.42, 1.42), "steer": true, "drive": true},
		{"name": "RL", "pos": Vector3(0.95, 0.42, -1.38), "steer": false, "drive": true},
		{"name": "RR", "pos": Vector3(-0.95, 0.42, -1.38), "steer": false, "drive": true}
	]

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.06, 0.06, 0.065)
	tire_mat.roughness = 0.88

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.78, 0.8, 0.84)
	rim_mat.metallic = 0.92
	rim_mat.roughness = 0.18

	for cfg in wheel_configs:
		var w := VehicleWheel3D.new()
		w.name = cfg["name"]
		w.position = cfg["pos"]
		w.use_as_steering = cfg["steer"]
		w.use_as_traction = cfg["drive"]
		w.wheel_radius = 0.42
		w.wheel_rest_length = 0.22
		w.wheel_friction_slip = 3.2
		w.suspension_travel = 0.28
		w.suspension_stiffness = 48.0
		w.suspension_max_force = 9500.0
		w.damping_compression = 0.45
		w.damping_relaxation = 0.65
		w.wheel_roll_influence = 0.15

		var tire := MeshInstance3D.new()
		var t_mesh := CylinderMesh.new()
		t_mesh.top_radius = 0.42
		t_mesh.bottom_radius = 0.42
		t_mesh.height = 0.28
		t_mesh.radial_segments = 24
		tire.mesh = t_mesh
		tire.material_override = tire_mat
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		w.add_child(tire)

		var rim := MeshInstance3D.new()
		var r_mesh := CylinderMesh.new()
		r_mesh.top_radius = 0.26
		r_mesh.bottom_radius = 0.26
		r_mesh.height = 0.30
		r_mesh.radial_segments = 16
		rim.mesh = r_mesh
		rim.material_override = rim_mat
		rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		w.add_child(rim)

		_car.add_child(w)
		_wheels.append(w)
		if not cfg["steer"]:
			_rear_wheels.append(w)

	add_child(_car)


func _build_detailed_suv_mesh(parent: Node3D) -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = PAINT_COLORS[0]["color"]
	_body_mat.metallic = 0.85
	_body_mat.roughness = 0.16
	_body_mat.clearcoat_enabled = true
	_body_mat.clearcoat = 1.0
	_body_mat.clearcoat_roughness = 0.06

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.07, 0.07, 0.08)
	trim_mat.roughness = 0.72

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.88, 0.9, 0.94)
	chrome_mat.metallic = 0.96
	chrome_mat.roughness = 0.1

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.04, 0.07, 0.1)
	glass_mat.metallic = 0.7
	glass_mat.roughness = 0.08

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.98, 0.9)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.96, 0.84)
	head_mat.emission_energy_multiplier = 2.8

	_brake_mat = StandardMaterial3D.new()
	_brake_mat.albedo_color = Color(0.65, 0.02, 0.02)
	_brake_mat.emission_enabled = true
	_brake_mat.emission = Color(1.0, 0.04, 0.04)
	_brake_mat.emission_energy_multiplier = 0.8

	# Lower body, hood, muscular cabin & roof rails
	_add_car_part(parent, Vector3(0.0, 0.74, 0.0), Vector3(1.94, 0.68, 4.45), _body_mat)
	_add_car_part(parent, Vector3(0.0, 1.38, -0.42), Vector3(1.78, 0.66, 2.55), _body_mat)
	_add_car_part(parent, Vector3(0.0, 1.09, 1.32), Vector3(1.82, 0.14, 1.35), _body_mat)

	# Front & rear matte bumpers + side cladding
	_add_car_part(parent, Vector3(0.0, 0.44, 2.24), Vector3(1.98, 0.34, 0.24), trim_mat)
	_add_car_part(parent, Vector3(0.0, 0.44, -2.24), Vector3(1.98, 0.34, 0.24), trim_mat)
	_add_car_part(parent, Vector3(0.98, 0.42, 0.0), Vector3(0.08, 0.2, 2.2), trim_mat)
	_add_car_part(parent, Vector3(-0.98, 0.42, 0.0), Vector3(0.08, 0.2, 2.2), trim_mat)

	# Tinted windshields & side glass
	_add_car_part(parent, Vector3(0.0, 1.36, 0.88), Vector3(1.64, 0.54, 0.12), glass_mat, Vector3(-22.0, 0.0, 0.0))
	_add_car_part(parent, Vector3(0.0, 1.38, -1.7), Vector3(1.62, 0.52, 0.1), glass_mat, Vector3(8.0, 0.0, 0.0))
	_add_car_part(parent, Vector3(0.9, 1.38, -0.42), Vector3(0.04, 0.48, 2.2), glass_mat)
	_add_car_part(parent, Vector3(-0.9, 1.38, -0.42), Vector3(0.04, 0.48, 2.2), glass_mat)

	# Vertical chrome front grille slats
	for gx in [-0.42, -0.25, -0.08, 0.08, 0.25, 0.42]:
		_add_car_part(parent, Vector3(gx, 0.84, 2.24), Vector3(0.06, 0.36, 0.06), chrome_mat)

	# LED Headlights + Vertical Rear Taillights
	_add_car_part(parent, Vector3(0.7, 0.86, 2.24), Vector3(0.36, 0.2, 0.06), head_mat)
	_add_car_part(parent, Vector3(-0.7, 0.86, 2.24), Vector3(0.36, 0.2, 0.06), head_mat)
	_add_car_part(parent, Vector3(0.8, 1.08, -2.24), Vector3(0.18, 0.62, 0.06), _brake_mat)
	_add_car_part(parent, Vector3(-0.8, 1.08, -2.24), Vector3(0.18, 0.62, 0.06), _brake_mat)

	# Roof rails
	_add_car_part(parent, Vector3(0.76, 1.76, -0.45), Vector3(0.08, 0.08, 2.2), chrome_mat)
	_add_car_part(parent, Vector3(-0.76, 1.76, -0.45), Vector3(0.08, 0.08, 2.2), chrome_mat)


func _add_car_part(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot_deg
	parent.add_child(m)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.far = 450.0
	_cam.position = Vector3(0.0, 3.6, -7.5)
	add_child(_cam)
	_cam.make_current()


func _setup_checkpoint() -> void:
	_checkpoint_node = Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.95, 0.45, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.1, 1.0, 0.45)
	mat.emission_energy_multiplier = 2.0

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.2
	cyl.bottom_radius = 3.2
	cyl.height = 18.0
	beam.mesh = cyl
	beam.material_override = mat
	beam.position = Vector3(0.0, 9.0, 0.0)
	_checkpoint_node.add_child(beam)
	_checkpoint_node.position = _checkpoint_pos
	add_child(_checkpoint_node)


func _move_next_checkpoint() -> void:
	var spots := [
		Vector3(0.0, 0.0, 120.0),
		Vector3(175.0, 0.0, 120.0),
		Vector3(175.0, 0.0, -120.0),
		Vector3(0.0, 0.0, -120.0),
		Vector3(-175.0, 0.0, -120.0),
		Vector3(-175.0, 0.0, 120.0)
	]
	_checkpoint_pos = spots[_deliveries % spots.size()]
	_checkpoint_node.position = _checkpoint_pos


func _build_mobile_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)

	# Top bar: Speed + Cash + Deliveries + Quick buttons
	var top_bar := HBoxContainer.new()
	top_bar.position = Vector2(20, 16)
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	_stats_label = _make_hud_pill("Rs. 500  |  Deliveries: 0  |  FPS: 60")
	top_bar.add_child(_stats_label)

	_cam_btn = _make_action_btn("CAM: CHASE")
	_cam_btn.pressed.connect(_cycle_camera)
	top_bar.add_child(_cam_btn)

	_paint_btn = _make_action_btn("PAINT: BLACK")
	_paint_btn.pressed.connect(_cycle_paint)
	top_bar.add_child(_paint_btn)

	var reset_btn := _make_action_btn("RESET")
	reset_btn.pressed.connect(_reset_car)
	top_bar.add_child(reset_btn)

	# Center Speedometer (bottom-center)
	_speed_label = _make_hud_pill("0 KM/H")
	_speed_label.add_theme_font_size_override("font_size", 28)
	_speed_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_speed_label.offset_left = -95
	_speed_label.offset_right = 95
	_speed_label.offset_top = -76
	_speed_label.offset_bottom = -20
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_speed_label)

	# Roast Toast Banner (top-center)
	_roast_panel = PanelContainer.new()
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.05, 0.07, 0.1, 0.82)
	rp_style.border_color = Color(0.95, 0.72, 0.12, 0.9)
	rp_style.set_border_width_all(2)
	rp_style.set_corner_radius_all(12)
	rp_style.content_margin_left = 18
	rp_style.content_margin_right = 18
	rp_style.content_margin_top = 10
	rp_style.content_margin_bottom = 10
	_roast_panel.add_theme_stylebox_override("panel", rp_style)
	_roast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_roast_panel.offset_left = -300
	_roast_panel.offset_right = 300
	_roast_panel.offset_top = 74
	_roast_panel.offset_bottom = 126
	_roast_label = Label.new()
	_roast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roast_label.add_theme_font_size_override("font_size", 18)
	_roast_panel.add_child(_roast_label)
	root.add_child(_roast_panel)

	# Multi-touch Driving Pads (Left: Steer, Right: Brake + Gas + Drift)
	_touch_controls["left"] = _make_touch_pad(root, "<", Control.PRESET_BOTTOM_LEFT, Vector2(26, -155), Vector2(120, 120), Color(0.1, 0.12, 0.16, 0.72))
	_touch_controls["right"] = _make_touch_pad(root, ">", Control.PRESET_BOTTOM_LEFT, Vector2(166, -155), Vector2(120, 120), Color(0.1, 0.12, 0.16, 0.72))
	_touch_controls["gas"] = _make_touch_pad(root, "GAS", Control.PRESET_BOTTOM_RIGHT, Vector2(-146, -185), Vector2(120, 150), Color(0.06, 0.45, 0.22, 0.78))
	_touch_controls["brake"] = _make_touch_pad(root, "BRK", Control.PRESET_BOTTOM_RIGHT, Vector2(-286, -145), Vector2(120, 110), Color(0.55, 0.1, 0.1, 0.78))
	_touch_controls["drift"] = _make_touch_pad(root, "DRIFT", Control.PRESET_BOTTOM_RIGHT, Vector2(-286, -245), Vector2(120, 82), Color(0.75, 0.48, 0.05, 0.78))


func _make_hud_pill(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.1, 0.72)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	lbl.add_theme_stylebox_override("normal", style)
	return lbl


func _make_action_btn(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 16)
	btn.custom_minimum_size = Vector2(105, 42)
	return btn


func _make_touch_pad(parent: Control, label_txt: String, preset: Control.LayoutPreset, pos_offset: Vector2, pad_size: Vector2, bg: Color) -> PanelContainer:
	var pad := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(1.0, 1.0, 1.0, 0.35)
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	pad.add_theme_stylebox_override("panel", st)
	pad.set_anchors_preset(preset)
	pad.offset_left = pos_offset.x
	pad.offset_top = pos_offset.y
	pad.offset_right = pos_offset.x + pad_size.x
	pad.offset_bottom = pos_offset.y + pad_size.y
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	pad.add_child(lbl)
	parent.add_child(pad)
	return pad


func _input(event: InputEvent) -> void:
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


func _find_touch_pad(pt: Vector2) -> String:
	for action_name in _touch_controls.keys():
		var ctrl: Control = _touch_controls[action_name]
		if ctrl.get_global_rect().has_point(pt):
			return action_name
	return ""


func _is_held(action_name: String) -> bool:
	if _active_touches.values().has(action_name):
		return true
	match action_name:
		"left": return Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		"right": return Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		"gas": return Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
		"brake": return Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		"drift": return Input.is_key_pressed(KEY_SPACE)
	return false


func _physics_process(delta: float) -> void:
	if not _car:
		return

	var forward_dir := _car.global_transform.basis.z
	var forward_speed := _car.linear_velocity.dot(forward_dir)
	var speed_kmh := absf(forward_speed) * 3.6

	# Steering (speed-sensitive for smooth realistic highway control)
	var steer_input := (1.0 if _is_held("left") else 0.0) - (1.0 if _is_held("right") else 0.0)
	var speed_factor := clampf(1.0 - (speed_kmh / 210.0), 0.35, 1.0)
	_car.steering = move_toward(_car.steering, steer_input * MAX_STEER * speed_factor, delta * 3.2)

	# Throttle, Brake & Reverse
	var gas_held := _is_held("gas")
	var brake_held := _is_held("brake")
	var drift_held := _is_held("drift")

	var target_force := 0.0
	var target_brake := 0.0

	if gas_held and speed_kmh < TOP_SPEED_KMH:
		target_force = ENGINE_POWER
	elif brake_held:
		if forward_speed > 2.0:
			target_brake = BRAKE_FORCE
		else:
			target_force = -REVERSE_POWER

	# Drift handbrake lowers rear tire grip
	for rw in _rear_wheels:
		rw.wheel_friction_slip = 1.15 if drift_held else 3.2
	if drift_held:
		target_brake = maxf(target_brake, 14.0)

	_car.engine_force = target_force
	_car.brake = target_brake

	if _brake_mat:
		_brake_mat.emission_energy_multiplier = 3.8 if (brake_held or drift_held) else 0.8

	# Dynamic chase / hood / far camera
	_update_camera(delta, speed_kmh)

	# Check delivery checkpoint arrival
	if _car.global_position.distance_to(_checkpoint_pos) < 8.5:
		_deliveries += 1
		_cash += 250
		_move_next_checkpoint()
		_show_roast("Delivery Complete! +Rs. 250! Agla checkpoint ready hai!")

	# Trigger fun meme roasts on high speed or drifting
	_roast_cooldown = maxf(0.0, _roast_cooldown - delta)
	if _roast_cooldown <= 0.0 and (speed_kmh > 115.0 or (drift_held and speed_kmh > 45.0)):
		_show_roast(ROASTS[randi() % ROASTS.size()])
		_roast_cooldown = 9.0

	if _roast_timer > 0.0:
		_roast_timer -= delta
		if _roast_timer <= 0.0:
			_roast_panel.visible = false

	# Update HUD text
	_speed_label.text = "%d KM/H" % int(round(speed_kmh))
	_stats_label.text = "Rs. %d  |  Deliveries: %d  |  FPS: %d" % [_cash, _deliveries, Engine.get_frames_per_second()]


func _update_camera(delta: float, speed_kmh: float) -> void:
	var basis := _car.global_transform.basis
	var target_pos: Vector3
	var look_target: Vector3

	match _cam_mode:
		0: # Chase
			target_pos = _car.global_position - basis.z * 7.6 + Vector3(0.0, 3.1, 0.0)
			look_target = _car.global_position + basis.z * 6.0 + Vector3(0.0, 1.3, 0.0)
		1: # Hood
			target_pos = _car.global_position + basis.z * 0.6 + basis.y * 1.68
			look_target = _car.global_position + basis.z * 18.0 + basis.y * 1.4
		_: # Far cinematic
			target_pos = _car.global_position - basis.z * 11.5 + Vector3(0.0, 4.8, 0.0)
			look_target = _car.global_position + basis.z * 4.0 + Vector3(0.0, 1.2, 0.0)

	var lerp_spd := 18.0 if _cam_mode == 1 else 7.5
	_cam.global_position = _cam.global_position.lerp(target_pos, clampf(delta * lerp_spd, 0.0, 1.0))
	_cam.look_at(look_target, Vector3.UP)
	_cam.fov = lerpf(_cam.fov, clampf(66.0 + speed_kmh * 0.1, 66.0, 82.0), delta * 4.0)


func _cycle_camera() -> void:
	_cam_mode = (_cam_mode + 1) % 3
	var names := ["CHASE", "HOOD", "FAR"]
	_cam_btn.text = "CAM: " + names[_cam_mode]


func _cycle_paint() -> void:
	_paint_idx = (_paint_idx + 1) % PAINT_COLORS.size()
	var item = PAINT_COLORS[_paint_idx]
	_paint_btn.text = "PAINT: " + item["name"]
	if _body_mat:
		_body_mat.albedo_color = item["color"]


func _reset_car() -> void:
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.global_position = _spawn_pos
	_car.rotation = Vector3.ZERO


func _show_roast(msg: String) -> void:
	_roast_label.text = msg
	_roast_panel.visible = true
	_roast_timer = 4.5
