extends SceneTree

const Campaign = preload("res://scripts/campaign.gd")
const Rules = preload("res://scripts/consts.gd")
const Spellbook = preload("res://scripts/spellbook.gd")
const Shot = preload("res://scripts/spell_shot.gd")
const Enemy = preload("res://scripts/enemy.gd")

var game: Campaign
var save_path := "user://spellgarden_test_%d.cfg" % Time.get_ticks_usec()
var failures: Array[String] = []
var capture := false

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	_run.call_deferred()

func _run() -> void:
	seed(847)
	game = load("res://campaign.tscn").instantiate()
	game.progress_path = save_path
	root.add_child(game)
	current_scene = game
	await _frames(8)
	_expect(game.arena == Campaign.ARMORY and game.world.gates.size() == 1 and game.world.pad_counts.size() == 10, "the Spell Shop has ten tiles and a Portal Hall exit")
	_expect(game.equipped == [0] and game.open_arenas == 1, "new games start with Zap and one arena")
	await _snapshot("shop")
	await _walk("move_forward", 330, func() -> bool: return game.arena == Campaign.PORTAL_HALL)
	_expect(game.arena == Campaign.PORTAL_HALL and game.world.gates.size() == 4 and game.world.pad_counts.is_empty(), "the Portal Hall is a separate room with four arena portals")
	await _snapshot("portals")
	await _walk("move_forward", 260, func() -> bool: return game.menu == Campaign.Menu.LOADOUT)
	_expect(game.arena == 0 and game.hud.actions.size() == 3, "the north portal opens the starter loadout")
	game._start_arena()
	await _frames(195)
	_expect(game.elapsed > 3.0 and game.kills > 0, "Zap fires automatically in the first arena")
	await _snapshot("verdant")
	await _test_progression()
	await _test_shop()
	await _test_spells()
	await _test_timing_and_crystals()
	await _test_save()
	_finish()

func _test_progression() -> void:
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	game.wave_clock = 300.0
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(3)
	_expect(game.menu == Campaign.Menu.LEVEL_UP and game.hud.actions.size() == 3 and paused, "XP pauses the arena with three spell upgrade cards")
	_expect(is_instance_valid(game.hud.stats_panel), "the upgrade screen shows current spell stats")
	await _snapshot("upgrade")
	if capture:
		var original_scale := root.content_scale_size
		var original_size := root.size
		root.content_scale_size = Vector2i(640, 720)
		root.size = Vector2i(640, 720)
		await _frames(6)
		_expect(game.hud.panels.vertical, "the upgrade screen stacks its stats at narrow widths")
		await _snapshot("upgrade_narrow")
		root.content_scale_size = original_scale
		root.size = original_size
		await _frames(6)
	var before := game.elapsed
	await _frames(5)
	_expect(is_equal_approx(before, game.elapsed), "the countdown stops while choosing an upgrade")
	var damage_index := 0
	for index in game.pending_upgrades.size():
		if game.pending_upgrades[index].stat == "damage":
			damage_index = index
	game.hud.choose_option(damage_index)
	_expect(game.spellbook.spells[0].stats.damage == 78.0 and game.spellbook.spells[0].level == 2, "Zap damage gains exactly 23 and the spell gains one level")
	for index in range(8):
		game._on_pickup("arena_xp", game.xp_goal)
		await _frames(2)
		game.hud.choose_option(0)
	game._on_pickup("arena_xp", game.xp_goal)
	await _frames(3)
	_expect(game.spellbook.spells[0].level == 10 and game.menu == Campaign.Menu.CLOSED, "spell ranks stop at ten")
	game._show_pause()
	game._return_to(Campaign.ARMORY)
	await _frames(5)

func _test_shop() -> void:
	game.balances = [34, 16, 26, 30]
	var fireball := 1
	game.player.position = game.world.PAD_POSITIONS[fireball] + Vector3.UP * 0.04
	await _frames(56)
	var partial := game.costs_remaining[fireball]
	_expect(partial > 0 and partial < Rules.WEAPONS[fireball].cost, "holding position buys Fireball gradually with green crystals")
	game.player.position = Vector3.ZERO
	await _frames(20)
	_expect(game.costs_remaining[fireball] == partial, "walking away retains the partial payment")
	game.player.position = game.world.PAD_POSITIONS[fireball] + Vector3.UP * 0.04
	await _frames(175)
	_expect(game.costs_remaining[fireball] == 0 and game.balances == [22, 16, 26, 30], "Fireball consumes exactly 12 green crystals")
	var bolt := 5
	game.player.position = game.world.PAD_POSITIONS[bolt] + Vector3.UP * 0.04
	await _frames(310)
	_expect(game.costs_remaining[bolt] == 0 and game.balances == [22, 16, 0, 30], "Arcane Bolt can be purchased independently with violet crystals")
	for index in Rules.WEAPONS.size():
		game.costs_remaining[index] = 0
	game._queue_region(0)
	await _frames(5)
	for index in range(1, 5):
		game._toggle_spell(index)
	_expect(game.equipped == [0, 1, 2, 3] and game.hud.actions[4].disabled, "the loadout rejects a fifth spell")
	await _snapshot("loadout")
	game._start_arena()
	await _frames(4)
	_expect(game.spellbook.spells.size() == 4 and game.spellbook.spells[0].level == 1, "a new visit starts all equipped spells at rank one")

func _test_spells() -> void:
	await _encounter(1)
	var near := _enemy(Vector3(0, 0, -7))
	var blast := _enemy(Vector3(1.8, 0, -7))
	var safe := _enemy(Vector3(5, 0, -7))
	await _volley(45)
	_expect(near.health < 500 and blast.health < 500 and safe.health == 500, "Fireball hits enemies inside its blast radius")

	await _encounter(2)
	var left := _enemy(Vector3(-3, 0, -7))
	var right := _enemy(Vector3(3, 0, -7))
	await _fire_volley()
	var missiles := get_nodes_in_group("spell_shots")
	_expect(missiles.size() == 2 and missiles[0].target != missiles[1].target, "Arcane Missiles home in on different targets")
	await _frames(24)
	_expect(left.health < 500 and right.health < 500, "both Arcane Missile targets are hit")

	await _encounter(3)
	left = _enemy(Vector3(-3, 0, -7))
	right = _enemy(Vector3(3, 0, -7))
	await _volley(25)
	_expect(is_equal_approx(left.slow_fraction, 0.10) and is_equal_approx(right.slow_fraction, 0.10) and left.freeze_timer == 0.0, "Frost Bolt slows two targets by 10%")
	_upgrade_stat("slow")
	game.spellbook.spells[0].clock = 0.0
	await _volley(25)
	_expect(is_equal_approx(left.slow_fraction, 0.19), "Frost Bolt's slow upgrade increases its effect")
	await _frames(185)
	_expect(left.slow_timer == 0.0, "Frost Bolt slow expires")

	await _encounter(4)
	var orb_target := _enemy(Vector3(3.2, 0, 0))
	await _frames(10)
	_expect(orb_target.health < 500 and orb_target.velocity.x > 0, "a Spinning Orb deals damage and knocks an enemy outward")
	var old_spin: float = game.spellbook.spells[0].stats.spin
	_upgrade_stat("orbs")
	_upgrade_stat("spin")
	_expect(game.spellbook.orbs.size() == 3 and game.spellbook.spells[0].stats.spin > old_spin, "orbit count and rotation speed are independent upgrades")

	await _encounter(5)
	near = _enemy(Vector3(0, 0, -7))
	var bounce := _enemy(Vector3(3.5, 0, -9))
	var bounce_again := _enemy(Vector3(6, 0, -11))
	await _volley(55)
	_expect(near.health == 463 and bounce.health == 463 and bounce_again.health == 463, "Arcane Bolt bounces to two more enemies without hitting a target twice")

	await _encounter(6)
	near = _enemy(Vector3(0, 0, -6))
	var behind := _enemy(Vector3(0, 0, -10))
	await _volley(39)
	_expect(near.health == 437 and behind.health == 437 and get_nodes_in_group("spell_shots").size() == 1, "Fire Blast passes through two enemies and continues travelling")

	await _encounter(7)
	near = _enemy(Vector3(0, 0, -8))
	await _fire_volley()
	var shards := get_nodes_in_group("spell_shots")
	_expect(shards.size() == 3 and shards[0].direction.x > 0.1 and absf(shards[1].direction.x) < 0.03 and shards[2].direction.x < -0.1, "Ice Shard fans around one target's direction")
	await _frames(50)

	await _encounter(8)
	near = _enemy(Vector3(0, 0, -5))
	await _volley(21)
	_expect(near.health < 500 and near.position.z < game.player.position.z - 5.1, "Tornado pushes enemies as it travels through them")

	await _encounter(9)
	near = _enemy(Vector3(3.0, 0, 0))
	safe = _enemy(Vector3(-4.2, 0, 0))
	game.spellbook.spells[0].clock = 0.0
	await _frames(85)
	_expect(near.health <= 452 and safe.health == 500, "Arcane Field repeatedly damages enemies in its circle")
	_upgrade_stat("size")
	await _frames(42)
	_expect(safe.health < 500, "Arcane Field size expands its damage area")

func _encounter(index: int) -> void:
	game.wave_clock = 1000.0
	for group in ["enemies", "spell_shots", "pickups"]:
		for node in get_nodes_in_group(group):
			node.queue_free()
	game.player.position = Vector3(0, 0.04, 10)
	game.player.velocity = Vector3.ZERO
	game.spellbook.loadout([index])
	game.spellbook.spells[0].stats.crit = 0.0
	game.spellbook.spells[0].clock = 100.0
	await _frames(3)

func _enemy(offset: Vector3) -> Enemy:
	var enemy := Enemy.new()
	enemy.position = game.player.position + offset
	enemy.campaign_style = true
	enemy.add_to_group("enemies")
	game.world.add_child(enemy)
	enemy.setup(game.player, 0, 500.0, Color.PINK)
	enemy.move_speed = 0.0
	enemy.contact_damage = 0.0
	return enemy

func _fire_volley() -> void:
	await _frames(2)
	game.spellbook.spells[0].clock = 0.0
	await _frames(2)
	game.spellbook.spells[0].clock = 100.0

func _volley(frames: int) -> void:
	await _fire_volley()
	await _frames(frames)

func _upgrade_stat(stat: String) -> void:
	for offer in game.spellbook.available_upgrades():
		if offer.stat == stat:
			game.spellbook.apply_upgrade(offer)
			return

func _test_timing_and_crystals() -> void:
	await _encounter(0)
	game.elapsed = Rules.CAMPAIGN_BOSS_TIME - 0.03
	await _frames(5)
	_expect(game.boss_spawned and game.open_arenas == 1, "guardian enters at 3:45 without opening the next arena")
	var boss: Enemy = get_first_node_in_group("bosses")
	boss.take_damage(boss.health)
	_expect(game.boss_defeated and game.menu == Campaign.Menu.CLOSED and game.open_arenas == 1, "defeating the guardian keeps the visit running")
	game.elapsed = Rules.CAMPAIGN_DURATION - 0.03
	await _frames(5)
	_expect(game.won and game.elapsed == 300.0 and game.open_arenas == 2 and paused, "surviving 5:00 ends the arena and opens its successor")
	game._return_to(Campaign.PORTAL_HALL)
	await _frames(4)
	_expect(game.arena == Campaign.PORTAL_HALL, "the result screen can return directly to the Portal Hall")
	for stage in Rules.ARENAS.size():
		_expect(Rules.ARENAS[stage].currency == stage, "each arena has its own currency")
		game._queue_region(stage)
		await _frames(4)
		game._start_arena()
		game.wave_clock = 1000.0
		var balance := game.balances.duplicate()
		var old_boss := game._spawn_enemy(game.player.position + Vector3.FORWARD * 2.0, 0.0, true)
		old_boss.take_damage(old_boss.health)
		await _frames(34)
		balance[stage] += Rules.CAMPAIGN_BOSS_CRYSTALS
		_expect(game.balances == balance, "arena %d's real pickup only awards its own color" % stage)
		game._return_to(Campaign.PORTAL_HALL)
		await _frames(4)

func _test_save() -> void:
	var reloaded := Campaign.new()
	reloaded.progress_path = save_path
	reloaded._load_progress()
	_expect(reloaded.balances == game.balances and reloaded.equipped == game.equipped and reloaded.open_arenas == game.open_arenas, "loadout, portals, and crystal balances save")
	reloaded.free()
	var legacy := ConfigFile.new()
	legacy.set_value("crystals", "crystal_green", 7)
	legacy.set_value("arenas", "open", 3)
	legacy.set_value("weapons", "Frost Shard", 0)
	legacy.set_value("weapons", "equipped", 3)
	legacy.save(save_path)
	reloaded = Campaign.new()
	reloaded.progress_path = save_path
	reloaded._load_progress()
	_expect(reloaded.costs_remaining[3] == 0 and reloaded.equipped == [3] and reloaded.open_arenas == 3 and reloaded.balances == [7, 0, 0, 0], "existing saves retain weapon unlocks, currency, and arena progress")
	reloaded.free()

func _walk(action: StringName, count: int, until: Callable) -> void:
	Input.action_press(action)
	for frame in count:
		await physics_frame
		if until.call():
			break
	Input.action_release(action)

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _snapshot(label: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.testdata/spellgarden_%s.png" % label)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures.append(message)

func _finish() -> void:
	DirAccess.remove_absolute(save_path)
	if failures.is_empty():
		print("Spellgarden campaign test passed")
	quit(0 if failures.is_empty() else 1)
