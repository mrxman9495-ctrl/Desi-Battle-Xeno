extends Node3D
## DESI BATTLE by XENO — offline 3D battle royale prototype (Godot 4.x).
## Everything (lobby, Bangladesh village map, characters, bots, HUD) is built
## from code with primitive/procedural original assets, so there are no broken
## scene references and no copyrighted assets. 1 player + 19 AI bots, TPS.

const MinimapScript := preload("res://scripts/minimap.gd")
const JoystickScript := preload("res://scripts/joystick.gd")

const ARENA_HALF := 60.0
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
	{"name": "Desi Rifle", "damage": 16.0, "rate": 0.14, "mag": 30, "range": 90.0, "pellets": 1, "spread": 0.012},
	{"name": "Gram Shotgun", "damage": 11.0, "rate": 0.85, "mag": 6, "range": 32.0, "pellets": 6, "spread": 0.05},
]

var rng := RandomNumberGenerator.new()
var state := "lobby" # lobby | playing | ended
var selected_char := 0
var outfit_idx := 0
var player_name := "XENO Player"
var coins := 1250
var diamonds := 25
var quality_low := true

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
var ammo_in_mag := [30, 6]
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
var zone_radius := 85.0
var zone_target_radius := 85.0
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

func _ready() -> void:
	rng.randomize()
	_setup_environment()
	_build_world()
	_build_ui()
	_enter_lobby()

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.72, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.9)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.82, 0.92)
	env.fog_density = 0.004
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = not quality_low
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 260.0
	add_child(camera)

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat(c)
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

func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.material = mat(c)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func sphere(parent: Node3D, pos: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	mesh.material = mat(c)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_world() -> void:
	world = Node3D.new()
	add_child(world)
	# Ground + collision
	box(world, Vector3(0, -0.5, 0), Vector3(ARENA_HALF * 2 + 40, 1, ARENA_HALF * 2 + 40), Color(0.32, 0.58, 0.25), true)
	obstacles.clear() # ground is not an obstacle for bots
	# Paddy fields (checker of greens/yellow)
	for i in range(5):
		for j in range(3):
			var c := Color(0.45, 0.72, 0.2) if (i + j) % 2 == 0 else Color(0.72, 0.78, 0.3)
			box(world, Vector3(-48 + i * 11, 0.03, 34 + j * 9), Vector3(10.4, 0.06, 8.4), c)
	# Village roads (cross)
	box(world, Vector3(0, 0.04, 0), Vector3(ARENA_HALF * 2, 0.08, 5), Color(0.45, 0.36, 0.25))
	box(world, Vector3(0, 0.04, 0), Vector3(5, 0.08, ARENA_HALF * 2), Color(0.48, 0.38, 0.27))
	# River + pond + bridge
	box(world, Vector3(38, 0.05, 0), Vector3(7, 0.1, ARENA_HALF * 2), Color(0.15, 0.45, 0.75))
	cyl(world, Vector3(-38, 0.06, -34), 9.0, 0.12, Color(0.18, 0.5, 0.78))
	box(world, Vector3(38, 0.35, 0), Vector3(9, 0.35, 4.5), Color(0.5, 0.35, 0.2), true)
	# Houses: walls + tin roof (prism approximated by rotated box pair)
	var house_spots := [Vector2(-18, -16), Vector2(-30, 8), Vector2(-12, 20), Vector2(14, -22), Vector2(24, 14), Vector2(-44, -8), Vector2(12, 30), Vector2(-24, -38), Vector2(48, -30), Vector2(50, 26), Vector2(-50, 22), Vector2(20, -44)]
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
	for i in range(70):
		var p := Vector3(rng.randf_range(-ARENA_HALF, ARENA_HALF), 0, rng.randf_range(-ARENA_HALF, ARENA_HALF))
		if absf(p.x) < 5.0 or absf(p.z) < 5.0 or absf(p.x - 38.0) < 6.0:
			continue
		if i % 3 == 0: # bamboo cluster
			for k in range(3):
				cyl(world, p + Vector3(rng.randf_range(-0.5, 0.5), 2.6, rng.randf_range(-0.5, 0.5)), 0.09, 5.2, Color(0.35, 0.65, 0.3))
		else: # tree
			cyl(world, p + Vector3(0, 1.4, 0), 0.28, 2.8, Color(0.4, 0.28, 0.16))
			sphere(world, p + Vector3(0, 3.6, 0), rng.randf_range(1.4, 2.1), Color(0.16, 0.48, 0.2))
	# Haystacks + crates (cover)
	for i in range(16):
		var p := Vector3(rng.randf_range(-52, 52), 0, rng.randf_range(-52, 52))
		if i % 2 == 0:
			cyl(world, p + Vector3(0, 0.9, 0), 1.3, 1.8, Color(0.82, 0.68, 0.3))
		else:
			box(world, p + Vector3(0, 0.7, 0), Vector3(1.4, 1.4, 1.4), Color(0.55, 0.4, 0.24), true)
	# Boundary fence posts
	for i in range(-6, 7):
		cyl(world, Vector3(i * 10, 0.8, -ARENA_HALF), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(i * 10, 0.8, ARENA_HALF), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(-ARENA_HALF, 0.8, i * 10), 0.12, 1.6, Color(0.45, 0.32, 0.2))
		cyl(world, Vector3(ARENA_HALF, 0.8, i * 10), 0.12, 1.6, Color(0.45, 0.32, 0.2))

func _make_house(p: Vector2, wall: Color, idx: int) -> void:
	var w := rng.randf_range(6.0, 9.0)
	var d := rng.randf_range(5.0, 7.0)
	var h := 3.2
	box(world, Vector3(p.x, h * 0.5, p.y), Vector3(w, h, d), wall, true)
	# Tin roof: two slanted slabs
	for s in [-1.0, 1.0]:
		var roof := box(world, Vector3(p.x, h + 0.85, p.y + s * d * 0.24), Vector3(w + 1.0, 0.14, d * 0.62), Color(0.55, 0.58, 0.62) if idx % 2 == 0 else Color(0.65, 0.3, 0.22))
		roof.rotation.x = s * 0.62
	# Door + windows (dark insets)
	box(world, Vector3(p.x, 1.05, p.y + d * 0.5 + 0.03), Vector3(1.1, 2.1, 0.08), Color(0.3, 0.2, 0.12))
	box(world, Vector3(p.x - w * 0.28, 1.9, p.y + d * 0.5 + 0.03), Vector3(1.0, 1.0, 0.08), Color(0.15, 0.25, 0.35))
	box(world, Vector3(p.x + w * 0.28, 1.9, p.y + d * 0.5 + 0.03), Vector3(1.0, 1.0, 0.08), Color(0.15, 0.25, 0.35))

func _make_character(char_idx: int, shirt_override: Color = Color(0, 0, 0, 0)) -> Dictionary:
	var cfg: Dictionary = CHARACTERS[char_idx % CHARACTERS.size()]
	var shirt: Color = shirt_override if shirt_override.a > 0.0 else cfg["shirt"]
	var root := Node3D.new()
	var parts := {}
	# Legs with hip pivots
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.16, 0.95, 0)
		root.add_child(hip)
		box(hip, Vector3(0, -0.42, 0), Vector3(0.24, 0.85, 0.28), cfg["pants"])
		box(hip, Vector3(0, -0.9, 0.06), Vector3(0.26, 0.12, 0.42), Color(0.12, 0.12, 0.12))
		parts["leg_l" if side < 0 else "leg_r"] = hip
	# Torso
	box(root, Vector3(0, 1.32, 0), Vector3(0.62, 0.78, 0.36), shirt)
	box(root, Vector3(0, 1.02, 0), Vector3(0.58, 0.16, 0.34), cfg["pants"])
	# Arms with shoulder pivots
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.4, 1.62, 0)
		root.add_child(sh)
		box(sh, Vector3(0, -0.3, 0), Vector3(0.2, 0.62, 0.22), shirt)
		sphere(sh, Vector3(0, -0.66, 0), 0.11, cfg["skin"])
		parts["arm_l" if side < 0 else "arm_r"] = sh
	# Head + hair (NILA gets longer hair)
	sphere(root, Vector3(0, 1.98, 0), 0.27, cfg["skin"])
	var hair := sphere(root, Vector3(0, 2.1, -0.04), 0.285, cfg["hair"])
	hair.scale = Vector3(1, 0.78, 1)
	if char_idx == 1:
		box(root, Vector3(0, 1.78, -0.24), Vector3(0.44, 0.7, 0.14), cfg["hair"])
	# Simple gun in right hand area
	var gun := Node3D.new()
	gun.position = Vector3(0.28, 1.42, 0.34)
	root.add_child(gun)
	box(gun, Vector3(0, 0, 0.18), Vector3(0.09, 0.14, 0.62), Color(0.1, 0.1, 0.12))
	box(gun, Vector3(0, -0.14, 0.05), Vector3(0.08, 0.2, 0.1), Color(0.35, 0.22, 0.12))
	parts["gun"] = gun
	parts["root"] = root
	return parts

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
	_button(lobby_ui, "Inventory", Vector2(1030, 262), Vector2(120, 46), func() -> void: _show_info("INVENTORY\nWeapons: Desi Rifle, Gram Shotgun\nLoot in match: Medkit, Armor, Ammo, Weapon+"))
	_button(lobby_ui, "Settings", Vector2(1030, 318), Vector2(120, 46), _toggle_quality)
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
	_button(hud, "JUMP", Vector2(940, 450), Vector2(110, 70), _jump)
	_button(hud, "CROUCH", Vector2(820, 540), Vector2(110, 70), func() -> void: crouching = not crouching, 18)
	_button(hud, "RELOAD", Vector2(820, 450), Vector2(110, 70), _start_reload, 18)
	_button(hud, "WEAPON", Vector2(1080, 400), Vector2(150, 60), _switch_weapon, 20)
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

func _toggle_quality() -> void:
	quality_low = not quality_low
	sun.shadow_enabled = not quality_low
	_show_info("SETTINGS\nGraphics: %s\nLow = shadows off, best for Galaxy A07 / low-end phones (30 FPS target).\nHigh = shadows on." % ("LOW" if quality_low else "HIGH"))
	_refresh_lobby_status()

func _refresh_lobby_status() -> void:
	lobby_status.text = "%s  •  Lv.12  XP 3400/5000  Rank: Elite\n🪙 %d   💎 %d   Character: %s   Graphics: %s" % [player_name, coins, diamonds, CHARACTERS[selected_char]["name"], "Low" if quality_low else "High"]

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

func _random_spawn() -> Vector3:
	for attempt in range(40):
		var p := Vector3(rng.randf_range(-52, 52), 0.2, rng.randf_range(-52, 52))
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
	state = "playing"
	lobby_ui.visible = false
	hud.visible = true
	end_panel.visible = false
	player_hp = 100.0
	player_armor = 0.0
	kills = 0
	weapon_idx = 0
	ammo_in_mag = [30, 6]
	reserve_ammo = 90
	zone_center = Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-15, 15))
	zone_radius = 85.0
	zone_target_radius = 85.0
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
	player.position = _random_spawn()
	add_child(player)
	cam_yaw = rng.randf_range(0, TAU)
	# Bots
	for i in range(BOT_COUNT):
		var parts := _make_character(i % 3)
		var node: Node3D = parts["root"]
		node.position = _random_spawn()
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
		bots.append({"node": node, "parts": parts, "hp": 100.0, "alive": true, "target": _random_spawn(), "shoot_cd": rng.randf_range(1.0, 3.0), "name": BOT_NAMES[i], "phase": rng.randf_range(0, TAU), "speed": rng.randf_range(2.6, 4.0), "think": rng.randf_range(0.0, 2.0)})
	# Loot: medkits, armor, ammo, weapon+
	var kinds := ["medkit", "armor", "ammo", "weapon"]
	var loot_colors := {"medkit": Color(0.9, 0.15, 0.15), "armor": Color(0.2, 0.4, 0.9), "ammo": Color(0.9, 0.7, 0.15), "weapon": Color(0.6, 0.15, 0.8)}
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
	_add_feed("Match started! 20 players — Booyah or lobby 😎")
	_update_hud()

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

func _jump() -> void:
	if state == "playing" and player and player.is_on_floor():
		player.velocity.y = 8.5

func _switch_weapon() -> void:
	weapon_idx = (weapon_idx + 1) % WEAPONS.size()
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
	var w: Dictionary = WEAPONS[weapon_idx]
	if fire_cooldown > 0.0 or reload_timer > 0.0:
		return
	if ammo_in_mag[weapon_idx] <= 0:
		_start_reload()
		return
	ammo_in_mag[weapon_idx] -= 1
	fire_cooldown = float(w["rate"])
	var from := camera.global_position
	for pellet in range(int(w["pellets"])):
		var dir := -camera.global_transform.basis.z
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
	var length := a.distance_to(b)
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
	if float(b["hp"]) <= 0.0:
		b["alive"] = false
		bots[idx] = b
		var node: Node3D = b["node"]
		node.rotation.x = -PI * 0.5
		node.position.y = 0.35
		if by_player:
			kills += 1
			_add_feed("You eliminated %s  (Kills: %d)" % [b["name"], kills])
		else:
			_add_feed("%s was eliminated" % b["name"])
		_check_end()
	_update_hud()

func _damage_player(dmg: float, source: String) -> void:
	if state != "playing":
		return
	var absorbed := minf(player_armor, dmg * 0.6)
	player_armor -= absorbed
	player_hp -= (dmg - absorbed)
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

func _unhandled_input(event: InputEvent) -> void:
	if state == "lobby":
		if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			lobby_yaw -= (event as InputEventMouseMotion).relative.x * 0.01
		if event is InputEventScreenDrag:
			lobby_yaw -= (event as InputEventScreenDrag).relative.x * 0.01
	elif state == "playing":
		if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			var rel := (event as InputEventMouseMotion).relative
			cam_yaw -= rel.x * 0.005
			cam_pitch = clampf(cam_pitch - rel.y * 0.005, -0.9, 0.55)
		if event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.position.x > 420.0: # right side = camera
				cam_yaw -= drag.relative.x * 0.006
				cam_pitch = clampf(cam_pitch - drag.relative.y * 0.006, -0.9, 0.55)
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				firing_held = mb.pressed
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				aiming = mb.pressed
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).keycode
			if k == KEY_SPACE:
				_jump()
			elif k == KEY_R:
				_start_reload()
			elif k == KEY_1:
				weapon_idx = 0; _update_hud()
			elif k == KEY_2:
				weapon_idx = 1; _update_hud()
			elif k == KEY_C:
				crouching = not crouching
			elif k == KEY_Q:
				_switch_weapon()
			elif k == KEY_ESCAPE:
				_enter_lobby()

func _process(delta: float) -> void:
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
	if state != "playing" and state != "ended":
		return
	# Tracers + hitmarker fade
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["ttl"] = float(tracers[i]["ttl"]) - delta
		if float(tracers[i]["ttl"]) <= 0.0:
			(tracers[i]["node"] as Node).queue_free()
			tracers.remove_at(i)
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
	_update_player(delta)
	_update_bots(delta)
	_update_zone(delta)
	_update_loot(delta)
	# Minimap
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
	if joystick and (joystick.get("value") as Vector2).length() > 0.12:
		input_vec = joystick.get("value")
	input_vec = input_vec.limit_length(1.0)
	var speed := 6.2
	if Input.is_key_pressed(KEY_SHIFT):
		speed = 8.6
	if crouching:
		speed = 3.0
	if aiming:
		speed = 3.4
	var basis_yaw := Basis(Vector3.UP, cam_yaw)
	var move := (basis_yaw * Vector3(input_vec.x, 0, input_vec.y))
	if move.length() > 0.01:
		move = move.normalized() * speed * minf(1.0, input_vec.length() + 0.25)
	player.velocity.x = move.x
	player.velocity.z = move.z
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	elif player.velocity.y < 0.0:
		player.velocity.y = -1.0
	player.move_and_slide()
	player.position.x = clampf(player.position.x, -ARENA_HALF, ARENA_HALF)
	player.position.z = clampf(player.position.z, -ARENA_HALF, ARENA_HALF)
	# Face camera direction (TPS shooter style)
	player.rotation.y = cam_yaw + PI
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.6
	if moving:
		walk_phase += delta * speed * 1.7
	_animate_parts(player_parts, walk_phase, moving, aiming or firing_held, delta)
	(player_parts["root"] as Node3D).scale.y = 0.72 if crouching else 1.0
	# TPS camera with shoulder offset; AIM zooms in
	var dist := 3.2 if aiming else 6.5
	camera.fov = lerpf(camera.fov, 46.0 if aiming else 62.0, delta * 8.0)
	var head := player.global_position + Vector3(0, 1.9, 0)
	var cam_basis := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	var desired := head + cam_basis * Vector3(0.9, 0.35, dist)
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 14.0)) if match_time > 0.05 else desired
	camera.look_at(head + cam_basis * Vector3(0, 0, -12), Vector3.UP)

func _update_bots(delta: float) -> void:
	for i in range(bots.size()):
		var b: Dictionary = bots[i]
		if not b["alive"]:
			continue
		var node: Node3D = b["node"]
		b["think"] = float(b["think"]) - delta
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
		if dist_player < 34.0 and float(b["shoot_cd"]) <= 0.0:
			b["shoot_cd"] = rng.randf_range(0.9, 1.8)
			node.look_at(Vector3(player.global_position.x, node.global_position.y, player.global_position.z), Vector3.UP)
			node.rotation.y += PI
			_spawn_tracer(node.global_position + Vector3(0, 1.45, 0), player.global_position + Vector3(rng.randf_range(-0.6, 0.6), 1.3, rng.randf_range(-0.6, 0.6)))
			if rng.randf() < clampf(0.62 - dist_player * 0.011, 0.16, 0.6):
				_damage_player(rng.randf_range(5.0, 11.0), b["name"])
		elif rng.randf() < delta * 0.012 and _alive_bots() > 3:
			# Bot-vs-bot elimination keeps the match moving
			var victim := rng.randi_range(0, bots.size() - 1)
			if victim != i and bots[victim]["alive"]:
				bots[i] = b
				_damage_bot(victim, 34.0, false)
				continue
		if dir.length() > 1.6:
			moving = true
			var step := dir.normalized() * float(b["speed"]) * delta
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
					weapon_idx = 1
					ammo_in_mag[1] = 6
					_add_feed("Picked up Gram Shotgun!")
			node.queue_free()
			loot.remove_at(i)
			_update_hud()
