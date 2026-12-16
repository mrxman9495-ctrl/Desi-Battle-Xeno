extends SceneTree
## Headless smoke test: lobby -> match -> shooting -> damage -> zone.
func _init() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	assert(main.state == "lobby")
	main._select_char(1)
	main._cycle_outfit()
	for ci in range(3): # distinct character builds + all gun models
		var parts = main._make_character(ci)
		assert(parts["root"].get_child_count() > 8)
		for wi in range(5):
			main._build_gun(parts, wi)
	main._toggle_quality() # Medium -> High
	assert(main.quality_level == 2)
	main._toggle_quality() # High -> Low
	assert(main.quality_level == 0)
	main._toggle_quality() # back to Medium
	main._cycle_sensitivity()
	assert(main.sensitivity > 1.0)
	main._on_play()
	await process_frame
	assert(main.state == "waiting") # spawn-island waiting lobby
	assert(main.bots.size() == 19)
	assert(main.loot.size() == 36)
	for i in range(120): # 2 s wandering on the island
		main._process(1.0 / 60.0)
	main.phase_timer = 0.01
	main._process(1.0 / 60.0)
	assert(main.state == "plane")
	assert(main.plane != null)
	assert(main.player_in_plane)
	for i in range(180): # 3 s of flight; early bots exit staggered
		main._process(1.0 / 60.0)
	var exited := 0
	for b in main.bots:
		if not b["in_plane"]:
			exited += 1
	assert(exited >= 3)
	main._jump() # JUMP button -> parachute drop
	assert(main.state == "playing")
	assert(main.dropping)
	for i in range(600): # plane finishes, all bots exit + land
		main._process(1.0 / 60.0)
	var still_in_plane := 0
	for b in main.bots:
		if b["in_plane"]:
			still_in_plane += 1
	assert(still_in_plane == 0)
	main.player_hp = 100.0 # survive idle sim; bots shoot a stationary player
	# Simulate ~6 seconds of gameplay
	for i in range(360):
		main._process(1.0 / 60.0)
		if i % 30 == 0:
			main.firing_held = true
			main._shoot()
			main.firing_held = false
	# Force a kill + player damage + reload paths
	main._damage_bot(0, 999.0, true)
	assert(main.kills >= 1)
	main._damage_player(10.0, "Test")
	main._start_reload()
	main._finish_reload()
	main._switch_weapon()
	main._shoot()
	# New systems: all 5 weapons, Desi Wall, grenade, drop landing
	for wi in range(5):
		main.weapon_idx = wi
		main.fire_cooldown = 0.0
		main._shoot()
	main.dropping = false
	var walls_before = main.desi_walls
	main._deploy_wall()
	assert(main.desi_walls == walls_before - 1)
	var gren_before = main.grenades
	main._throw_grenade()
	assert(main.grenades == gren_before - 1)
	for i in range(140):
		main._process(1.0 / 60.0)
	assert(main.projectiles.is_empty())
	print("SIM_TEST_OK state=", main.state, " exited_bots=", exited, " alive_bots=", main._alive_bots(), " kills=", main.kills, " hp=", main.player_hp, " zone=", main.zone_radius)
	quit(0)
