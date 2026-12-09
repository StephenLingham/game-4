extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Region = preload("res://scripts/armory_world.gd")
const HUD = preload("res://scripts/campaign_hud.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Boss = preload("res://scripts/boss.gd")
const Shot = preload("res://scripts/fireball.gd")
const Pickup = preload("res://scripts/pickup.gd")
const CRYSTAL_KINDS := ["crystal_green", "crystal_blue"]
const ARMORY := -1

enum Menu { CLOSED, LOADOUT, LEVEL_UP, PAUSE }

var progress_path := "user://armory_progress.cfg"
var balances: Array[int] = [0, 0]
var costs_remaining: Array[int] = []
var open_arenas := 1
var equipped := 0

var world: Region
var player: Player
var hud: HUD
var arena := ARMORY
var menu := Menu.CLOSED
var restore_look := false
var switching := false

var level := 1
var xp := 0
var xp_goal := Rules.CAMPAIGN_XP_FOR_LEVEL
var health := Rules.PLAYER_MAX_HEALTH
var damage_multiplier := 1.0
var attack_speed := 1.0
var collection_radius := Rules.INITIAL_COLLECTION_RADIUS
var fire_clock := 0.0
var wave_clock := 0.0
var kills := 0
var boss_spawned := false
var boss_defeated := false

var active_pad := -1
var spend_clock := 0.0
var purse_label: Label3D
var purse_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_load_progress()
	hud = HUD.new()
	add_child(hud)
	_change_region(ARMORY)

func _physics_process(delta: float) -> void:
	if switching or menu != Menu.CLOSED:
		return
	if arena == ARMORY:
		_update_armory(delta)
	else:
		_update_arena(delta)
	hud.set_controls(arena != ARMORY)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or switching:
		return
	if event.is_action_pressed("ui_cancel") or event.physical_keycode == KEY_P:
		if menu == Menu.CLOSED:
			_show_pause()
		elif menu == Menu.PAUSE:
			_close_menu()
		get_viewport().set_input_as_handled()
	elif menu != Menu.CLOSED and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		hud.choose_option(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()

func _queue_region(destination: int, notice := "") -> void:
	if switching:
		return
	switching = true
	_change_region.call_deferred(destination, notice)

func _change_region(destination: int, notice := "") -> void:
	if is_instance_valid(world):
		world.free()
	arena = destination
	_reset_run()
	world = Region.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	player = Player.new()
	player.name = "Player"
	player.third_person = true
	player.in_armory = arena == ARMORY
	if arena == ARMORY:
		world.build_armory(open_arenas)
		player.position = Vector3(0, 0.04, 6.8)
	else:
		world.build_arena(arena)
		player.position = Vector3(0, 0.04, Rules.CAMPAIGN_ARENA_HALF - 10.0)
	world.add_child(player)
	player.set_weapon_color(Rules.WEAPONS[equipped].color)
	player.hurt.connect(_on_hurt)
	hud.set_balances(balances)
	hud.set_controls(arena != ARMORY)
	hud.set_status("")
	if arena == ARMORY:
		purse_label = world.word("", Color.WHITE, 0.012)
		purse_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		purse_label.position.y = 2.64
		purse_label.hide()
		player.add_child(purse_label)
		for index in costs_remaining.size():
			_refresh_pad(index)
		hud.set_location("The Armory", false, HUD.GOLD)
		hud.objective.text = "Stand on a square to spend crystals"
	else:
		var stage: Dictionary = Rules.ARENAS[arena]
		hud.set_location("%d   %s" % [arena + 1, stage.name], true, stage.accent)
		hud.set_weapon(Rules.WEAPONS[equipped])
		_update_arena_hud()
		_show_loadout()
	if not notice.is_empty():
		hud.flash(notice)
	switching = false

func _reset_run() -> void:
	level = 1
	xp = 0
	xp_goal = Rules.CAMPAIGN_XP_FOR_LEVEL
	health = Rules.PLAYER_MAX_HEALTH
	damage_multiplier = 1.0
	attack_speed = 1.0
	collection_radius = Rules.INITIAL_COLLECTION_RADIUS
	fire_clock = 0.0
	wave_clock = 0.0
	kills = 0
	boss_spawned = false
	boss_defeated = false
	active_pad = -1
	spend_clock = 0.0

func _update_armory(delta: float) -> void:
	var exit := world.armory_exit_at(player.position, open_arenas)
	if exit >= 0:
		_queue_region(exit)
		return
	var pad := _pad_at(player.position)
	if pad != active_pad:
		var previous := active_pad
		active_pad = pad
		if previous >= 0:
			_refresh_pad(previous)
		purse_label.hide()
		if pad >= 0:
			_refresh_pad(pad)
			spend_clock = 0.34
			if costs_remaining[pad] > 0 and _can_pay_pad(pad):
				_show_purse(Rules.WEAPONS[pad].currency)
	if pad < 0:
		hud.set_status("")
		return
	var weapon: Dictionary = Rules.WEAPONS[pad]
	var currency: int = weapon.currency
	if costs_remaining[pad] == 0:
		hud.set_status("%s unlocked  ·  %s" % [weapon.name, weapon.description])
	elif not _can_pay_pad(pad):
		hud.set_status("Unlock %s first" % Rules.WEAPONS[pad - 1].name)
	elif balances[currency] == 0:
		hud.set_status("%s  ·  %d more %s crystals" % [weapon.name, costs_remaining[pad], ["green", "blue"][currency]])
	else:
		hud.set_status("%s  ·  %d crystals remaining" % [weapon.name, costs_remaining[pad]])
		spend_clock -= delta
		if spend_clock <= 0.0:
			spend_clock += Rules.CRYSTAL_SPEND_INTERVAL
			_spend_crystal(pad, currency)

func _pad_at(at: Vector3) -> int:
	for index in Region.PAD_POSITIONS.size():
		var offset: Vector3 = at - Region.PAD_POSITIONS[index]
		if maxf(absf(offset.x), absf(offset.z)) < Rules.ARMORY_PAD_SIZE * 0.5:
			return index
	return -1

func _can_pay_pad(pad: int) -> bool:
	return pad == 0 or costs_remaining[pad - 1] == 0

func _refresh_pad(index: int) -> void:
	world.update_pad(index, costs_remaining[index], _can_pay_pad(index), active_pad == index)

func _show_purse(currency: int) -> void:
	var color: Color = Rules.CRYSTAL_COLORS[currency]
	purse_label.text = "◆ %d" % balances[currency]
	purse_label.modulate = color
	purse_label.show()
	if purse_tween and purse_tween.is_valid():
		purse_tween.kill()
	purse_label.scale = Vector3.ONE * 1.20
	purse_tween = purse_label.create_tween()
	purse_tween.tween_property(purse_label, "scale", Vector3.ONE, 0.15)

func _spend_crystal(pad: int, currency: int) -> void:
	balances[currency] -= 1
	costs_remaining[pad] -= 1
	_show_purse(currency)
	var color: Color = Rules.CRYSTAL_COLORS[currency]
	var gem := MeshInstance3D.new()
	gem.mesh = world.crystal_mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	gem.material_override = material
	world.add_child(gem)
	gem.global_position = purse_label.global_position + Vector3.UP * 0.32
	var slide := gem.create_tween().set_parallel()
	slide.tween_property(gem, "position", Region.PAD_POSITIONS[pad] + Vector3.UP * 0.18, 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(gem, "rotation:y", TAU, 0.33)
	slide.tween_property(gem, "scale", Vector3.ONE * 0.36, 0.33)
	slide.chain().tween_callback(gem.queue_free)
	hud.set_balances(balances)
	_refresh_pad(pad)
	if costs_remaining[pad] == 0:
		var weapon: Dictionary = Rules.WEAPONS[pad]
		hud.flash("%s unlocked" % weapon.name, weapon.color)
		if pad + 1 < costs_remaining.size():
			_refresh_pad(pad + 1)
	_save_progress()

func _update_arena(delta: float) -> void:
	var at := player.position
	if at.z > Rules.CAMPAIGN_ARENA_HALF - 1.4 and absf(at.x) < Region.GATE_HALF_WIDTH:
		_queue_region(ARMORY, "Returned to the Armory")
		return
	health = minf(Rules.PLAYER_MAX_HEALTH, health + delta * Rules.HEALTH_REGEN_START)
	var stage: Dictionary = Rules.ARENAS[arena]
	if not boss_defeated:
		wave_clock -= delta
		if wave_clock <= 0.0:
			wave_clock = stage.interval
			var living := get_tree().get_node_count_in_group("enemies")
			var wave_size: int = maxi(0, mini(stage.wave, stage.cap - living))
			if wave_size > 0:
				_spawn_wave(wave_size)
		if kills >= stage.kills and not boss_spawned:
			boss_spawned = true
			_spawn_enemy(_spawn_position(), 0.0, true)
			hud.flash("%s approaches" % stage.boss, stage.accent)
	fire_clock -= delta
	if fire_clock <= 0.0:
		_try_auto_fire()
	_update_arena_hud()

func _try_auto_fire() -> void:
	var weapon: Dictionary = Rules.WEAPONS[equipped]
	var origin := player.muzzle.global_position
	var nearest := float(weapon.range) ** 2
	var aim := Vector3.ZERO
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.defeated or enemy.emerging:
			continue
		var center: Vector3 = enemy.global_position + Vector3.UP * 0.68 * enemy.scale.y
		var distance := center.distance_squared_to(origin)
		if distance >= nearest:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, center, 1)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		nearest = distance
		aim = center - origin
	if aim.is_zero_approx():
		return
	fire_clock = weapon.interval / attack_speed
	player.aim_avatar(aim)
	var projectile := Shot.new()
	projectile.position = origin
	projectile.set_weapon(weapon)
	projectile.setup(aim, weapon.damage * damage_multiplier, weapon.blast, weapon.bounces, 0.0, player)
	world.add_child(projectile)

func _spawn_position() -> Vector3:
	var at := Vector2(player.position.x, player.position.z)
	var velocity := Vector2(player.velocity.x, player.velocity.z)
	var forward := velocity.length_squared() > 0.25 and randf() < Rules.ENEMY_SPAWN_FORWARD_CHANCE
	var edge := Rules.CAMPAIGN_ARENA_HALF - 5.0
	for attempt in 28:
		var angle := randf() * TAU
		if forward and attempt < 14:
			angle = velocity.angle() + randf_range(-Rules.ENEMY_SPAWN_FORWARD_HALF_ANGLE, Rules.ENEMY_SPAWN_FORWARD_HALF_ANGLE)
		var point := at + Vector2.from_angle(angle) * randf_range(13.0, 20.0)
		if absf(point.x) < edge and absf(point.y) < edge:
			return Vector3(point.x, 0.06, point.y)
	var fallback := at - at.normalized() * 15.0 if at.length() > 5.0 else at + Vector2(15.0, 0)
	return Vector3(fallback.x, 0.06, fallback.y)

func _spawn_wave(count: int) -> void:
	var center := _spawn_position()
	var heading := randf() * TAU
	for index in count:
		var angle := heading + float(index) * TAU / maxf(1.0, count)
		var offset := Vector3(cos(angle), 0, sin(angle)) * (2.5 if count > 1 else 0.0)
		_spawn_enemy(center + offset, float(index) * Rules.ENEMY_EMERGENCE_STAGGER)

func _spawn_enemy(at: Vector3, emergence_delay: float, is_boss := false) -> Enemy:
	var stage: Dictionary = Rules.ARENAS[arena]
	var enemy: Enemy
	if is_boss:
		var boss := Boss.new()
		boss.boss_title = stage.boss
		enemy = boss
	else:
		enemy = Enemy.new()
	enemy.add_to_group("enemies")
	enemy.position = at
	world.add_child(enemy)
	var color: Color = stage.accent
	enemy.setup(player, arena, stage.boss_health if is_boss else stage.health, color.lightened(0.26) if is_boss else color.darkened(randf_range(0.16, 0.48)))
	if is_boss:
		enemy.scale = Vector3.ONE * 2.25
		enemy.move_speed = 4.7 + float(arena) * 0.38
	else:
		enemy.move_speed += float(arena) * 0.47
	enemy.begin_emergence(emergence_delay)
	enemy.died.connect(_on_enemy_died)
	return enemy

func _on_enemy_died(enemy: Node, at: Vector3, _attack_id: int, _damage: float) -> void:
	if switching:
		return
	var is_boss := enemy.is_in_group("bosses")
	var currency: int = Rules.ARENAS[arena].currency
	kills += 1
	_spawn_pickup("arena_xp", Rules.CAMPAIGN_XP_PER_KILL * (4 if is_boss else 1), at + Vector3.LEFT * 0.48)
	_spawn_pickup(CRYSTAL_KINDS[currency], Rules.CAMPAIGN_BOSS_CRYSTALS if is_boss else 1, at + Vector3.RIGHT * 0.48)
	if is_boss:
		boss_defeated = true
		var previous := open_arenas
		open_arenas = mini(Rules.ARENAS.size(), maxi(open_arenas, arena + 2))
		if open_arenas > previous:
			_save_progress()
			hud.flash("Arena %d opened" % open_arenas)
		else:
			hud.flash("%s defeated" % Rules.ARENAS[arena].boss)

func _spawn_pickup(kind: String, amount: int, at: Vector3) -> void:
	var pickup := Pickup.new()
	pickup.add_to_group("pickups")
	pickup.position = Vector3(at.x, 0.44, at.z)
	pickup.setup(kind, float(amount), player)
	pickup.collection_radius = collection_radius
	pickup.collected.connect(_on_pickup)
	world.add_child(pickup)

func _on_pickup(kind: String, amount: float) -> void:
	if switching:
		return
	if kind == "arena_xp":
		xp += int(amount)
		_check_level_up()
	else:
		var currency := CRYSTAL_KINDS.find(kind)
		if currency >= 0:
			balances[currency] += int(amount)
			hud.set_balances(balances)
			_save_progress()

func _on_hurt(amount: float) -> void:
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		player.alive = false
		_queue_region(ARMORY, "Back at the Armory  ·  Crystals kept")

func _update_arena_hud() -> void:
	var stage: Dictionary = Rules.ARENAS[arena]
	if boss_defeated:
		hud.objective.text = "Boss defeated  ·  Return through the south gate"
	elif boss_spawned:
		hud.objective.text = "Defeat %s" % stage.boss
	else:
		hud.objective.text = "%d / %d defeats to summon %s" % [kills, stage.kills, stage.boss]
	hud.set_vitals(health, level, xp, xp_goal)

func _show_loadout() -> void:
	_open_menu(Menu.LOADOUT, "Choose your weapon", "Weapons fire at nearby enemies automatically.")
	for index in Rules.WEAPONS.size():
		if costs_remaining[index] == 0:
			var weapon: Dictionary = Rules.WEAPONS[index]
			hud.add_option(weapon.name, weapon.description, weapon.color, _start_arena.bind(index))

func _start_arena(weapon_index: int) -> void:
	if menu != Menu.LOADOUT or costs_remaining[weapon_index] != 0:
		return
	equipped = weapon_index
	var weapon: Dictionary = Rules.WEAPONS[equipped]
	player.set_weapon_color(weapon.color)
	hud.set_weapon(weapon)
	_save_progress()
	_close_menu()
	_spawn_wave(Rules.ARENAS[arena].wave + 1)
	wave_clock = Rules.ARENAS[arena].interval

func _check_level_up() -> void:
	if menu != Menu.CLOSED or xp < xp_goal or switching:
		return
	xp -= xp_goal
	level += 1
	xp_goal += Rules.CAMPAIGN_XP_LEVEL_STEP
	_update_arena_hud()
	_open_menu(Menu.LEVEL_UP, "Level %d" % level, "Choose an upgrade for this arena visit.")
	hud.add_option("Power", "+%.0f%% base damage" % (Rules.CAMPAIGN_POWER_UPGRADE * 100.0), Color("ffa37e"), _apply_upgrade.bind(0))
	hud.add_option("Haste", "+%.0f%% fire rate" % (Rules.CAMPAIGN_HASTE_UPGRADE * 100.0), HUD.GOLD, _apply_upgrade.bind(1))
	hud.add_option("Reach", "+%.2fm pickup range" % Rules.CAMPAIGN_REACH_UPGRADE, Color("a8ecc1"), _apply_upgrade.bind(2))

func _apply_upgrade(choice: int) -> void:
	match choice:
		0: damage_multiplier += Rules.CAMPAIGN_POWER_UPGRADE
		1: attack_speed += Rules.CAMPAIGN_HASTE_UPGRADE
		2:
			collection_radius += Rules.CAMPAIGN_REACH_UPGRADE
			for pickup in get_tree().get_nodes_in_group("pickups"):
				pickup.collection_radius = collection_radius
	health = minf(Rules.PLAYER_MAX_HEALTH, health + Rules.CAMPAIGN_LEVEL_HEAL)
	_close_menu()
	_check_level_up.call_deferred()

func _show_pause() -> void:
	_open_menu(Menu.PAUSE, "Paused", "Crystals and unlocks are saved as you play.")
	hud.add_option("Resume", "Continue playing", HUD.PAPER, _close_menu)
	if arena != ARMORY:
		hud.add_option("Return to Armory", "End this arena visit", HUD.GOLD, _leave_from_pause)

func _leave_from_pause() -> void:
	_close_menu()
	_queue_region(ARMORY, "Returned to the Armory")

func _open_menu(which: Menu, title: String, description: String) -> void:
	menu = which
	restore_look = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	get_tree().paused = true
	hud.open_menu(title, description)

func _close_menu() -> void:
	menu = Menu.CLOSED
	get_tree().paused = false
	hud.close_menu()
	if restore_look:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _load_progress() -> void:
	var data := ConfigFile.new()
	data.load(progress_path)
	for index in balances.size():
		balances[index] = maxi(0, int(data.get_value("crystals", CRYSTAL_KINDS[index], 0)))
	open_arenas = clampi(int(data.get_value("arenas", "open", 1)), 1, Rules.ARENAS.size())
	for weapon in Rules.WEAPONS:
		var cost: int = weapon.cost
		costs_remaining.append(clampi(int(data.get_value("weapons", weapon.name, cost)), 0, cost))
	equipped = clampi(int(data.get_value("weapons", "equipped", 0)), 0, costs_remaining.size() - 1)
	if costs_remaining[equipped] > 0:
		equipped = 0

func _save_progress() -> void:
	var data := ConfigFile.new()
	for index in balances.size():
		data.set_value("crystals", CRYSTAL_KINDS[index], balances[index])
	data.set_value("arenas", "open", open_arenas)
	for index in costs_remaining.size():
		data.set_value("weapons", Rules.WEAPONS[index].name, costs_remaining[index])
	data.set_value("weapons", "equipped", equipped)
	var result := data.save(progress_path)
	if result != OK:
		push_warning("Could not save armory progress: %s" % error_string(result))
