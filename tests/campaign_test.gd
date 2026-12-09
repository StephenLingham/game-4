extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Rules = preload("res://scripts/consts.gd")
const CampaignScene := preload("res://campaign.tscn")

var game: Campaign
var save_path := "user://campaign_test_%d.cfg" % Time.get_ticks_usec()
var failures: Array[String] = []
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()

func _run() -> void:
	seed(847)
	game = CampaignScene.instantiate()
	game.progress_path = save_path
	root.add_child(game)
	current_scene = game
	await _frames(8)
	_expect(game.arena == Campaign.ARMORY and game.world.gates.size() == 4, "starts in a square hub with four gates")
	_expect(game.open_arenas == 1 and game.equipped == 0 and game.costs_remaining[0] == 0, "only the north gate and Zap start unlocked")
	_expect(game.player.camera.global_position.distance_to(game.player.global_position) > 3.0 and game.player.avatar.visible, "camera follows outside the player")
	await _snapshot("armory")
	await _walk("move_right", 160, func() -> bool: return game.arena != Campaign.ARMORY)
	_expect(game.arena == Campaign.ARMORY and game.player.position.x < Rules.ARMORY_HALF, "the locked east door blocks the player")
	game.player.position = Vector3(0, 0.04, 6.8)
	game.player.velocity = Vector3.ZERO

	await _walk("move_forward", 240, func() -> bool: return game.menu == Campaign.Menu.LOADOUT)
	_expect(game.arena == 0 and game.hud.actions.size() == 1, "walking through the north door offers only Zap")
	game.hud.choose_option(0)
	await _frames(165)
	_expect(game.kills > 0 and game.balances[0] == 0, "Zap kills automatically and crystals are earned by collection")
	await _snapshot("verdant_ruins")

	# Play through the first boss with regular movement, projectiles and pickups.
	var furthest_level := 1
	for tick in 60 * 150:
		if game.boss_defeated and game.balances[0] >= Rules.WEAPONS[1].cost:
			break
		if game.menu == Campaign.Menu.LEVEL_UP:
			furthest_level = maxi(furthest_level, game.level)
			game.hud.choose_option(0)
		if game.arena != 0:
			break
		_move_towards_best_pickup()
		await physics_frame
	_release_movement()
	_expect(game.boss_defeated, "the starter weapon can beat the first arena boss")
	_expect(furthest_level > 1 and game.balances[0] >= Rules.WEAPONS[1].cost and game.balances[1] == 0, "green crystals and XP come from first-arena drops")
	_expect(game.open_arenas == 2, "beating the first boss unlocks exactly Arena 2")
	if game.menu == Campaign.Menu.LEVEL_UP:
		game.hud.choose_option(0)
	if game.arena != 0:
		_finish()
		return

	var greens := game.balances[0]
	game.player.position = Vector3(0, 0.04, Rules.CAMPAIGN_ARENA_HALF - 3.0)
	await _walk("move_back", 80, func() -> bool: return game.arena == Campaign.ARMORY)
	_expect(game.arena == Campaign.ARMORY and game.level == 1 and game.xp == 0, "walking through the return gate resets the arena level")
	_expect(game.damage_multiplier == 1.0 and game.balances[0] == greens, "run upgrades reset and green crystals carry back to the shop")

	game.player.position = game.world.PAD_POSITIONS[2] + Vector3.UP * 0.04
	await _frames(45)
	_expect(game.balances[0] == greens and game.costs_remaining[2] == Rules.WEAPONS[2].cost, "Arcane Bolt remains gated behind Fireball")
	game.player.position = game.world.PAD_POSITIONS[1] + Vector3.UP * 0.04
	await _frames(43)
	var partial := game.costs_remaining[1]
	_expect(partial > 0 and partial < Rules.WEAPONS[1].cost, "standing on Fireball's square pays gradually")
	_expect(game.purse_label.visible and game.purse_label.text == "◆ %d" % game.balances[0], "the animated overhead counter tracks the crystal balance")
	_expect(game.world.pad_counts[1].text == str(partial), "the floor count decreases with each payment")
	await _snapshot("crystal_payment")
	game.player.position = Vector3(0, 0.04, 0)
	await _frames(24)
	_expect(game.costs_remaining[1] == partial, "leaving the square stops payments")
	game.player.position = game.world.PAD_POSITIONS[1] + Vector3.UP * 0.04
	await _frames(175)
	_expect(game.costs_remaining[1] == 0 and game.balances[0] == greens - Rules.WEAPONS[1].cost, "Fireball unlocks for its exact cost")

	game.player.position = Vector3(Rules.ARMORY_HALF - 1.4, 0.04, 0)
	await _walk("move_right", 80, func() -> bool: return game.menu == Campaign.Menu.LOADOUT)
	_expect(game.arena == 1 and game.hud.actions.size() == 2, "the east gate offers Zap and the purchased Fireball")
	await _snapshot("arena_loadout")
	game.hud.choose_option(1)
	for tick in 60 * 20:
		if game.balances[1] > 0:
			break
		if game.menu == Campaign.Menu.LEVEL_UP:
			game.hud.choose_option(0)
		_move_towards_best_pickup()
		await physics_frame
	_release_movement()
	_expect(game.equipped == 1 and game.balances[1] > 0 and game.balances[0] == greens - Rules.WEAPONS[1].cost, "Arena 2 yields blue crystals while Fireball is equipped")

	var restarted := CampaignScene.instantiate() as Campaign
	restarted.progress_path = save_path
	restarted._load_progress()
	_expect(restarted.open_arenas == 2 and restarted.costs_remaining[1] == 0 and restarted.equipped == 1 and restarted.balances == game.balances, "arena, weapon, loadout and crystal progress reload from disk")
	restarted.free()
	await _test_later_weapons()
	_finish()

func _test_later_weapons() -> void:
	if game.menu != Campaign.Menu.CLOSED:
		game._close_menu()
	game._queue_region(Campaign.ARMORY)
	await _frames(5)
	# Isolate the later price tiers from the first run's variable earnings.
	game.balances[0] = Rules.WEAPONS[2].cost + 13
	game.balances[1] = Rules.WEAPONS[3].cost
	game.player.position = game.world.PAD_POSITIONS[2] + Vector3.UP * 0.04
	await _frames(300)
	_expect(game.costs_remaining[2] == 0 and game.balances[0] == 13, "Arcane Bolt unlocks using green crystals")
	game.player.position = game.world.PAD_POSITIONS[3] + Vector3.UP * 0.04
	await _frames(255)
	_expect(game.costs_remaining[3] == 0 and game.balances[0] == 13 and game.balances[1] == 0, "Frost Shard accepts only blue crystals")
	game._queue_region(0)
	await _frames(5)
	_expect(game.hud.actions.size() == 4, "the loadout includes every unlocked weapon")
	game.hud.choose_option(1)
	await _test_shot(0, 1)
	await _test_shot(1, 2)
	await _test_shot(2, 3)

func _test_shot(weapon_index: int, expected_kills: int) -> void:
	game.wave_clock = 100.0
	game.fire_clock = 100.0
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	await _frames(2)
	var start := game.player.position + Vector3(0, 0, -8)
	for x in [0.0, 2.4, 5.2]:
		var enemy := game._spawn_enemy(start + Vector3.RIGHT * x, 0.0)
		enemy.move_speed = 0.0
	await _frames(54)
	var previous := game.kills
	game.equipped = weapon_index
	game.fire_clock = 0.0
	await _frames(2)
	game.fire_clock = 100.0
	await _frames(50)
	_expect(game.kills - previous == expected_kills, "%s hits %d enemies in one shot" % [Rules.WEAPONS[weapon_index].name, expected_kills])

func _move_towards_best_pickup() -> void:
	var nearest: Node3D
	var cost := INF
	for pickup in get_nodes_in_group("pickups"):
		if pickup.is_queued_for_deletion():
			continue
		var distance: float = game.player.position.distance_to(pickup.position)
		if distance < cost:
			cost = distance
			nearest = pickup
	var direction := Vector2.ZERO
	if nearest:
		var offset := nearest.position - game.player.position
		if absf(nearest.position.x) > game.world.GATE_HALF_WIDTH or nearest.position.z < Rules.CAMPAIGN_ARENA_HALF - 2:
			direction = Vector2(offset.x, offset.z).normalized()
	_set_movement(direction)

func _walk(action: StringName, frames: int, until: Callable) -> void:
	Input.action_press(action)
	for frame in frames:
		await physics_frame
		if until.call():
			break
	Input.action_release(action)

func _set_movement(direction: Vector2) -> void:
	_release_movement()
	if absf(direction.x) > 0.05:
		Input.action_press("move_left" if direction.x < 0 else "move_right", absf(direction.x))
	if absf(direction.y) > 0.05:
		Input.action_press("move_forward" if direction.y < 0 else "move_back", absf(direction.y))

func _release_movement() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(action)

func _frames(count: int) -> void:
	for index in count:
		await physics_frame

func _snapshot(name: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.testdata")
	root.get_texture().get_image().save_png("res://.testdata/campaign_%s.png" % name)

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
		push_error(description)

func _finish() -> void:
	DirAccess.remove_absolute(save_path)
	if failures.is_empty():
		print("Campaign test passed")
	quit(0 if failures.is_empty() else 1)
