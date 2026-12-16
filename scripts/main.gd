extends Node3D
## DESI BATTLE by XENO — offline 3D battle royale prototype (Godot 4.x).
## Everything (lobby, Bangladesh village map, characters, bots, HUD) is built
## from code with primitive/procedural original assets, so there are no broken
## scene references and no copyrighted assets. 1 player + 19 AI bots, TPS.

const MinimapScript := preload("res://scripts/minimap.gd")
const JoystickScript := preload("res://scripts/joystick.gd")

const ARENA_HALF := 75.0
const BOT_COUNT := 19
const GRAVITY := 22.0

const CHARACTERS := [
	{"name": "RAFI", "shirt": Color(0.1, 0.55, 0.25), "pants": Color(0.12, 0.12, 0.2), "skin": Color(0.62, 0.42, 0.28), "hair": Color(0.05, 0.05, 0.05)},
	{"name": "NILA", "shirt": Color(0.75, 0.15, 0.35), "pants": Color(0.2, 0.1, 0.35), "skin": Color(0.72, 0.5, 0.34), "hair": Color(0.08, 0.04, 0.02)},
	{"name": "TANVIR", "shirt": Color(0.1, 0.3, 0.75), "pants": Color(0.25, 0.2, 0.12), "skin": Color(0.55, 0.36, 0.24), "hair": Color(0.02, 0.02, 0.02)},
]
const BOT_NAMES := ["Arif", "Sumon", "Rasel", "Mamun", "Shakib", "Naim", "Fahim", "Rakib", "Imran", "Sabbir", "Hasan", "Mehedi", "Rubel", "Jahid", "Tareq", "Biplob", "Kamal", "Roni", "Sagor"]
const OUTFIT_COLORS := [Color(0.1, 0.55, 0.25), Color(0.85, 0.45, 0.05), Color(0.55, 0.1, 0.65), Color(0.05, 0.6, 0.65), Color(0.8, 0.1, 0.1)]
const WEAPONS := [
	{"name": "Desi Rifle", "damage": 16.0, "rate": 0.14, "mag": 30, "range": 110.0, "pellets": 1, "spread": 0.012, "zoom": 46.0},
	{"name": "Gram Shotgun", "damage": 11.0, "rate": 0.85, "mag": 6, "range": 36.0, "pellets": 7, "spread": 0.055, "zoom": 50.0},
	{"name": "Para SMG", "damage": 10.0, "rate": 0.07, "mag": 40, "range": 70.0, "pellets": 1, "spread": 0.03, "zoom": 48.0},
	{"name": "Nodi Pistol", "damage": 22.0, "rate": 0.32, "mag": 12, "range": 80.0, "pellets": 1, "spread": 0.008, "zoom": 44.0},
	{"name": "Haor Sniper", "damage": 72.0, "rate": 1.5, "mag": 5, "range": 220.0, "pellets": 1, "spread": 0.001, "zoom": 24.0},
]

var rng := RandomNumberGenerator.new()
var state := "lobby" # lobby | waiting | plane | playing | ended
var selected_char := 0
var outfit_idx := 0
var player_name := "XENO Player"
var coins := 1250
var diamonds := 25
var quality_low := false
var quality_level := 1 # 0 Low, 1 Medium, 2 High
var sensitivity := 1.0
var environment: Environment
var water_mats: Array = []
var smoothed_input := Vector2.ZERO
var cam_yaw_target := 0.0
var cam_pitch_target := -0.18
var recoil := 0.0
var land_dip := 0.0
var was_on_floor := true
var fall_speed := 0.0

var world: Node3D
var lobby_char: Node3D
var lobby_parts := {}
var lobby_yaw := 0.4
var emote_timer := 0.0
var camera: Camera3D
var sun: DirectionalLight3D

var player: CharacterBody3D
var player_parts := {}
var player_hp := 100.0
var player_armor := 0.0
var cam_yaw := 0.0
var cam_pitch := -0.18
var aiming := false
var crouching := false
var weapon_idx := 0
var ammo_in_mag := [30, 6, 40, 12, 5]
var sprinting := false
var stamina := 100.0
var grenades := 2
var desi_walls := 3
var dropping := false
var drop_speed := 7.0
var parachute: Node3D
var projectiles: Array = []
var effects: Array = []
var deployed_walls: Array = []
var step_timer := 0.0
var audio_players: Array = []
var audio_idx := 0
var sfx := {}
var reserve_ammo := 90
var fire_cooldown := 0.0
var reload_timer := 0.0
var kills := 0
var walk_phase := 0.0
var firing_held := false

var bots: Array = [] # dicts: node, parts, hp, alive, target, shoot_cd, name, phase, speed
var loot: Array = [] # dicts: node, kind, amount
var obstacles: Array = [] # Rect2 in XZ for bot avoidance
var tracers: Array = []
var zone_center := Vector3.ZERO
var zone_radius := 105.0
var zone_target_radius := 105.0
var zone_timer := 0.0
var match_time := 0.0
var feed_lines: Array = []

var ui: CanvasLayer
var lobby_ui: Control
var hud: Control
var info_panel: PanelContainer
var info_label: Label
var name_edit: LineEdit
var hp_bar: ProgressBar
var armor_bar: ProgressBar
var ammo_label: Label
var alive_label: Label
var feed_label: Label
var zone_label: Label
var crosshair: Label
var hitmarker: Label
var hitmarker_timer := 0.0
var minimap: Control
var joystick: Control
var end_panel: PanelContainer
var end_label: Label
var lobby_status: Label
var kill_banner: Label
var hit_dir_label: Label
var hit_dir_timer := 0.0
var status_label: Label
var phase_label: Label
var jump_btn: Button
var skip_btn: Button
var phase_timer := 0.0
var plane: Node3D
var plane_props: Array = []
var plane_t := 0.0
var plane_dir := Vector3(1, 0, 0.35).normalized()
var player_in_plane := false
var island_center := Vector3(0, 18.5, 122)

func _ready() -> void:
	rng.randomize()
	_setup_environment()
	_build_world()
	_build_ui()
	_enter_lobby()

func _setup_environment() -> void:
	Engine.max_fps = 60
	var we := WorldEnvironment.new()
	var env := Environment.new()
	environment = env
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.45, 0.85)
	sky_mat.sky_horizon_color = Color(0.72, 0.86, 0.95)
	sky_mat.ground_bottom_color = Color(0.2, 0.35, 0.18)
	sky_mat.ground_horizon_color = Color(0.65, 0.78, 0.72)
	sky_mat.sun_angle_max = 24.0
	sky_mat.sun_curve = 0.09
	sky_mat.energy_multiplier = 1.25
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.08
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.tonemap_white = 1.15
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.75, 0.82, 0.9)
	env.ambient_light_energy = 0.85
	env.ambient_light_sky_contribution = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.84, 0.94)
	env.fog_light_energy = 0.9
	env.fog_sun_scatter = 0.35
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.75
	env.glow_bloom = 0.08
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.14
	env.volumetric_fog_enabled = false
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.25
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.8
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 360.0
	_setup_audio()
	_apply_quality()
	add_child(camera)

func _make_tone(freq: float, dur: float, noise_amt: float, vol: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 22050
	var frames := int(22050.0 * dur)
	var data := PackedByteArray()
	data.resize(frames)
	for i in range(frames):
		var t := float(i) / 22050.0
		var env := exp(-t * (18.0 if noise_amt > 0.5 else 7.0))
		var v := sin(TAU * freq * t) * (1.0 - noise_amt) + rng.randf_range(-1.0, 1.0) * noise_amt
		data[i] = int(clampf(128.0 + v * env * vol * 110.0, 0.0, 255.0))
	stream.data = data
	return stream

func _setup_audio() -> void:
	sfx["shot"] = _make_tone(140.0, 0.16, 0.9, 0.9)
	sfx["sniper"] = _make_tone(80.0, 0.35, 0.95, 1.0)
	sfx["hit"] = _make_tone(880.0, 0.09, 0.1, 0.55)
	sfx["kill"] = _make_tone(660.0, 0.28, 0.05, 0.7)
	sfx["boom"] = _make_tone(55.0, 0.55, 1.0, 1.0)
	sfx["step"] = _make_tone(95.0, 0.07, 0.65, 0.28)
	sfx["pickup"] = _make_tone(990.0, 0.14, 0.05, 0.5)
	sfx["wall"] = _make_tone(220.0, 0.18, 0.35, 0.65)
	for i in range(8):
		var ap := AudioStreamPlayer.new()
		ap.bus = "Master"
		add_child(ap)
		audio_players.append(ap)

func _play_sfx(kind: String, vol_db := -6.0) -> void:
	if not sfx.has(kind) or audio_players.is_empty():
		return
	var ap: AudioStreamPlayer = audio_players[audio_idx % audio_players.size()]
	audio_idx += 1
	ap.stream = sfx[kind]
	ap.volume_db = vol_db
	ap.pitch_scale = rng.randf_range(0.94, 1.06)
	ap.play()

func mat(c: Color, roughness := 0.88, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.45
	return m

func _varied(c: Color, seed_pos: Vector3) -> Color:
	# Cheap per-object colour variation so flat primitives look less uniform.
	var h := fposmod(sin(seed_pos.x * 12.9898 + seed_pos.z * 78.233 + seed_pos.y * 3.7) * 43758.5453, 1.0)
	var f := 0.92 + h * 0.16
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * (2.0 - f) * 0.5 + c.g * 0.5, 0, 1), clampf(c.b * f, 0, 1), c.a)

func _noise_texture(base: Color, accent: Color, freq: float, scale_uv: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 4
	var grad := Gradient.new()
	grad.set_color(0, base.darkened(0.18))
	grad.set_color(1, accent)
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(scale_uv, scale_uv, scale_uv)
	m.roughness = 0.96
	return m

func _water_material() -> StandardMaterial3D:
	var m := _noise_texture(Color(0.08, 0.34, 0.62), Color(0.35, 0.72, 0.92), 0.055, 6.0)
	m.albedo_color = Color(1, 1, 1, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.16
	m.metallic = 0.55
	m.metallic_specular = 0.9
	water_mats.append(m)
	return m

func capsule(parent: Node3D, pos: Vector3, radius: float, height: float, c: Color, rough := 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 8
	mesh.material = mat(_varied(c, pos), rough)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat(_varied(c, pos), 0.62 if c == Color(0.55, 0.58, 0.62) else 0.9, 0.35 if c == Color(0.55, 0.58, 0.62) else 0.0)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		body.position = pos
		parent.add_child(body)
		obstacles.append(Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z))
	return mi

func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, c: Color, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.material = mat(_varied(c, pos), 0.92)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func sphere(parent: Node3D, pos: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 18
	mesh.rings = 12
	mesh.material = mat(_varied(c, pos), 0.82)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_world() -> void:
	world = Node3D.new()
	add_child(world)
	# Ground + collision
	var ground := box(world, Vector3(0, -0.5, 0), Vector3(ARENA_HALF * 2 + 40, 1, ARENA_HALF * 2 + 40), Color(0.32, 0.58, 0.25), true)
	ground.mesh.material = _noise_texture(Color(0.24, 0.5, 0.2), Color(0.48, 0.72, 0.3), 0.035, 26.0)
	obstacles.clear() # ground is not an obstacle for bots
	# Paddy fields (checker of greens/yellow)
	for i in range(5):
		for j in range(3):
			var c := Color(0.45, 0.72, 0.2) if (i + j) % 2 == 0 else Color(0.72, 0.78, 0.3)
			var paddy := box(world, Vector3(-62 + i * 13, 0.03, 42 + j * 10), Vector3(10.4, 0.06, 8.4), c)
			paddy.mesh.material = _noise_texture(c.darkened(0.12), c.lightened(0.16), 0.09, 5.0)
			for row in range(4): # crop rows
				box(world, Vector3(-62 + i * 13, 0.1, 39.4 + j * 10 + row * 1.9), Vector3(9.6, 0.09, 0.35), c.lightened(0.22))
	# Village roads (cross)
	var road1 := box(world, Vector3(0, 0.04, 0), Vector3(ARENA_HALF * 2, 0.08, 5), Color(0.45, 0.36, 0.25))
	road1.mesh.material = _noise_texture(Color(0.4, 0.31, 0.21), Color(0.58, 0.47, 0.33), 0.07, 18.0)
	var road2 := box(world, Vector3(0, 0.045, 0), Vector3(5, 0.08, ARENA_HALF * 2), Color(0.48, 0.38, 0.27))
	road2.mesh.material = road1.mesh.material
	box(world, Vector3(-34, 0.035, 0), Vector3(3.6, 0.07, ARENA_HALF * 2), Color(0.5, 0.4, 0.28))
	box(world, Vector3(0, 0.035, -34), Vector3(ARENA_HALF * 2, 0.07, 3.6), Color(0.5, 0.4, 0.28))
	var diag := box(world, Vector3(-20, 0.03, 28), Vector3(80, 0.06, 3.2), Color(0.47, 0.37, 0.26))
	diag.rotation.y = 0.5
	# River + pond + bridge
	var river := box(world, Vector3(48, 0.05, 0), Vector3(7, 0.1, ARENA_HALF * 2), Color(0.15, 0.45, 0.75))
	river.mesh.material = _water_material()
	var pond := cyl(world, Vector3(-50, 0.06, -46), 11.0, 0.12, Color(0.18, 0.5, 0.78))
	pond.mesh.material = _water_material()
	for i in range(10): # lily pads
		cyl(world, Vector3(-50 + rng.randf_range(-8, 8), 0.15, -46 + rng.randf_range(-8, 8)), rng.randf_range(0.5, 0.95), 0.05, Color(0.2, 0.58, 0.28))
	box(world, Vector3(48, 0.35, 0), Vector3(9, 0.35, 4.5), Color(0.5, 0.35, 0.2), true)
	# Houses: walls + tin roof (prism approximated by rotated box pair)
	var house_spots := [Vector2(-18, -16), Vector2(-30, 8), Vector2(-12, 20), Vector2(14, -22), Vector2(24, 14), Vector2(-52, -8), Vector2(12, 34), Vector2(-24, -44), Vector2(62, -36), Vector2(63, 30), Vector2(-62, 26), Vector2(24, -54), Vector2(-58, -52), Vector2(-44, 48), Vector2(34, 52), Vector2(64, 58), Vector2(-66, 62), Vector2(18, -12), Vector2(-16, -58), Vector2(58, -62)]
	var wall_colors := [Color(0.85, 0.75, 0.55), Color(0.75, 0.6, 0.45), Color(0.65, 0.75, 0.7), Color(0.85, 0.65, 0.6)]
	for i in range(house_spots.size()):
		_make_house(house_spots[i], wall_colors[i % wall_colors.size()], i)
	# Market stalls near centre
	for i in range(6):
		var a := float(i) / 6.0 * TAU
		var p := Vector3(cos(a) * 11.0, 0, sin(a) * 11.0)
		box(world, p + Vector3(0, 0.6, 0), Vector3(2.6, 1.2, 1.6), Color(0.6, 0.42, 0.25), true)
		var canopy := box(world, p + Vector3(0, 2.1, 0), Vector3(3.2, 0.12, 2.4), Color(0.85, 0.3, 0.2) if i % 2 == 0 else Color(0.15, 0.55, 0.35))
		canopy.rotation.y = -a
	# Bamboo + trees
	for i in range(130):
		var p := Vector3(rng.randf_range(-ARENA_HALF, ARENA_HALF), 0, rng.randf_range(-ARENA_HALF, ARENA_HALF))
		if absf(p.x) < 5.0 or absf(p.z) < 5.0 or absf(p.x - 48.0) < 6.0:
			continue
		if i % 3 == 0: # bamboo cluster with leaf tufts
			for k in range(4):
				var bp := p + Vector3(rng.randf_range(-0.6, 0.6), 2.8, rng.randf_range(-0.6, 0.6))
				cyl(world, bp, 0.1, 5.6, Color(0.35, 0.65, 0.3), 0.05)
				var tuft := sphere(world, bp + Vector3(0, 2.9, 0), 0.75, Color(0.24, 0.6, 0.26))
				tuft.scale = Vector3(1.3, 0.55, 1.3)
		else: # layered tree canopy
			cyl(world, p + Vector3(0, 1.5, 0), 0.34, 3.0, Color(0.4, 0.28, 0.16), 0.2)
			var base_r := rng.randf_range(1.5, 2.1)
			var greens := [Color(0.13, 0.42, 0.17), Color(0.18, 0.52, 0.2), Color(0.26, 0.62, 0.24)]
			for layer in range(3):
				var can := sphere(world, p + Vector3(rng.randf_range(-0.4, 0.4), 3.3 + layer * 0.85, rng.randf_range(-0.4, 0.4)), base_r * (1.0 - layer * 0.22), greens[layer])
				can.scale.y = 0.78
	# Haystacks + crates (cover)
	for i in range(42):
		var p := Vector3(rng.randf_range(-68, 68), 0, rng.randf_range(-68, 68))
		if i % 2 == 0:
			cyl(world, p + Vector3(0, 0.9, 0), 1.3, 1.8, Color(0.82, 0.68, 0.3))
		else:
			box(world, p + Vector3(0, 0.7, 0), Vector3(1.4, 1.4, 1.4), Color(0.55, 0.4, 0.24), true)
	# Brick walls, crate stacks and sandbag cover (combat cover)
	for i in range(18):
		var wp := Vector3(rng.randf_range(-66, 66), 0, rng.randf_range(-66, 66))
		if absf(wp.x) < 6.0 or absf(wp.z) < 6.0:
			continue
		if i % 3 == 0:
			var wall := box(world, wp + Vector3(0, 0.75, 0), Vector3(4.2, 1.5, 0.45), Color(0.62, 0.32, 0.24), true)
			wall.rotation.y = rng.randf_range(0, PI)
		elif i % 3 == 1:
			box(world, wp + Vector3(0, 0.65, 0), Vector3(1.3, 1.3, 1.3), Color(0.5, 0.38, 0.22), true)
			box(world, wp + Vector3(0.2, 1.85, 0), Vector3(1.1, 1.1, 1.1), Color(0.58, 0.44, 0.26), true)
		else:
			box(world, wp + Vector3(0, 0.45, 0), Vector3(2.8, 0.9, 0.9), Color(0.55, 0.52, 0.38), true)
	_make_watchtower(Vector3(-8, 0, -28))
	_make_watchtower(Vector3(30, 0, 38))
	# School / union office landmark (bigger two-storey block)
	box(world, Vector3(-38, 2.6, -24), Vector3(15, 5.2, 8), Color(0.82, 0.78, 0.68), true)
	box(world, Vector3(-38, 5.5, -24), Vector3(16, 0.5, 9), Color(0.2, 0.45, 0.35))
	for i in range(5):
		box(world, Vector3(-44 + i * 3.0, 3.4, -19.95), Vector3(1.5, 1.6, 0.08), Color(0.14, 0.28, 0.4))
	# Boundary fence posts
	for i in range(-7, 8):
		cyl(world, Vector3(i * 10, 0.8, -ARENA_HALF), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(i * 10, 0.8, ARENA_HALF), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(-ARENA_HALF, 0.8, i * 10), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(ARENA_HALF, 0.8, i * 10), 0.12, 1.6, Color(0.45, 0.32, 0.2))

func _make_house(p: Vector2, wall: Color, idx: int) -> void:
	var w := rng.randf_range(6.0, 9.0)
	var d := rng.randf_range(5.0, 7.0)
	var h := 3.2
	if idx % 2 == 0:
		# Enterable house: 4 walls with a door gap in the front wall
		box(world, Vector3(p.x, h * 0.5, p.y - d * 0.5), Vector3(w, h, 0.35), wall, true)
		box(world, Vector3(p.x - w * 0.5, h * 0.5, p.y), Vector3(0.35, h, d), wall, true)
		box(world, Vector3(p.x + w * 0.5, h * 0.5, p.y), Vector3(0.35, h, d), wall, true)
		var seg := (w - 1.4) * 0.5
		box(world, Vector3(p.x - 0.7 - seg * 0.5, h * 0.5, p.y + d * 0.5), Vector3(seg, h, 0.35), wall, true)
		box(world, Vector3(p.x + 0.7 + seg * 0.5, h * 0.5, p.y + d * 0.5), Vector3(seg, h, 0.35), wall, true)
		box(world, Vector3(p.x, 2.85, p.y + d * 0.5), Vector3(1.4, 0.7, 0.35), wall, true)
		box(world, Vector3(p.x - w * 0.25, 0.45, p.y), Vector3(1.6, 0.9, 0.9), Color(0.5, 0.36, 0.22), true) # bed/table inside
		box(world, Vector3(p.x + w * 0.28, 0.35, p.y - d * 0.2), Vector3(0.9, 0.7, 0.9), Color(0.55, 0.42, 0.25), true)
	else:
		box(world, Vector3(p.x, h * 0.5, p.y), Vector3(w, h, d), wall, true)
	# Tin roof: two slanted slabs
	for s in [-1.0, 1.0]:
		var roof := box(world, Vector3(p.x, h + 0.85, p.y + s * d * 0.24), Vector3(w + 1.0, 0.14, d * 0.62), Color(0.55, 0.58, 0.62) if idx % 2 == 0 else Color(0.65, 0.3, 0.22))
		roof.rotation.x = s * 0.62
	# Foundation, corner trim, roof ridge + gable
	box(world, Vector3(p.x, 0.22, p.y), Vector3(w + 0.5, 0.45, d + 0.5), Color(0.55, 0.5, 0.45), true)
	box(world, Vector3(p.x, h + 1.62, p.y), Vector3(w + 1.05, 0.16, 0.3), Color(0.4, 0.42, 0.46))
	for sx in [-1.0, 1.0]:
		box(world, Vector3(p.x + sx * (w * 0.5 - 0.05), h * 0.5, p.y + d * 0.5 + 0.04), Vector3(0.22, h, 0.12), wall.darkened(0.25))
		box(world, Vector3(p.x + sx * (w * 0.5 + 0.35), 1.35, p.y + d * 0.5 + 0.75), Vector3(0.16, 2.7, 0.16), Color(0.45, 0.32, 0.2)) # porch post
	var porch := box(world, Vector3(p.x, 2.78, p.y + d * 0.5 + 0.85), Vector3(w * 0.8, 0.1, 1.9), Color(0.6, 0.34, 0.24))
	porch.rotation.x = 0.18
	# Door with frame + step, windows with frames, cross bars and glassy material
	box(world, Vector3(p.x, 1.12, p.y + d * 0.5 + 0.02), Vector3(1.34, 2.34, 0.07), Color(0.92, 0.88, 0.8))
	box(world, Vector3(p.x, 1.05, p.y + d * 0.5 + 0.06), Vector3(1.1, 2.1, 0.08), Color(0.32, 0.2, 0.11))
	sphere(world, Vector3(p.x + 0.38, 1.05, p.y + d * 0.5 + 0.14), 0.06, Color(0.85, 0.7, 0.3))
	box(world, Vector3(p.x, 0.12, p.y + d * 0.5 + 0.45), Vector3(1.7, 0.24, 0.9), Color(0.6, 0.56, 0.5))
	for wx in [p.x - w * 0.28, p.x + w * 0.28]:
		box(world, Vector3(wx, 1.9, p.y + d * 0.5 + 0.02), Vector3(1.24, 1.24, 0.07), Color(0.92, 0.88, 0.8))
		var glass := box(world, Vector3(wx, 1.9, p.y + d * 0.5 + 0.06), Vector3(1.0, 1.0, 0.06), Color(0.35, 0.62, 0.82))
		glass.mesh.material = mat(Color(0.35, 0.62, 0.82), 0.12, 0.65)
		box(world, Vector3(wx, 1.9, p.y + d * 0.5 + 0.1), Vector3(0.07, 1.0, 0.04), Color(0.92, 0.88, 0.8))
		box(world, Vector3(wx, 1.9, p.y + d * 0.5 + 0.1), Vector3(1.0, 0.07, 0.04), Color(0.92, 0.88, 0.8))
		box(world, Vector3(wx, 1.22, p.y + d * 0.5 + 0.16), Vector3(1.35, 0.12, 0.3), wall.darkened(0.2)) # sill

func _make_watchtower(p: Vector3) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var leg := cyl(world, p + Vector3(sx * 1.5, 3.0, sz * 1.5), 0.16, 6.0, Color(0.42, 0.3, 0.18))
			leg.rotation.z = sx * 0.1
	box(world, p + Vector3(0, 6.1, 0), Vector3(4.2, 0.35, 4.2), Color(0.55, 0.4, 0.24), true)
	box(world, p + Vector3(0, 6.9, -2.0), Vector3(4.2, 1.1, 0.25), Color(0.6, 0.45, 0.28), true)
	box(world, p + Vector3(-2.0, 6.9, 0), Vector3(0.25, 1.1, 4.2), Color(0.6, 0.45, 0.28), true)
	box(world, p + Vector3(2.0, 6.9, 0), Vector3(0.25, 1.1, 4.2), Color(0.6, 0.45, 0.28), true)
	var roof := box(world, p + Vector3(0, 8.6, 0), Vector3(5.0, 0.18, 5.0), Color(0.65, 0.3, 0.2))
	roof.rotation.z = 0.08
	for i in range(7): # ladder rungs
		box(world, p + Vector3(0, 0.7 + i * 0.85, 2.25), Vector3(0.9, 0.09, 0.09), Color(0.45, 0.32, 0.2))

func _make_character(char_idx: int, shirt_override: Color = Color(0, 0, 0, 0)) -> Dictionary:
	# Original Free Fire-inspired stylish character: human proportions, rounded
	# capsule limbs, jacket layers, distinct hair/cap/mask per character.
	var cfg: Dictionary = CHARACTERS[char_idx % CHARACTERS.size()]
	var shirt: Color = shirt_override if shirt_override.a > 0.0 else cfg["shirt"]
	var accent := shirt.lightened(0.35)
	var dark := Color(0.09, 0.09, 0.12)
	var root := Node3D.new()
	var parts := {}
	# Legs: tapered pants capsules, knee pads, chunky sneakers
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.15, 0.98, 0)
		root.add_child(hip)
		capsule(hip, Vector3(0, -0.34, 0), 0.145, 0.72, cfg["pants"])
		capsule(hip, Vector3(0, -0.72, 0.01), 0.115, 0.5, cfg["pants"].darkened(0.15))
		var knee := sphere(hip, Vector3(0, -0.52, 0.13), 0.11, dark)
		knee.scale = Vector3(1, 1.15, 0.55)
		var shoe := sphere(hip, Vector3(0, -0.94, 0.09), 0.16, Color(0.93, 0.93, 0.95))
		shoe.scale = Vector3(0.85, 0.55, 1.65)
		box(hip, Vector3(0, -1.0, 0.09), Vector3(0.24, 0.07, 0.46), accent) # sole stripe
		parts["leg_l" if side < 0 else "leg_r"] = hip
	# Torso: rounded jacket over tee, open front panels, zipper, belt, backpack
	var torso := capsule(root, Vector3(0, 1.34, 0), 0.31, 0.86, shirt)
	torso.scale = Vector3(1.12, 1, 0.72)
	var tee := capsule(root, Vector3(0, 1.32, 0.1), 0.24, 0.78, Color(0.94, 0.94, 0.92))
	tee.scale = Vector3(0.82, 1, 0.62)
	for side in [-1.0, 1.0]: # jacket lapels
		var lapel := box(root, Vector3(side * 0.2, 1.42, 0.22), Vector3(0.2, 0.62, 0.07), shirt.darkened(0.18))
		lapel.rotation.z = side * 0.16
	box(root, Vector3(0, 1.34, 0.27), Vector3(0.045, 0.66, 0.03), Color(0.85, 0.85, 0.88)) # zipper
	var collar := cyl(root, Vector3(0, 1.72, 0), 0.2, 0.16, shirt.darkened(0.25), 0.17)
	collar.scale.z = 0.8
	cyl(root, Vector3(0, 1.0, 0), 0.3, 0.15, dark).scale = Vector3(1.08, 1, 0.74) # belt
	box(root, Vector3(0, 1.0, 0.24), Vector3(0.16, 0.11, 0.04), Color(0.9, 0.72, 0.3)) # buckle
	var pack := sphere(root, Vector3(0, 1.38, -0.3), 0.3, shirt.darkened(0.35))
	pack.scale = Vector3(0.95, 1.25, 0.62)
	box(root, Vector3(0, 1.52, -0.47), Vector3(0.34, 0.1, 0.05), accent) # backpack stripe
	# Arms: jacket sleeves, forearm skin/gloves, shoulder pads
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.4, 1.64, 0)
		root.add_child(sh)
		var pad := sphere(sh, Vector3(side * 0.03, 0.02, 0), 0.17, shirt.darkened(0.2))
		pad.scale = Vector3(1, 0.85, 1)
		capsule(sh, Vector3(0, -0.26, 0), 0.125, 0.52, shirt)
		capsule(sh, Vector3(0, -0.56, 0.01), 0.095, 0.42, cfg["skin"] if char_idx != 2 else dark)
		sphere(sh, Vector3(0, -0.8, 0.02), 0.105, cfg["skin"] if char_idx != 2 else dark) # hand/glove
		parts["arm_l" if side < 0 else "arm_r"] = sh
	# Head: face, eyes, brows, nose, ears
	sphere(root, Vector3(0, 2.0, 0), 0.26, cfg["skin"])
	for side in [-1.0, 1.0]:
		sphere(root, Vector3(side * 0.26, 2.0, 0), 0.07, cfg["skin"]) # ear
		var eye := sphere(root, Vector3(side * 0.095, 2.04, 0.235), 0.032, Color(0.05, 0.04, 0.04))
		eye.scale.z = 0.55
		var brow := box(root, Vector3(side * 0.095, 2.13, 0.24), Vector3(0.11, 0.025, 0.03), cfg["hair"])
		brow.rotation.z = -side * 0.18
	var nose := sphere(root, Vector3(0, 1.96, 0.26), 0.045, cfg["skin"].darkened(0.08))
	nose.scale = Vector3(0.8, 1.1, 0.8)
	# Distinct looks
	if char_idx == 0: # RAFI: spiky hair + backwards cap + grin
		var cap_top := sphere(root, Vector3(0, 2.17, -0.03), 0.275, Color(0.08, 0.42, 0.2))
		cap_top.scale = Vector3(1, 0.62, 1)
		box(root, Vector3(0, 2.14, -0.36), Vector3(0.34, 0.05, 0.3), Color(0.08, 0.42, 0.2)) # back brim
		for i in range(5): # front spikes
			var spike := cyl(root, Vector3(-0.16 + i * 0.08, 2.3, 0.14), 0.055, 0.24, cfg["hair"], 0.005)
			spike.rotation.x = -0.35
		box(root, Vector3(0, 1.84, 0.245), Vector3(0.13, 0.03, 0.03), Color(0.45, 0.2, 0.16)) # mouth
	elif char_idx == 1: # NILA: long hair, ponytail, headband, earrings
		var hair := sphere(root, Vector3(0, 2.12, -0.06), 0.285, cfg["hair"])
		hair.scale = Vector3(1.02, 0.82, 1.02)
		capsule(root, Vector3(0, 1.72, -0.26), 0.17, 0.85, cfg["hair"]) # back hair
		var pony := capsule(root, Vector3(0.2, 1.86, -0.3), 0.09, 0.62, cfg["hair"])
		pony.rotation.z = 0.25
		var band := cyl(root, Vector3(0, 2.2, 0.02), 0.27, 0.09, Color(0.95, 0.3, 0.5), 0.27)
		band.scale.z = 0.92
		band.rotation.x = 0.22
		for side in [-1.0, 1.0]:
			sphere(root, Vector3(side * 0.27, 1.88, 0.02), 0.04, Color(0.95, 0.78, 0.3))
		box(root, Vector3(0, 1.85, 0.245), Vector3(0.1, 0.035, 0.03), Color(0.8, 0.25, 0.35)) # lips
	else: # TANVIR: hood, face mask, swept hair
		var hood := sphere(root, Vector3(0, 2.06, -0.1), 0.32, Color(0.1, 0.28, 0.68))
		hood.scale = Vector3(1, 1.05, 0.95)
		var mask := sphere(root, Vector3(0, 1.88, 0.16), 0.2, Color(0.07, 0.07, 0.1))
		mask.scale = Vector3(1.05, 0.78, 0.75)
		box(root, Vector3(0, 1.9, 0.3), Vector3(0.2, 0.035, 0.03), Color(0.25, 0.75, 0.95)) # mask glow line
		var sweep := sphere(root, Vector3(0.05, 2.22, 0.08), 0.24, cfg["hair"])
		sweep.scale = Vector3(1.05, 0.55, 0.9)
		sweep.rotation.z = -0.18
	# Detailed weapon (rebuilt per weapon for player/lobby)
	var gun := Node3D.new()
	gun.position = Vector3(0.3, 1.44, 0.36)
	root.add_child(gun)
	parts["gun"] = gun
	parts["root"] = root
	parts["char_idx"] = char_idx
	_build_gun(parts, 0)
	return parts

func _build_gun(parts: Dictionary, wi: int) -> void:
	var gun: Node3D = parts["gun"]
	for child in gun.get_children():
		child.queue_free()
	var body_c := Color(0.11, 0.11, 0.14)
	var accent_c: Color = [Color(0.2, 0.75, 0.35), Color(0.9, 0.5, 0.15), Color(0.3, 0.6, 0.95), Color(0.85, 0.8, 0.3), Color(0.65, 0.3, 0.9)][wi % 5]
	var length: float = [0.78, 0.85, 0.58, 0.42, 1.15][wi % 5]
	box(gun, Vector3(0, 0, length * 0.28), Vector3(0.09, 0.15, length), body_c) # receiver
	var barrel := cyl(gun, Vector3(0, 0.03, length * 0.28 + length * 0.55), 0.032, length * 0.45, Color(0.2, 0.2, 0.24))
	barrel.rotation.x = PI * 0.5
	cyl(gun, Vector3(0, 0.03, length * 0.28 + length * 0.78), 0.05, 0.1, accent_c).rotation.x = PI * 0.5 # muzzle
	if wi != 3: # stock (not pistol)
		var stock := box(gun, Vector3(0, -0.05, -length * 0.32), Vector3(0.08, 0.16, length * 0.34), Color(0.32, 0.22, 0.14))
		stock.rotation.x = 0.12
	var grip := box(gun, Vector3(0, -0.17, 0.02), Vector3(0.08, 0.22, 0.1), Color(0.25, 0.18, 0.12))
	grip.rotation.x = 0.3
	if wi != 3 and wi != 1: # curved-ish magazine
		var mag := box(gun, Vector3(0, -0.2, length * 0.32), Vector3(0.075, 0.3, 0.11), Color(0.16, 0.16, 0.2))
		mag.rotation.x = -0.22
	if wi == 1: # shotgun pump
		box(gun, Vector3(0, -0.06, length * 0.55), Vector3(0.11, 0.1, 0.3), Color(0.45, 0.3, 0.16))
	if wi == 4: # sniper scope + bipod
		var scope := cyl(gun, Vector3(0, 0.17, length * 0.3), 0.055, 0.34, body_c)
		scope.rotation.x = PI * 0.5
		cyl(gun, Vector3(0, 0.17, length * 0.3 + 0.18), 0.065, 0.04, Color(0.35, 0.7, 0.95)).rotation.x = PI * 0.5
		for side in [-1.0, 1.0]:
			var leg := box(gun, Vector3(side * 0.09, -0.22, length * 0.62), Vector3(0.035, 0.34, 0.035), body_c)
			leg.rotation.z = side * 0.4
	else: # iron sight + rail accent
		box(gun, Vector3(0, 0.12, length * 0.55), Vector3(0.035, 0.09, 0.035), body_c)
		box(gun, Vector3(0, 0.09, length * 0.28), Vector3(0.1, 0.035, length * 0.7), accent_c)

func _animate_parts(parts: Dictionary, phase: float, moving: bool, aiming_pose: bool, delta: float) -> void:
	var swing := sin(phase) * (0.65 if moving else 0.05)
	(parts["leg_l"] as Node3D).rotation.x = swing
	(parts["leg_r"] as Node3D).rotation.x = -swing
	if aiming_pose:
		(parts["arm_r"] as Node3D).rotation.x = lerpf((parts["arm_r"] as Node3D).rotation.x, -1.35, delta * 10.0)
		(parts["arm_l"] as Node3D).rotation.x = lerpf((parts["arm_l"] as Node3D).rotation.x, -1.15, delta * 10.0)
	else:
		(parts["arm_l"] as Node3D).rotation.x = -swing * 0.8
		(parts["arm_r"] as Node3D).rotation.x = swing * 0.8

func _label(parent: Control, text: String, size_px: int, pos: Vector2, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.position = pos
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, pos: Vector2, btn_size: Vector2, callable: Callable, font_px := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = btn_size
	b.add_theme_font_size_override("font_size", font_px)
	b.pressed.connect(callable)
	parent.add_child(b)
	return b

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	# ---------- Lobby UI ----------
	lobby_ui = Control.new()
	lobby_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	lobby_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(lobby_ui)
	_label(lobby_ui, "DESI BATTLE", 56, Vector2(28, 18), Color(1, 0.85, 0.25))
	_label(lobby_ui, "by XENO  •  Bangladesh Village BR  •  20 Players (Offline Bots)", 19, Vector2(30, 84))
	lobby_status = _label(lobby_ui, "", 20, Vector2(30, 118), Color(0.8, 1, 0.85))
	name_edit = LineEdit.new()
	name_edit.text = player_name
	name_edit.position = Vector2(30, 150)
	name_edit.size = Vector2(240, 40)
	name_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	lobby_ui.add_child(name_edit)
	_button(lobby_ui, "▶  PLAY", Vector2(30, 560), Vector2(280, 84), _on_play, 36)
	_button(lobby_ui, "RAFI", Vector2(340, 600), Vector2(110, 52), func() -> void: _select_char(0))
	_button(lobby_ui, "NILA", Vector2(460, 600), Vector2(110, 52), func() -> void: _select_char(1))
	_button(lobby_ui, "TANVIR", Vector2(580, 600), Vector2(130, 52), func() -> void: _select_char(2))
	_button(lobby_ui, "Outfit 🎨", Vector2(730, 600), Vector2(140, 52), _cycle_outfit)
	_button(lobby_ui, "Emote 💃", Vector2(880, 600), Vector2(140, 52), func() -> void: emote_timer = 1.6)
	_button(lobby_ui, "Shop", Vector2(1030, 150), Vector2(120, 46), func() -> void: _show_info("SHOP\nCoins: %d   Diamonds: %d\nOutfits are free in this prototype — tap Outfit 🎨 to change colour." % [coins, diamonds]))
	_button(lobby_ui, "Missions", Vector2(1030, 206), Vector2(120, 46), func() -> void: _show_info("MISSIONS\n• Win a match: +200 coins\n• Get 5 kills: +100 coins\n• Survive to Top 5: +50 coins"))
	_button(lobby_ui, "Inventory", Vector2(1030, 262), Vector2(120, 46), func() -> void: _show_info("INVENTORY\nWeapons: Rifle, Shotgun, SMG, Pistol, Sniper (keys 1-5)\nLoot: Medkit, Armor, Ammo, Weapon, Grenade, Desi Wall\nF = Desi Wall cover, G = Grenade, Shift = Sprint"))
	_button(lobby_ui, "Settings", Vector2(1030, 318), Vector2(120, 46), _toggle_quality)
	_button(lobby_ui, "Sensitivity", Vector2(1030, 374), Vector2(120, 46), _cycle_sensitivity, 18)
	_label(lobby_ui, "Drag to rotate character • WASD move • Mouse aim • Click fire", 17, Vector2(340, 662), Color(1, 1, 1, 0.85))
	info_panel = PanelContainer.new()
	info_panel.position = Vector2(360, 180)
	info_panel.size = Vector2(520, 240)
	info_panel.visible = false
	lobby_ui.add_child(info_panel)
	var vb := VBoxContainer.new()
	info_panel.add_child(vb)
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.add_theme_font_size_override("font_size", 21)
	vb.add_child(info_label)
	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(func() -> void: info_panel.visible = false)
	vb.add_child(close_btn)
	# ---------- HUD ----------
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	ui.add_child(hud)
	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0; hp_bar.max_value = 100; hp_bar.value = 100
	hp_bar.position = Vector2(30, 640); hp_bar.size = Vector2(320, 26)
	hud.add_child(hp_bar)
	armor_bar = ProgressBar.new()
	armor_bar.min_value = 0; armor_bar.max_value = 50; armor_bar.value = 0
	armor_bar.position = Vector2(30, 612); armor_bar.size = Vector2(320, 18)
	hud.add_child(armor_bar)
	ammo_label = _label(hud, "", 30, Vector2(1020, 640))
	alive_label = _label(hud, "", 26, Vector2(540, 16))
	zone_label = _label(hud, "", 20, Vector2(500, 52), Color(0.6, 0.85, 1))
	feed_label = _label(hud, "", 18, Vector2(30, 120), Color(1, 0.95, 0.8))
	crosshair = _label(hud, "+", 34, Vector2(628, 332))
	hitmarker = _label(hud, "✕", 30, Vector2(630, 330), Color(1, 0.3, 0.3))
	hitmarker.visible = false
	minimap = MinimapScript.new()
	minimap.position = Vector2(1100, 20)
	minimap.size = Vector2(160, 160)
	hud.add_child(minimap)
	joystick = JoystickScript.new()
	joystick.position = Vector2(24, 420)
	joystick.size = Vector2(180, 180)
	hud.add_child(joystick)
	var fire := _button(hud, "FIRE", Vector2(1080, 500), Vector2(150, 110), func() -> void: pass, 28)
	fire.button_down.connect(func() -> void: firing_held = true)
	fire.button_up.connect(func() -> void: firing_held = false)
	_button(hud, "AIM", Vector2(940, 540), Vector2(110, 70), func() -> void: aiming = not aiming)
	jump_btn = _button(hud, "JUMP", Vector2(940, 450), Vector2(110, 70), _jump)
	_button(hud, "CROUCH", Vector2(820, 540), Vector2(110, 70), func() -> void: crouching = not crouching, 18)
	_button(hud, "RELOAD", Vector2(820, 450), Vector2(110, 70), _start_reload, 18)
	_button(hud, "WEAPON", Vector2(1080, 400), Vector2(150, 60), _switch_weapon, 20)
	_button(hud, "WALL 🧱", Vector2(700, 540), Vector2(110, 70), _deploy_wall, 18)
	_button(hud, "GRENADE", Vector2(700, 450), Vector2(110, 70), _throw_grenade, 17)
	_button(hud, "SPRINT", Vector2(230, 540), Vector2(120, 60), func() -> void: sprinting = not sprinting, 18)
	status_label = _label(hud, "", 19, Vector2(30, 575), Color(0.85, 1, 0.9))
	phase_label = _label(hud, "", 40, Vector2(390, 90), Color(1, 0.88, 0.3))
	phase_label.visible = false
	skip_btn = _button(hud, "SKIP ⏩", Vector2(1090, 640), Vector2(150, 56), _skip_phase, 22)
	skip_btn.visible = false
	kill_banner = _label(hud, "", 44, Vector2(520, 150), Color(1, 0.82, 0.2))
	hit_dir_label = _label(hud, "▲", 40, Vector2(632, 250), Color(1, 0.25, 0.25))
	hit_dir_label.visible = false
	_button(hud, "Lobby", Vector2(30, 20), Vector2(110, 46), _enter_lobby, 19)
	end_panel = PanelContainer.new()
	end_panel.position = Vector2(390, 220)
	end_panel.size = Vector2(500, 260)
	end_panel.visible = false
	hud.add_child(end_panel)
	var evb := VBoxContainer.new()
	end_panel.add_child(evb)
	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 30)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evb.add_child(end_label)
	var again := Button.new()
	again.text = "Play Again"
	again.add_theme_font_size_override("font_size", 26)
	again.pressed.connect(_start_match)
	evb.add_child(again)
	var back := Button.new()
	back.text = "Back to Lobby"
	back.add_theme_font_size_override("font_size", 22)
	back.pressed.connect(_enter_lobby)
	evb.add_child(back)

func _show_info(text: String) -> void:
	info_label.text = text
	info_panel.visible = true

func _apply_quality() -> void:
	quality_low = quality_level == 0
	if sun:
		sun.shadow_enabled = quality_level > 0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality_level == 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.shadow_blur = 1.2 if quality_level == 2 else 0.6
		sun.directional_shadow_max_distance = 90.0 if quality_level == 1 else 150.0
	if environment:
		environment.glow_enabled = quality_level > 0
		environment.fog_density = 0.0032 if quality_level == 0 else 0.0022
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = [0.72, 0.88, 1.0][quality_level]
		vp.msaa_3d = Viewport.MSAA_DISABLED if quality_level < 2 else Viewport.MSAA_2X

func _toggle_quality() -> void:
	quality_level = (quality_level + 1) % 3
	_apply_quality()
	_show_info("SETTINGS\nGraphics: %s\nLow = 72%% resolution, shadows off (Galaxy A07, smooth 60 FPS target)\nMedium = 88%%, soft shadows\nHigh = full resolution, MSAA, best shadows\nCamera sensitivity: %.1fx (tap Sensitivity to change)" % [["LOW", "MEDIUM", "HIGH"][quality_level], sensitivity])
	_refresh_lobby_status()

func _cycle_sensitivity() -> void:
	sensitivity = 0.6 if sensitivity >= 1.8 else sensitivity + 0.4
	_show_info("SETTINGS\nCamera sensitivity: %.1fx\nDrag right side of screen to aim. Higher = faster camera." % sensitivity)
	_refresh_lobby_status()

func _refresh_lobby_status() -> void:
	lobby_status.text = "%s  •  Lv.12  XP 3400/5000  Rank: Elite\n🪙 %d   💎 %d   Character: %s   Graphics: %s   Sens: %.1fx" % [player_name, coins, diamonds, CHARACTERS[selected_char]["name"], ["Low", "Medium", "High"][quality_level], sensitivity]

func _select_char(idx: int) -> void:
	selected_char = idx
	_spawn_lobby_char()
	_refresh_lobby_status()

func _cycle_outfit() -> void:
	outfit_idx = (outfit_idx + 1) % OUTFIT_COLORS.size()
	_spawn_lobby_char()

func _spawn_lobby_char() -> void:
	if lobby_char:
		lobby_char.queue_free()
	lobby_parts = _make_character(selected_char, OUTFIT_COLORS[outfit_idx])
	lobby_char = lobby_parts["root"]
	lobby_char.position = Vector3(0, 0.25, 8)
	lobby_char.scale = Vector3.ONE * 1.35
	add_child(lobby_char)
	# Lobby podium
	if not has_node("Podium"):
		var podium := cyl(self, Vector3(0, 0.12, 8), 1.6, 0.25, Color(0.15, 0.35, 0.2))
		podium.name = "Podium"

func _enter_lobby() -> void:
	state = "lobby"
	_clear_match()
	lobby_ui.visible = true
	hud.visible = false
	end_panel.visible = false
	info_panel.visible = false
	_spawn_lobby_char()
	_refresh_lobby_status()
	camera.position = Vector3(0, 2.6, 15.5)
	camera.look_at(Vector3(0, 1.7, 8), Vector3.UP)

func _on_play() -> void:
	player_name = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "XENO Player"
	_start_match()

func _clear_match() -> void:
	if player:
		player.queue_free()
		player = null
	for b in bots:
		(b["node"] as Node).queue_free()
	bots.clear()
	for l in loot:
		(l["node"] as Node).queue_free()
	loot.clear()
	for t in tracers:
		(t["node"] as Node).queue_free()
	tracers.clear()
	if has_node("ZoneWall"):
		get_node("ZoneWall").queue_free()
	for pr in projectiles:
		(pr["node"] as Node).queue_free()
	projectiles.clear()
	for e in effects:
		if is_instance_valid(e["node"]):
			(e["node"] as Node).queue_free()
	effects.clear()
	for dw in deployed_walls:
		if is_instance_valid(dw):
			dw.queue_free()
	deployed_walls.clear()
	if parachute:
		parachute.queue_free()
		parachute = null
	dropping = false
	player_in_plane = false
	if plane:
		plane.queue_free()
		plane = null
	plane_props.clear()
	if phase_label:
		phase_label.visible = false
	if skip_btn:
		skip_btn.visible = false
	if jump_btn:
		jump_btn.text = "JUMP"

func _random_spawn() -> Vector3:
	for attempt in range(40):
		var p := Vector3(rng.randf_range(-66, 66), 0.2, rng.randf_range(-66, 66))
		if not _inside_obstacle(p, 1.2):
			return p
	return Vector3(0, 0.2, 20)

func _inside_obstacle(p: Vector3, pad: float) -> bool:
	for r in obstacles:
		var rect: Rect2 = r
		if p.x > rect.position.x - pad and p.x < rect.position.x + rect.size.x + pad and p.z > rect.position.y - pad and p.z < rect.position.y + rect.size.y + pad:
			return true
	return false

func _start_match() -> void:
	_clear_match()
	if lobby_char:
		lobby_char.visible = false
	state = "waiting"
	phase_timer = 10.0
	lobby_ui.visible = false
	hud.visible = true
	end_panel.visible = false
	player_hp = 100.0
	player_armor = 0.0
	kills = 0
	weapon_idx = 0
	ammo_in_mag = [30, 6, 40, 12, 5]
	reserve_ammo = 140
	grenades = 2
	desi_walls = 3
	stamina = 100.0
	sprinting = false
	zone_center = Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 15))
	zone_radius = 105.0
	zone_target_radius = 105.0
	zone_timer = 35.0
	match_time = 0.0
	feed_lines.clear()
	# Player body
	player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.95
	player.add_child(shape)
	player_parts = _make_character(selected_char, OUTFIT_COLORS[outfit_idx])
	player.add_child(player_parts["root"])
	_build_spawn_island()
	player.position = island_center + Vector3(0, 0.2, 6)
	dropping = false
	add_child(player)
	cam_yaw = rng.randf_range(0, TAU)
	cam_yaw_target = cam_yaw
	cam_pitch_target = cam_pitch
	smoothed_input = Vector2.ZERO
	# Bots
	for i in range(BOT_COUNT):
		var parts := _make_character(i % 3)
		var node: Node3D = parts["root"]
		node.position = island_center + Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-13, 13))
		add_child(node)
		var hit := Area3D.new()
		var hs := CollisionShape3D.new()
		var hcap := CapsuleShape3D.new()
		hcap.radius = 0.45
		hcap.height = 1.9
		hs.shape = hcap
		hs.position.y = 1.0
		hit.add_child(hs)
		hit.set_meta("bot_index", i)
		node.add_child(hit)
		var tag := Label3D.new()
		tag.text = BOT_NAMES[i]
		tag.position.y = 2.55
		tag.font_size = 64
		tag.pixel_size = 0.006
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Color(1, 0.9, 0.7)
		node.add_child(tag)
		bots.append({"node": node, "parts": parts, "hp": 100.0, "alive": true, "target": _random_spawn(), "shoot_cd": rng.randf_range(1.0, 3.0), "name": BOT_NAMES[i], "phase": rng.randf_range(0, TAU), "speed": rng.randf_range(2.6, 4.4), "think": rng.randf_range(0.0, 2.0), "skill": rng.randf_range(0.45, 1.25), "strafe": 1.0, "strafe_t": rng.randf_range(0.5, 2.0), "burst": 0, "in_plane": false, "dropping": false, "exit_t": 0.0, "land_target": _random_spawn(), "chute": null})
	# Loot: medkits, armor, ammo, weapon+
	var kinds := ["medkit", "armor", "ammo", "weapon", "grenade", "wall"]
	var loot_colors := {"medkit": Color(0.9, 0.15, 0.15), "armor": Color(0.2, 0.4, 0.9), "ammo": Color(0.9, 0.7, 0.15), "weapon": Color(0.6, 0.15, 0.8), "grenade": Color(0.2, 0.55, 0.25), "wall": Color(0.85, 0.55, 0.2)}
	for i in range(36):
		var kind: String = kinds[i % kinds.size()]
		var node := Node3D.new()
		node.position = _random_spawn() + Vector3(0, 0.45, 0)
		add_child(node)
		box(node, Vector3.ZERO, Vector3(0.55, 0.4, 0.55), loot_colors[kind])
		var tag2 := Label3D.new()
		tag2.text = kind.capitalize()
		tag2.position.y = 0.65
		tag2.font_size = 48
		tag2.pixel_size = 0.005
		tag2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		node.add_child(tag2)
		loot.append({"node": node, "kind": kind})
	_add_feed("🏝 Waiting lobby — plane আসছে! 20 players ready 😎")
	phase_label.visible = true
	skip_btn.visible = true
	_update_hud()


func _build_spawn_island() -> void:
	if has_node("SpawnIsland"):
		return
	var isl := Node3D.new()
	isl.name = "SpawnIsland"
	add_child(isl)
	var c := island_center
	box(isl, c + Vector3(0, -0.5, 0), Vector3(36, 1, 36), Color(0.85, 0.76, 0.52), true) # sand platform
	box(isl, c + Vector3(0, -3.2, 0), Vector3(26, 4.5, 26), Color(0.45, 0.36, 0.26)) # rock underside
	box(isl, c + Vector3(0, 0.06, 0), Vector3(20, 0.12, 20), Color(0.35, 0.62, 0.3)) # grass top
	var sign := Label3D.new()
	sign.text = "🏝 WAITING LOBBY"
	sign.position = c + Vector3(0, 5.2, -14)
	sign.font_size = 128
	sign.pixel_size = 0.012
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color(1, 0.88, 0.3)
	isl.add_child(sign)
	for i in range(6): # palm-ish trees + crates + umbrellas
		var a := float(i) / 6.0 * TAU
		var tp := c + Vector3(cos(a) * 14.5, 0, sin(a) * 14.5)
		cyl(isl, tp + Vector3(0, 2.0, 0), 0.22, 4.0, Color(0.5, 0.38, 0.22))
		var crown := sphere(isl, tp + Vector3(0, 4.4, 0), 1.9, Color(0.18, 0.55, 0.25))
		crown.scale = Vector3(1.25, 0.45, 1.25)
		box(isl, c + Vector3(rng.randf_range(-11, 11), 0.6, rng.randf_range(-11, 11)), Vector3(1.2, 1.2, 1.2), Color(0.55, 0.4, 0.24), true)
	obstacles.pop_back() # island crates/platform are not village obstacles (approx: last crate)
	# remove island rects from bot-obstacle list (they are far outside arena)
	for i in range(obstacles.size() - 1, -1, -1):
		var r: Rect2 = obstacles[i]
		if r.position.y > 100.0:
			obstacles.remove_at(i)

func _make_plane() -> void:
	plane = Node3D.new()
	plane_props.clear()
	var body := cyl(plane, Vector3.ZERO, 1.7, 15.0, Color(0.92, 0.94, 0.96))
	body.rotation.x = PI * 0.5 # axis along Z, nose toward -Z
	var nose := sphere(plane, Vector3(0, 0, -7.6), 1.68, Color(0.1, 0.55, 0.6))
	nose.scale = Vector3(1, 1, 1.25)
	box(plane, Vector3(0, 0.75, -6.2), Vector3(2.2, 0.9, 1.6), Color(0.12, 0.25, 0.4)) # cockpit glass
	box(plane, Vector3(0, -0.2, 0.5), Vector3(19.0, 0.32, 3.0), Color(0.1, 0.55, 0.6)) # main wing
	box(plane, Vector3(0, 0.4, 7.2), Vector3(7.5, 0.26, 1.8), Color(0.1, 0.55, 0.6)) # tail wing
	box(plane, Vector3(0, 2.0, 7.2), Vector3(0.3, 3.4, 2.0), Color(0.9, 0.45, 0.1)) # tail fin
	box(plane, Vector3(0, -1.45, 0), Vector3(2.6, 0.5, 12.0), Color(0.9, 0.45, 0.1)) # belly stripe
	for sx in [-5.5, 5.5]: # engines + spinning props
		var eng := cyl(plane, Vector3(sx, -0.85, -0.6), 0.72, 2.6, Color(0.25, 0.28, 0.32))
		eng.rotation.x = PI * 0.5
		var prop := box(plane, Vector3(sx, -0.85, -2.05), Vector3(0.18, 3.6, 0.08), Color(0.15, 0.15, 0.18))
		plane_props.append(prop)
	var tag := Label3D.new()
	tag.text = "✈ DESI BATTLE — XENO"
	tag.position = Vector3(0, 3.4, 0)
	tag.font_size = 96
	tag.pixel_size = 0.01
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1, 0.88, 0.3)
	plane.add_child(tag)
	add_child(plane)

func _start_plane() -> void:
	if state != "waiting":
		return
	state = "plane"
	plane_t = 0.0
	plane_dir = Vector3(1, 0, rng.randf_range(-0.4, 0.4)).normalized()
	_make_plane()
	plane.position = Vector3(-88, 56, -plane_dir.z * 88.0)
	plane.look_at(plane.position + plane_dir, Vector3.UP)
	player_in_plane = true
	player.visible = false
	var order := range(bots.size())
	order.shuffle()
	for n in range(order.size()):
		var b: Dictionary = bots[order[n]]
		b["in_plane"] = true
		b["exit_t"] = 0.8 + float(n) * 0.52 # staggered exits over ~10 s
		(b["node"] as Node3D).visible = false
		bots[order[n]] = b
	jump_btn.text = "JUMP 🪂"
	phase_label.visible = true
	skip_btn.visible = true
	_add_feed("✈ Plane উড়ছে! JUMP চাপলেই নামবে 🪂")
	_play_sfx("wall", -3.0)

func _jump_from_plane() -> void:
	if state != "plane" or not player_in_plane:
		return
	player_in_plane = false
	state = "playing"
	player.visible = true
	player.position = plane.position + Vector3(0, -2.5, 0)
	player.velocity = plane_dir * 10.0
	dropping = true
	_make_parachute()
	cam_yaw = atan2(-plane_dir.x, -plane_dir.z) + PI
	cam_yaw_target = cam_yaw
	jump_btn.text = "JUMP"
	skip_btn.visible = false
	phase_label.visible = false
	_add_feed("🪂 Jump! Joystick দিয়ে steer করো")
	_update_hud()

func _bot_exit_plane(i: int) -> void:
	var b: Dictionary = bots[i]
	b["in_plane"] = false
	b["dropping"] = true
	var node: Node3D = b["node"]
	node.visible = true
	node.position = plane.position + Vector3(rng.randf_range(-2, 2), -2.5, rng.randf_range(-2, 2))
	node.rotation = Vector3.ZERO
	var chute := Node3D.new()
	var canopy := sphere(chute, Vector3(0, 3.0, 0), 2.0, Color(0.2, 0.6, 0.85))
	canopy.scale = Vector3(1, 0.38, 1)
	node.add_child(chute)
	b["chute"] = chute
	bots[i] = b

func _update_plane(delta: float) -> void:
	if not plane:
		return
	plane_t += delta
	plane.position += plane_dir * 15.0 * delta
	for prop in plane_props:
		(prop as Node3D).rotation.z += delta * 28.0
	for i in range(bots.size()):
		if bots[i]["in_plane"] and plane_t >= float(bots[i]["exit_t"]):
			_bot_exit_plane(i)
	if player_in_plane:
		var side := Vector3(-plane_dir.z, 0, plane_dir.x)
		camera.global_position = plane.position - plane_dir * 21.0 + side * 9.0 + Vector3(0, 6.5, 0)
		camera.look_at(plane.position + plane_dir * 14.0 + Vector3(0, -7, 0), Vector3.UP)
		phase_label.text = "✈  JUMP চাপো!  (%ds)" % int(maxf(11.0 - plane_t, 0.0))
		if plane_t >= 11.0:
			_jump_from_plane()
	elif plane.position.length() > 190.0:
		plane.queue_free()
		plane = null
		plane_props.clear()

func _update_dropping_bots(delta: float) -> void:
	for i in range(bots.size()):
		var b: Dictionary = bots[i]
		if not b["alive"] or not b.get("dropping", false):
			continue
		var node: Node3D = b["node"]
		var target: Vector3 = b["land_target"]
		var horiz := Vector3(target.x - node.position.x, 0, target.z - node.position.z)
		var glide := horiz.normalized() * minf(horiz.length(), 13.0) if horiz.length() > 0.5 else Vector3.ZERO
		node.position += (glide + Vector3(0, -6.5, 0)) * delta
		node.rotation.y = atan2(glide.x, glide.z) if glide.length() > 0.5 else node.rotation.y
		_animate_parts(b["parts"], float(b["phase"]), false, false, delta)
		if node.position.y <= 0.06:
			node.position.y = 0.05
			b["dropping"] = false
			if b["chute"]:
				(b["chute"] as Node).queue_free()
				b["chute"] = null
			b["target"] = _random_spawn()
		bots[i] = b

func _update_waiting_bots(delta: float) -> void:
	for i in range(bots.size()):
		var b: Dictionary = bots[i]
		var node: Node3D = b["node"]
		b["think"] = float(b["think"]) - delta
		if float(b["think"]) <= 0.0:
			b["think"] = rng.randf_range(1.5, 3.5)
			b["target"] = island_center + Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-13, 13))
		var dir: Vector3 = (b["target"] as Vector3) - node.position
		dir.y = 0
		var moving := dir.length() > 1.2
		if moving:
			node.position += dir.normalized() * 2.2 * delta
			node.rotation.y = atan2(dir.x, dir.z)
		node.position.y = island_center.y
		b["phase"] = float(b["phase"]) + delta * (6.0 if moving else 1.5)
		_animate_parts(b["parts"], float(b["phase"]), moving, false, delta)
		bots[i] = b

func _add_feed(line: String) -> void:
	feed_lines.append(line)
	while feed_lines.size() > 5:
		feed_lines.remove_at(0)
	feed_label.text = "\n".join(feed_lines)

func _alive_bots() -> int:
	var n := 0
	for b in bots:
		if b["alive"]:
			n += 1
	return n

func _make_parachute() -> void:
	parachute = Node3D.new()
	var canopy := sphere(parachute, Vector3(0, 3.1, 0), 2.3, Color(0.9, 0.45, 0.1))
	canopy.scale = Vector3(1, 0.38, 1)
	for sx in [-1.0, 1.0]:
		var line := box(parachute, Vector3(sx * 1.15, 1.7, 0), Vector3(0.04, 2.6, 0.04), Color(0.95, 0.95, 0.95))
		line.rotation.z = sx * 0.5
	player.add_child(parachute)

func _deploy_wall() -> void:
	if state != "playing" or dropping or desi_walls <= 0:
		return
	desi_walls -= 1
	var fwd := -player.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var pos := player.global_position + fwd * 1.7 + Vector3(0, 1.05, 0)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = player.rotation.y
	add_child(holder)
	# Glowing bamboo/plywood 'Desi Wall' cover (original, gloo-style deployable)
	var panel := box(holder, Vector3.ZERO, Vector3(2.6, 2.1, 0.28), Color(0.25, 0.75, 0.85), true)
	var m := panel.mesh.material as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Color(0.1, 0.55, 0.7)
	m.emission_energy_multiplier = 0.7
	for i in range(-2, 3):
		box(holder, Vector3(i * 0.5, 0, 0.17), Vector3(0.14, 2.1, 0.06), Color(0.75, 0.62, 0.35))
	deployed_walls.append(holder)
	_play_sfx("wall", -4.0)
	_add_feed("🧱 Desi Wall deployed (%d left)" % desi_walls)
	_update_hud()

func _throw_grenade() -> void:
	if state != "playing" or dropping or grenades <= 0:
		return
	grenades -= 1
	var node := sphere(self, player.global_position + Vector3(0, 1.7, 0), 0.16, Color(0.2, 0.5, 0.25))
	var dir := -camera.global_transform.basis.z
	projectiles.append({"node": node, "vel": dir * 17.0 + Vector3(0, 5.5, 0), "fuse": 1.6})
	_add_feed("💣 Grenade thrown! (%d left)" % grenades)
	_update_hud()

func _explode(pos: Vector3) -> void:
	_play_sfx("boom", -2.0)
	var flash := sphere(self, pos, 2.6, Color(1, 0.55, 0.15))
	var fm := flash.mesh.material as StandardMaterial3D
	fm.emission_enabled = true
	fm.emission = Color(1, 0.45, 0.1)
	fm.emission_energy_multiplier = 2.2
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color.a = 0.75
	effects.append({"node": flash, "ttl": 0.32, "grow": 9.0})
	for i in range(bots.size()):
		if bots[i]["alive"]:
			var d := (bots[i]["node"] as Node3D).global_position.distance_to(pos)
			if d < 7.0:
				_damage_bot(i, lerpf(85.0, 18.0, d / 7.0), true)
	var pd := player.global_position.distance_to(pos)
	if pd < 5.0:
		_damage_player(lerpf(45.0, 8.0, pd / 5.0), "your grenade", pos)

func _kill_effect(pos: Vector3) -> void:
	var parts := GPUParticles3D.new()
	parts.position = pos + Vector3(0, 1.2, 0)
	parts.amount = 26
	parts.one_shot = true
	parts.explosiveness = 0.92
	parts.lifetime = 0.75
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0, -9, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.13
	pm.color = Color(1, 0.75, 0.25)
	parts.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.14)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(1, 0.8, 0.3)
	qm.emission_enabled = true
	qm.emission = Color(1, 0.65, 0.15)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	parts.draw_pass_1 = quad
	add_child(parts)
	parts.emitting = true
	effects.append({"node": parts, "ttl": 1.0, "grow": 0.0})

func _jump() -> void:
	if state == "plane":
		_jump_from_plane()
	elif (state == "playing" or state == "waiting") and player and player.is_on_floor():
		player.velocity.y = 8.5

func _skip_phase() -> void:
	if state == "waiting":
		_start_plane()
	elif state == "plane":
		_jump_from_plane()

func _switch_weapon() -> void:
	weapon_idx = (weapon_idx + 1) % WEAPONS.size()
	if not player_parts.is_empty():
		_build_gun(player_parts, weapon_idx)
	reload_timer = 0.0
	_update_hud()

func _start_reload() -> void:
	var w: Dictionary = WEAPONS[weapon_idx]
	if ammo_in_mag[weapon_idx] < int(w["mag"]) and reserve_ammo > 0 and reload_timer <= 0.0:
		reload_timer = 1.4

func _finish_reload() -> void:
	var w: Dictionary = WEAPONS[weapon_idx]
	var need: int = int(w["mag"]) - ammo_in_mag[weapon_idx]
	var take: int = mini(need, reserve_ammo)
	ammo_in_mag[weapon_idx] += take
	reserve_ammo -= take
	_update_hud()

func _shoot() -> void:
	if dropping or state != "playing":
		return
	var w: Dictionary = WEAPONS[weapon_idx]
	if fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	if ammo_in_mag[weapon_idx] <= 0:
		_start_reload()
		return
	ammo_in_mag[weapon_idx] -= 1
	fire_cooldown = float(w["rate"])
	recoil = minf(recoil + (0.035 if weapon_idx == 4 else 0.012), 0.09)
	_play_sfx("sniper" if weapon_idx == 4 else "shot", -7.0)
	var from := camera.global_position
	for pellet in range(int(w["pellets"])):
		var dir := -camera.global_transform.basis.z
		# Slight aim assist: bend the shot toward a bot already near the crosshair
		var best_dot := cos(deg_to_rad(4.5 if aiming else 3.0))
		var assist_dir := Vector3.ZERO
		for b in bots:
			if b["alive"] and not b.get("in_plane", false):
				var to_bot: Vector3 = (b["node"] as Node3D).global_position + Vector3(0, 1.25, 0) - camera.global_position
				if to_bot.length() < float(w["range"]):
					var d := dir.dot(to_bot.normalized())
					if d > best_dot:
						best_dot = d
						assist_dir = to_bot.normalized()
		if assist_dir != Vector3.ZERO:
			dir = dir.lerp(assist_dir, 0.45).normalized()
		dir = (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(w["spread"])).normalized()
		var to := from + dir * float(w["range"])
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var end := to
		if not hit.is_empty():
			end = hit["position"]
			var collider: Object = hit["collider"]
			if collider is Area3D and (collider as Area3D).has_meta("bot_index"):
				var idx: int = (collider as Area3D).get_meta("bot_index")
				_damage_bot(idx, float(w["damage"]), true)
		_spawn_tracer(player.global_position + Vector3(0, 1.45, 0) + (-player.global_transform.basis.z) * 0.6, end)
	_update_hud()

func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var length: float = a.distance_to(b)
	mesh.size = Vector3(0.03, 0.03, length)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.85, 0.3)
	m.emission_enabled = true
	m.emission = Color(1, 0.7, 0.2)
	mesh.material = m
	node.mesh = mesh
	node.position = (a + b) * 0.5
	add_child(node)
	node.look_at(b, Vector3.UP)
	tracers.append({"node": node, "ttl": 0.07})

func _damage_bot(idx: int, dmg: float, by_player: bool) -> void:
	if idx < 0 or idx >= bots.size():
		return
	var b: Dictionary = bots[idx]
	if not b["alive"]:
		return
	b["hp"] = float(b["hp"]) - dmg
	bots[idx] = b
	if by_player:
		hitmarker.visible = true
		hitmarker_timer = 0.15
		_play_sfx("hit", -10.0)
		b["strafe_t"] = 0.0 # react: strafe / seek cover next think
		b["target"] = (b["node"] as Node3D).global_position + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
	if float(b["hp"]) <= 0.0:
		b["alive"] = false
		bots[idx] = b
		var node: Node3D = b["node"]
		node.rotation.x = -PI * 0.5
		node.position.y = 0.35
		_kill_effect(node.global_position)
		if by_player:
			kills += 1
			_play_sfx("kill", -5.0)
			kill_banner.text = "💀 ELIMINATED %s" % b["name"]
			_add_feed("You eliminated %s  (Kills: %d)" % [b["name"], kills])
		else:
			_add_feed("%s was eliminated" % b["name"])
		_check_end()
	_update_hud()

func _damage_player(dmg: float, source: String, from_pos: Vector3 = Vector3(9999, 0, 9999)) -> void:
	if state != "playing":
		return
	var absorbed := minf(player_armor, dmg * 0.6)
	player_armor -= absorbed
	player_hp -= (dmg - absorbed)
	if from_pos.x < 9000.0 and player:
		var to_src := from_pos - player.global_position
		var ang := atan2(to_src.x, to_src.z) - cam_yaw
		hit_dir_label.position = Vector2(632 + sin(ang) * 95.0, 332 - cos(ang) * 95.0)
		hit_dir_label.rotation = ang
		hit_dir_label.visible = true
		hit_dir_timer = 0.9
	if player_hp <= 0.0:
		player_hp = 0.0
		_end_match(false, source)
	_update_hud()

func _check_end() -> void:
	if state == "playing" and _alive_bots() == 0:
		_end_match(true, "")

func _end_match(won: bool, source: String) -> void:
	state = "ended"
	firing_held = false
	var reward := 200 if won else 20 + kills * 15
	coins += reward
	end_label.text = ("🏆 BOOYAH!\nYou are the Desi Battle champion!\nKills: %d   +%d coins" % [kills, reward]) if won else ("💀 Eliminated by %s\nRank #%d   Kills: %d   +%d coins" % [source, _alive_bots() + 1, kills, reward])
	end_panel.visible = true

func _update_hud() -> void:
	if not hud.visible:
		return
	hp_bar.value = player_hp
	armor_bar.value = player_armor
	var w: Dictionary = WEAPONS[weapon_idx]
	ammo_label.text = "%s\n%d / %d" % [w["name"], ammo_in_mag[weapon_idx], reserve_ammo]
	alive_label.text = "Alive: %d   Kills: %d" % [_alive_bots() + (1 if player_hp > 0 else 0), kills]
	if status_label:
		status_label.text = "🧱 Wall x%d (F)   💣 Grenade x%d (G)   ⚡ Stamina %d" % [desi_walls, grenades, int(stamina)]

func _unhandled_input(event: InputEvent) -> void:
	if state == "lobby":
		if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			lobby_yaw -= (event as InputEventMouseMotion).relative.x * 0.01
		if event is InputEventScreenDrag:
			lobby_yaw -= (event as InputEventScreenDrag).relative.x * 0.01
	elif state == "playing" or state == "waiting" or state == "plane":
		if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			var rel := (event as InputEventMouseMotion).relative
			cam_yaw_target -= rel.x * 0.0048 * sensitivity
			cam_pitch_target = clampf(cam_pitch_target - rel.y * 0.0048 * sensitivity, -0.9, 0.55)
		if event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.position.x > 420.0: # right side = camera
				cam_yaw_target -= drag.relative.x * 0.0058 * sensitivity
				cam_pitch_target = clampf(cam_pitch_target - drag.relative.y * 0.0058 * sensitivity, -0.9, 0.55)
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				firing_held = mb.pressed and state == "playing"
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				aiming = mb.pressed
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).keycode
			if k == KEY_SPACE:
				_jump()
			elif k == KEY_R:
				_start_reload()
			elif k >= KEY_1 and k <= KEY_5:
				weapon_idx = k - KEY_1
				_build_gun(player_parts, weapon_idx)
				_update_hud()
			elif k == KEY_F:
				_deploy_wall()
			elif k == KEY_G:
				_throw_grenade()
			elif k == KEY_C:
				crouching = not crouching
			elif k == KEY_Q:
				_switch_weapon()
			elif k == KEY_ESCAPE:
				_enter_lobby()

func _process(delta: float) -> void:
	for wm in water_mats:
		(wm as StandardMaterial3D).uv1_offset.x = fposmod((wm as StandardMaterial3D).uv1_offset.x + delta * 0.018, 1.0)
		(wm as StandardMaterial3D).uv1_offset.y = fposmod((wm as StandardMaterial3D).uv1_offset.y + delta * 0.011, 1.0)
	if state == "lobby":
		if lobby_char:
			lobby_char.rotation.y = lobby_yaw
			var t := Time.get_ticks_msec() / 1000.0
			if emote_timer > 0.0:
				emote_timer -= delta
				lobby_char.rotation.y += delta * 9.0
				lobby_char.position.y = 0.25 + absf(sin(t * 7.0)) * 0.35
				_animate_parts(lobby_parts, t * 9.0, true, false, delta)
			else:
				lobby_char.position.y = 0.25 + sin(t * 2.0) * 0.03
				_animate_parts(lobby_parts, t * 1.6, false, false, delta)
		return
	if state == "waiting":
		phase_timer -= delta
		phase_label.text = "🏝 Plane আসছে… %d" % int(ceil(maxf(phase_timer, 0.0)))
		_update_player(delta)
		_update_waiting_bots(delta)
		_update_hud()
		if phase_timer <= 0.0:
			_start_plane()
		return
	if state == "plane":
		_update_plane(delta)
		_update_dropping_bots(delta)
		_update_hud()
		return
	if state != "playing" and state != "ended":
		return
	# Tracers + hitmarker fade
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["ttl"] = float(tracers[i]["ttl"]) - delta
		if float(tracers[i]["ttl"]) <= 0.0:
			(tracers[i]["node"] as Node).queue_free()
			tracers.remove_at(i)
	for i in range(effects.size() - 1, -1, -1):
		effects[i]["ttl"] = float(effects[i]["ttl"]) - delta
		if float(effects[i]["grow"]) > 0.0 and is_instance_valid(effects[i]["node"]):
			(effects[i]["node"] as Node3D).scale += Vector3.ONE * float(effects[i]["grow"]) * delta
		if float(effects[i]["ttl"]) <= 0.0:
			if is_instance_valid(effects[i]["node"]):
				(effects[i]["node"] as Node).queue_free()
			effects.remove_at(i)
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var pnode: Node3D = pr["node"]
		pr["vel"] = (pr["vel"] as Vector3) + Vector3(0, -16, 0) * delta
		pnode.global_position += (pr["vel"] as Vector3) * delta
		if pnode.global_position.y < 0.18:
			pnode.global_position.y = 0.18
			pr["vel"] = Vector3((pr["vel"] as Vector3).x * 0.45, absf((pr["vel"] as Vector3).y) * 0.35, (pr["vel"] as Vector3).z * 0.45)
		pr["fuse"] = float(pr["fuse"]) - delta
		projectiles[i] = pr
		if float(pr["fuse"]) <= 0.0:
			var pos := pnode.global_position
			pnode.queue_free()
			projectiles.remove_at(i)
			_explode(pos)
	if hit_dir_timer > 0.0:
		hit_dir_timer -= delta
		if hit_dir_timer <= 0.0:
			hit_dir_label.visible = false
	if kill_banner and kill_banner.text != "":
		kill_banner.modulate.a = maxf(0.0, kill_banner.modulate.a - delta * 0.55)
		if kill_banner.modulate.a <= 0.0:
			kill_banner.text = ""
			kill_banner.modulate.a = 1.0
	if hitmarker_timer > 0.0:
		hitmarker_timer -= delta
		if hitmarker_timer <= 0.0:
			hitmarker.visible = false
	if state != "playing":
		return
	match_time += delta
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			_finish_reload()
	if firing_held:
		_shoot()
	_update_plane(delta)
	_update_dropping_bots(delta)
	_update_player(delta)
	_update_bots(delta)
	_update_zone(delta)
	_update_loot(delta)
	# Minimap
	minimap.set("arena_half", ARENA_HALF)
	minimap.set("player_pos", player.global_position)
	minimap.set("zone_center", zone_center)
	minimap.set("zone_radius", zone_radius)
	var positions: Array = []
	for b in bots:
		if b["alive"]:
			positions.append((b["node"] as Node3D).global_position)
	minimap.set("bot_positions", positions)
	minimap.queue_redraw()

func _update_player(delta: float) -> void:
	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1
	if joystick and (joystick.get("value") as Vector2).length() > 0.05:
		input_vec = joystick.get("value")
	input_vec = input_vec.limit_length(1.0)
	# Smooth acceleration/deceleration (no instant direction snaps)
	var accel := 14.0 if input_vec.length() > 0.05 else 10.0
	smoothed_input = smoothed_input.lerp(input_vec, minf(1.0, delta * accel))
	if smoothed_input.length() < 0.02 and input_vec.length() < 0.02:
		smoothed_input = Vector2.ZERO
	input_vec = smoothed_input
	# Smooth camera toward target (input sets target; this removes jitter)
	var cam_smooth := minf(1.0, delta * (18.0 if aiming else 13.0))
	cam_yaw = lerp_angle(cam_yaw, cam_yaw_target, cam_smooth)
	cam_pitch = lerpf(cam_pitch, cam_pitch_target, cam_smooth)
	recoil = lerpf(recoil, 0.0, minf(1.0, delta * 9.0))
	land_dip = lerpf(land_dip, 0.0, minf(1.0, delta * 7.0))
	var speed := 6.2
	var want_sprint := (Input.is_key_pressed(KEY_SHIFT) or sprinting) and input_vec.length() > 0.55 and not aiming and not crouching and not dropping
	if want_sprint and stamina > 1.0:
		speed = 9.4
		stamina = maxf(0.0, stamina - delta * 16.0)
	else:
		stamina = minf(100.0, stamina + delta * 11.0)
		if stamina <= 1.0:
			sprinting = false
	if crouching:
		speed = 3.0
	if aiming:
		speed = 3.4
	var basis_yaw := Basis(Vector3.UP, cam_yaw)
	var move := (basis_yaw * Vector3(input_vec.x, 0, input_vec.y))
	if move.length() > 0.01:
		move = move.normalized() * speed * minf(1.0, input_vec.length() + 0.25)
	var vel_smooth := minf(1.0, delta * (11.0 if player.is_on_floor() else 3.5))
	player.velocity.x = lerpf(player.velocity.x, move.x, vel_smooth)
	player.velocity.z = lerpf(player.velocity.z, move.z, vel_smooth)
	if dropping:
		player.velocity.y = -drop_speed
		player.velocity.x *= 0.55
		player.velocity.z *= 0.55
		if player.global_position.y <= 0.35:
			dropping = false
			player.global_position.y = 0.2
			if parachute:
				parachute.queue_free()
				parachute = null
			_add_feed("🪂 Landed! Loot up, zone is coming.")
			_play_sfx("pickup", -6.0)
	elif not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -1.0
	if not player.is_on_floor():
		fall_speed = -player.velocity.y
	player.move_and_slide()
	if player.is_on_floor() and not was_on_floor and fall_speed > 4.0:
		land_dip = clampf(fall_speed * 0.016, 0.06, 0.22)
	was_on_floor = player.is_on_floor()
	if state == "waiting":
		player.position.x = clampf(player.position.x, island_center.x - 16.5, island_center.x + 16.5)
		player.position.z = clampf(player.position.z, island_center.z - 16.5, island_center.z + 16.5)
	else:
		player.position.x = clampf(player.position.x, -ARENA_HALF, ARENA_HALF)
		player.position.z = clampf(player.position.z, -ARENA_HALF, ARENA_HALF)
	# Face camera direction (TPS shooter style)
	player.rotation.y = cam_yaw + PI
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.6
	if moving:
		walk_phase += delta * speed * 1.7
		step_timer -= delta
		if step_timer <= 0.0 and player.is_on_floor() and not dropping:
			step_timer = 0.42 if speed < 7.0 else 0.3
			_play_sfx("step", -18.0)
	_animate_parts(player_parts, walk_phase, moving, aiming or firing_held, delta)
	(player_parts["root"] as Node3D).scale.y = 0.72 if crouching else 1.0
	# TPS camera with shoulder offset; AIM zooms in
	var dist := (2.4 if weapon_idx == 4 else 3.2) if aiming else (11.0 if dropping else 6.5)
	var sprinting_now := want_sprint and stamina > 1.0 and moving
	var target_fov := float(WEAPONS[weapon_idx]["zoom"]) if aiming else (69.0 if sprinting_now else 62.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 7.0)
	var bob := sin(walk_phase * 2.0) * (0.045 if moving and player.is_on_floor() and not aiming else 0.0)
	var head := player.global_position + Vector3(0, 1.9 + bob - land_dip, 0)
	var cam_basis := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch + recoil)
	var desired := head + cam_basis * Vector3(0.9, 0.35, dist)
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 14.0)) if match_time > 0.05 else desired
	camera.look_at(head + cam_basis * Vector3(0, 0, -12), Vector3.UP)

func _update_bots(delta: float) -> void:
	for i in range(bots.size()):
		var b: Dictionary = bots[i]
		if not b["alive"] or b.get("in_plane", false) or b.get("dropping", false):
			continue
		var node: Node3D = b["node"]
		b["think"] = float(b["think"]) - delta
		b["strafe_t"] = float(b["strafe_t"]) - delta
		if float(b["strafe_t"]) <= 0.0:
			b["strafe_t"] = rng.randf_range(0.7, 1.8)
			b["strafe"] = -float(b["strafe"]) if rng.randf() < 0.7 else float(b["strafe"])
		b["shoot_cd"] = float(b["shoot_cd"]) - delta
		var to_player := player.global_position - node.global_position
		var dist_player := to_player.length()
		var outside_zone := Vector2(node.global_position.x - zone_center.x, node.global_position.z - zone_center.z).length() > zone_radius
		if outside_zone:
			b["hp"] = float(b["hp"]) - delta * 4.0
			if float(b["hp"]) <= 0.0:
				bots[i] = b
				_damage_bot(i, 999.0, false)
				continue
		if float(b["think"]) <= 0.0:
			b["think"] = rng.randf_range(1.5, 3.5)
			if outside_zone or rng.randf() < 0.55:
				var a := rng.randf_range(0, TAU)
				var r := rng.randf_range(0, zone_radius * 0.75)
				b["target"] = zone_center + Vector3(cos(a) * r, 0, sin(a) * r)
			elif dist_player < 42.0:
				b["target"] = player.global_position + Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7))
			else:
				b["target"] = _random_spawn()
		var target: Vector3 = b["target"]
		var dir := target - node.global_position
		dir.y = 0
		var moving := false
		# Combat: shoot player in range, else occasionally fight other bots
		if not dropping and dist_player < 34.0 and float(b["shoot_cd"]) <= 0.0:
			b["shoot_cd"] = rng.randf_range(0.75, 1.7) / float(b["skill"])
			node.look_at(Vector3(player.global_position.x, node.global_position.y, player.global_position.z), Vector3.UP)
			node.rotation.y += PI
			_play_sfx("shot", clampf(-22.0 + (34.0 - dist_player) * 0.35, -22.0, -9.0))
			_spawn_tracer(node.global_position + Vector3(0, 1.45, 0), player.global_position + Vector3(rng.randf_range(-0.6, 0.6), 1.3, rng.randf_range(-0.6, 0.6)))
			if rng.randf() < clampf((0.62 - dist_player * 0.011) * float(b["skill"]), 0.1, 0.72):
				_damage_player(rng.randf_range(5.0, 11.0) * float(b["skill"]), b["name"], node.global_position)
		elif rng.randf() < delta * 0.012 and _alive_bots() > 3:
			# Bot-vs-bot elimination keeps the match moving
			var victim := rng.randi_range(0, bots.size() - 1)
			if victim != i and bots[victim]["alive"]:
				bots[i] = b
				_damage_bot(victim, 34.0, false)
				continue
		if dir.length() > 1.6:
			moving = true
			var move_dir := dir.normalized()
			if dist_player < 30.0:
				var side := Vector3(-move_dir.z, 0, move_dir.x) * float(b["strafe"])
				move_dir = (move_dir * 0.45 + side * 0.85).normalized() # combat strafe
			var step := move_dir * float(b["speed"]) * delta
			var next := node.global_position + step
			if _inside_obstacle(next, 0.55):
				next = node.global_position + Vector3(-step.z, 0, step.x) # slide around
			node.global_position = Vector3(clampf(next.x, -ARENA_HALF, ARENA_HALF), 0.05, clampf(next.z, -ARENA_HALF, ARENA_HALF))
			if dist_player > 16.0:
				node.rotation.y = atan2(dir.x, dir.z)
		b["phase"] = float(b["phase"]) + delta * (7.0 if moving else 1.5)
		_animate_parts(b["parts"], float(b["phase"]), moving, dist_player < 34.0, delta)
		bots[i] = b

func _update_zone(delta: float) -> void:
	zone_timer -= delta
	if zone_timer <= 0.0 and zone_target_radius > 9.0:
		zone_target_radius = maxf(9.0, zone_target_radius * 0.58)
		zone_timer = 38.0
		_add_feed("⚠ Safe zone shrinking!")
	zone_radius = lerpf(zone_radius, zone_target_radius, delta * 0.045)
	var d := Vector2(player.global_position.x - zone_center.x, player.global_position.z - zone_center.z).length()
	if d > zone_radius:
		zone_label.text = "⚠ OUTSIDE ZONE! Run to the blue circle!"
		_damage_player(delta * 5.0, "the Zone")
	else:
		zone_label.text = "Zone radius %dm • shrink in %ds" % [int(zone_radius), int(maxf(zone_timer, 0.0))]
	# Zone wall visual (transparent blue cylinder, rebuilt cheaply by scaling)
	var wall: MeshInstance3D
	if has_node("ZoneWall"):
		wall = get_node("ZoneWall")
	else:
		wall = MeshInstance3D.new()
		wall.name = "ZoneWall"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 1.0
		mesh.height = 26.0
		mesh.radial_segments = 48
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.5, 1.0, 0.16)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = m
		wall.mesh = mesh
		add_child(wall)
	wall.position = Vector3(zone_center.x, 13, zone_center.z)
	wall.scale = Vector3(zone_radius, 1, zone_radius)

func _update_loot(delta: float) -> void:
	for i in range(loot.size() - 1, -1, -1):
		var node: Node3D = loot[i]["node"]
		node.rotation.y += delta * 2.2
		node.position.y = 0.45 + sin(match_time * 3.0 + float(i)) * 0.1
		if node.global_position.distance_to(player.global_position + Vector3(0, 0.8, 0)) < 1.7:
			var kind: String = loot[i]["kind"]
			match kind:
				"medkit":
					player_hp = minf(100.0, player_hp + 45.0)
					_add_feed("Picked up Medkit (+45 HP)")
				"armor":
					player_armor = minf(50.0, player_armor + 40.0)
					_add_feed("Picked up Armor (+40)")
				"ammo":
					reserve_ammo += 60
					_add_feed("Picked up Ammo (+60)")
				"weapon":
					weapon_idx = rng.randi_range(0, WEAPONS.size() - 1)
					_build_gun(player_parts, weapon_idx)
					ammo_in_mag[weapon_idx] = int(WEAPONS[weapon_idx]["mag"])
					reserve_ammo += 40
					_add_feed("Picked up %s!" % WEAPONS[weapon_idx]["name"])
				"grenade":
					grenades += 2
					_add_feed("Picked up Grenades (+2, press G)")
				"wall":
					desi_walls += 2
					_add_feed("Picked up Desi Walls (+2, press F)")
			_play_sfx("pickup", -8.0)
			node.queue_free()
			loot.remove_at(i)
			_update_hud()
