extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Rules = preload("res://scripts/consts.gd")

var game: Campaign
var mode := "runner"
var stage := 0
var random_seed := 1337
var capture := false
var bought := false
var lowest := 100.0
var peak := 0
var next_report := 60
var movement := Vector2.ZERO
var pick_order := ["damage", "count", "orbs", "rate", "spin", "radius", "size", "bounces", "slow", "push", "crit"]

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--arena="):
			stage = clampi(int(arg.get_slice("=", 1)) - 1, 0, Rules.ARENAS.size() - 1)
		elif arg.begins_with("--seed="):
			random_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--pilot="):
			mode = arg.get_slice("=", 1)
		elif arg == "--bought":
			bought = true
		elif arg == "--capture":
			capture = true
	_run.call_deferred()

func _run() -> void:
	seed(random_seed)
	game = load("res://campaign.tscn").instantiate()
	game.progress_path = "user://spellgarden_playtest_%d_%d_%d.cfg" % [stage, random_seed, Time.get_ticks_usec()]
	root.add_child(game)
	current_scene = game
	await physics_frame
	var loadouts := [[0, 1] if bought else [0], [0, 1, 2, 4], [1, 2, 3, 7], [6, 7, 8, 9] if bought else [1, 3, 5, 9]]
	for index in loadouts[stage]:
		game.costs_remaining[index] = 0
	game.equipped.assign(loadouts[stage])
	game._queue_region(Campaign.PORTAL_HALL)
	await _frames(5)
	game._queue_region(stage)
	await _frames(5)
	game._start_arena()
	print("Arena %d / seed %d / %s" % [stage + 1, random_seed, mode])
	for tick in 60 * (int(Rules.CAMPAIGN_DURATION) + 5):
		if game.menu == Campaign.Menu.RESULTS:
			break
		if game.menu == Campaign.Menu.LEVEL_UP:
			if capture:
				await _shot("upgrade")
				capture = false
			_choose_upgrade()
		lowest = minf(lowest, game.health)
		if tick % 12 == 0:
			peak = maxi(peak, get_node_count_in_group("enemies"))
			_drive()
		if game.elapsed + 0.01 >= next_report:
			_report()
			next_report += 60
		await physics_frame
	_set_input(Vector2.ZERO)
	lowest = minf(lowest, game.health)
	_report()
	print("RESULT %s | peak %d | low %.1f | guardian %s | ranks %s" % ["WIN" if game.won else "LOSS", peak, lowest, game.boss_defeated, game.spellbook.spells.map(func(spell: Dictionary) -> int: return spell.level)])
	DirAccess.remove_absolute(game.progress_path)
	quit(0 if game.menu == Campaign.Menu.RESULTS else 1)

func _choose_upgrade() -> void:
	var index := 0
	var best := -INF
	for option in game.pending_upgrades.size():
		var offer := game.pending_upgrades[option]
		var priority := float(pick_order.size() - pick_order.find(offer.stat))
		if offer.stat == "damage":
			priority += 1.35 / (1.0 + 0.13 * float(offer.spell.stats.damage))
		if priority > best:
			best = priority
			index = option
	game.hud.choose_option(index)

func _drive() -> void:
	if mode == "idle":
		return
	var origin := Vector2(game.player.position.x, game.player.position.z)
	var loot := Vector2.ZERO
	var nearest_pickup := INF
	var nearest_enemy := INF
	var forces := Vector2.ZERO
	var enemies := get_nodes_in_group("enemies")
	for pickup in get_nodes_in_group("pickups"):
		var delta := Vector2(pickup.position.x, pickup.position.z) - origin
		if delta.length_squared() < nearest_pickup:
			loot = delta
			nearest_pickup = delta.length_squared()
	for enemy in enemies:
		if enemy.defeated:
			continue
		var delta := origin - Vector2(enemy.position.x, enemy.position.z)
		var distance := delta.length()
		nearest_enemy = minf(nearest_enemy, distance)
		forces += delta.normalized() * maxf(0.0, (10.0 - distance) / 10.0)
	if mode == "collector":
		_set_input(loot.normalized() if nearest_pickup < INF else -origin.normalized() * 0.45)
		return
	var attraction := loot.normalized() * 1.1
	if nearest_pickup == INF:
		var tangent := origin.orthogonal().normalized()
		attraction = tangent * 0.7 - origin.normalized() * (origin.length() - 16.0) / 13.0
	var edge := Rules.CAMPAIGN_ARENA_HALF - 8.0
	var walls := Vector2(
		-signf(origin.x) * maxf(0.0, absf(origin.x) - edge) * 0.45,
		-signf(origin.y) * maxf(0.0, absf(origin.y) - edge) * 0.45)
	var wish := attraction + forces * 1.20 + walls
	if nearest_enemy < 4.25:
		wish = forces * 1.6 + walls * 1.1 + attraction * 0.28
	if nearest_enemy > 9.0 and nearest_pickup < 5.5:
		wish *= 0.2
	if mode == "cautious" and nearest_enemy < 8.0:
		wish = _escape_direction(origin, wish, enemies)
	movement = movement.lerp(wish.limit_length(), 0.75)
	_set_input(movement)
	Input.action_release("dash")
	if nearest_enemy < 2.6 and movement.length() > 0.5 and game.player.dash_cooldown <= 0.0:
		game.player.rotation.y = atan2(-movement.x, -movement.y)
		_set_input(Vector2(0, -1))
		Input.action_press("dash")

func _escape_direction(origin: Vector2, wish: Vector2, enemies: Array[Node]) -> Vector2:
	var best := -INF
	var chosen := Vector2.ZERO
	for index in 12:
		var direction := Vector2.from_angle(float(index) * TAU / 12.0)
		var end := origin + direction * 5.4
		if maxf(absf(end.x), absf(end.y)) >= Rules.CAMPAIGN_ARENA_HALF - 1.2:
			continue
		var clearance := 11.0
		for enemy in enemies:
			if enemy.defeated:
				continue
			var predicted := Vector2(enemy.position.x, enemy.position.z) + Vector2(enemy.velocity.x, enemy.velocity.z) * 0.42
			var approach := Geometry2D.get_closest_point_to_segment(predicted, origin + direction * 2.4, end)
			clearance = minf(clearance, predicted.distance_to(approach))
		var score := clearance + direction.dot(wish.normalized()) * 1.3 - end.length() * 0.07
		if score > best:
			best = score
			chosen = direction
	return chosen

func _set_input(direction: Vector2) -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(action)
	var rotated := direction.rotated(game.player.rotation.y)
	if absf(rotated.x) > 0.04:
		Input.action_press("move_left" if rotated.x < 0.0 else "move_right", absf(rotated.x))
	if absf(rotated.y) > 0.04:
		Input.action_press("move_forward" if rotated.y < 0.0 else "move_back", absf(rotated.y))

func _report() -> void:
	print("%.2fs | HP %.1f | level %d | kills %d | crystals %d | alive %d" % [game.elapsed, game.health, game.level, game.kills, game.run_crystals, get_node_count_in_group("enemies")])

func _frames(count: int) -> void:
	for tick in count:
		await physics_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.testdata/spellgarden_%s.png" % label)
