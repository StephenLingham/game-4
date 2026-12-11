extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Region = preload("res://scripts/armory_world.gd")
const HUD = preload("res://scripts/campaign_hud.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Boss = preload("res://scripts/boss.gd")
const Pickup = preload("res://scripts/pickup.gd")
const Spellbook = preload("res://scripts/spellbook.gd")
const Art = preload("res://scripts/mage_art.gd")
const ARMORY := -1
const GROUNDS := -2

enum Menu { CLOSED, LOADOUT, LEVEL_UP, PAUSE, RESULTS, RESET }

var progress_path := "user://armory_progress.cfg"
var balances: Array[int] = [0, 0, 0, 0]
var costs_remaining: Array[int] = []
var open_arenas := 1
var equipped: Array[int] = [0]

var world: Region
var player: Player
var hud: HUD
var visit: Node3D
var spellbook: Spellbook
var arena := ARMORY
var menu := Menu.CLOSED
var restore_look := false
var selected_spells: Array[int] = []

var level := 1
var xp := 0
var xp_goal := Rules.CAMPAIGN_XP_FOR_LEVEL
var health := Rules.PLAYER_MAX_HEALTH
var elapsed := 0.0
var wave_clock := 0.0
var kills := 0
var enemy_crystal_progress := 0
var run_crystals := 0
var boss_spawned := false
var boss_defeated := false
var slam_clock := 0.0
var slam_warning: Node3D
var won := false
var pending_upgrades: Array[Dictionary] = []

var active_pad := -1
var spend_clock := 0.0
var purse_label: Label3D
var purse_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().title = "Spellgarden"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_load_progress()
	hud = HUD.new()
	add_child(hud)
	_build_world()

func _build_world() -> void:
	world = Region.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build_grounds(open_arenas)
	player = Player.new()
	player.name = "Player"
	player.third_person = true
	player.in_armory = true
	player.position = Vector3(0, 0.04, 8.15)
	world.add_child(player)
	player.set_weapon_color(Rules.WEAPONS[equipped[0]].color)
	player.hurt.connect(_on_hurt)
	purse_label = world.word("", Color.WHITE, 0.012)
	purse_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	purse_label.position.y = 2.64
	purse_label.hide()
	player.add_child(purse_label)
	for index in costs_remaining.size():
		_refresh_pad(index)
	hud.set_balances(balances)
	_show_location()

func _physics_process(delta: float) -> void:
	if menu != Menu.CLOSED or not player.alive:
		return
	var next := world.arena_at(player.position)
	if next < 0 or next >= open_arenas:
		next = ARMORY if player.position.z >= -Rules.ARMORY_HALF else GROUNDS
	if next != arena:
		var was_fighting := visit != null
		_end_visit()
		if active_pad >= 0:
			var previous := active_pad
			active_pad = -1
			_refresh_pad(previous)
			purse_label.hide()
		arena = next
		if arena >= 0:
			_begin_visit()
		_show_location()
		if was_fighting:
			hud.flash("Left the arena. Collected crystals are saved.")
	if arena == ARMORY:
		_update_armory(delta)
	elif visit != null:
		_update_arena(delta)
	hud.set_controls(visit != null)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel") or event.physical_keycode == KEY_P:
		match menu:
			Menu.CLOSED: _show_pause()
			Menu.PAUSE, Menu.LOADOUT: _close_menu()
			Menu.RESULTS: _continue_after_results()
			Menu.RESET: _show_pause()
		get_viewport().set_input_as_handled()
	elif menu == Menu.CLOSED and arena < 0 and event.physical_keycode == KEY_L:
		_show_loadout()
		get_viewport().set_input_as_handled()
	elif menu != Menu.CLOSED and menu != Menu.RESET and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		hud.choose_option(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()

func _begin_visit() -> void:
	_reset_run()
	visit = Node3D.new()
	visit.name = "ArenaVisit"
	world.add_child(visit)
	spellbook = Spellbook.new()
	spellbook.player = player
	visit.add_child(spellbook)
	spellbook.loadout(equipped)
	player.in_armory = false
	hud.set_weapons(spellbook.spells)

func _end_visit() -> void:
	if visit == null:
		return
	visit.process_mode = Node.PROCESS_MODE_DISABLED
	visit.queue_free()
	visit = null
	spellbook = null
	slam_warning = null
	player.in_armory = true
	player.dash_timer = 0.0
	player.dash_cooldown = 0.0
	player.hurt_cooldown = 0.0
	player.jump_buffer = 0.0
	player.alive = true

func _show_location() -> void:
	hud.set_status("")
	hud.hide_notice()
	match arena:
		ARMORY:
			hud.set_location("Spell Shop", false, HUD.GOLD)
			hud.objective.text = "Stand on a spell tile to buy it  ·  Arena Grounds ahead"
		GROUNDS:
			hud.set_location("Arena Grounds", false, HUD.GOLD)
			hud.objective.text = "Walk through an open arch to begin"
		_:
			var stage: Dictionary = Rules.ARENAS[arena]
			hud.set_location(stage.name, visit != null, stage.accent)
			if visit == null:
				hud.objective.text = "Walk back through the arch to the grounds"
			else:
				hud.set_status("Walk back through the arch to leave")
				_update_arena_hud()
	hud.set_controls(visit != null)

func _reset_run() -> void:
	level = 1
	xp = 0
	xp_goal = Rules.CAMPAIGN_XP_FOR_LEVEL
	health = Rules.PLAYER_MAX_HEALTH
	elapsed = 0.0
	wave_clock = 0.0
	kills = 0
	enemy_crystal_progress = 0
	run_crystals = 0
	boss_spawned = false
	boss_defeated = false
	slam_clock = 0.0
	won = false
	pending_upgrades.clear()
	active_pad = -1
	spend_clock = 0.0

func _update_armory(delta: float) -> void:
	var pad := _pad_at(player.position)
	if pad != active_pad:
		var previous := active_pad
		active_pad = pad
		if previous >= 0:
			_refresh_pad(previous)
		purse_label.hide()
		if pad >= 0:
			_refresh_pad(pad)
			spend_clock = 0.69
			if costs_remaining[pad] > 0 and balances[Rules.WEAPONS[pad].currency] > 0:
				_show_purse(Rules.WEAPONS[pad].currency)
	if pad < 0:
		hud.set_status("")
		return
	var weapon: Dictionary = Rules.WEAPONS[pad]
	var currency: int = weapon.currency
	if costs_remaining[pad] == 0:
		hud.set_status("%s  ·  %s" % [weapon.name, weapon.description])
	elif balances[currency] == 0:
		hud.set_status("%s  ·  Need %d more %s crystals" % [weapon.name, costs_remaining[pad], Rules.CRYSTAL_NAMES[currency].to_lower()])
	else:
		hud.set_status("%s  ·  Paying %d %s crystals" % [weapon.name, costs_remaining[pad], Rules.CRYSTAL_NAMES[currency].to_lower()])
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

func _refresh_pad(index: int) -> void:
	world.update_pad(index, costs_remaining[index], active_pad == index)

func _show_purse(currency: int) -> void:
	purse_label.text = str(balances[currency])
	purse_label.modulate = Rules.CRYSTAL_COLORS[currency]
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
	var gem := Art.gem(world, purse_label.global_position + Vector3.UP * 0.32, Vector3(0.32, 0.51, 0.32), Rules.CRYSTAL_COLORS[currency], true)
	var slide := gem.create_tween().set_parallel()
	slide.tween_property(gem, "position", Region.PAD_POSITIONS[pad] + Vector3.UP * 0.18, 0.33).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(gem, "rotation:y", TAU, 0.33)
	slide.tween_property(gem, "scale", Vector3.ONE * 0.14, 0.33)
	slide.chain().tween_callback(gem.queue_free)
	hud.set_balances(balances)
	_refresh_pad(pad)
	if costs_remaining[pad] == 0:
		var weapon: Dictionary = Rules.WEAPONS[pad]
		hud.flash("%s unlocked" % weapon.name, weapon.color)
	_save_progress()

func _wave_phase() -> int:
	var buildup := Rules.CAMPAIGN_BUILDUP_PHASES
	if elapsed < Rules.CAMPAIGN_FINALE_TIME - 0.00001:
		return mini(floori(elapsed / Rules.CAMPAIGN_FINALE_TIME * buildup), buildup - 1)
	var progress := (elapsed - Rules.CAMPAIGN_FINALE_TIME) / Rules.CAMPAIGN_FINALE_DURATION
	return buildup + int(progress * (Rules.CAMPAIGN_WAVES.size() - buildup))

func _update_arena(delta: float) -> void:
	elapsed = minf(Rules.CAMPAIGN_DURATION, elapsed + delta)
	if elapsed >= Rules.CAMPAIGN_DURATION - 0.00001:
		elapsed = Rules.CAMPAIGN_DURATION
		_finish_run(true)
		return
	var phase := _wave_phase()
	health = minf(Rules.PLAYER_MAX_HEALTH, health + delta * Rules.CAMPAIGN_REGEN[phase])
	var stage: Dictionary = Rules.ARENAS[arena]
	var interval: float = Rules.CAMPAIGN_WAVE_INTERVALS[phase]
	var wave_size: int = Rules.CAMPAIGN_WAVES[phase] + stage.wave_bonus
	var caps := Rules.CAMPAIGN_VERDANT_CAPS if arena == 0 else Rules.CAMPAIGN_WAVE_CAPS
	var population_cap: int = caps[phase] + stage.cap_bonus
	if boss_spawned or elapsed >= Rules.CAMPAIGN_FINALE_TIME - 0.00001:
		interval *= Rules.CAMPAIGN_FINALE_INTERVAL_SCALE
		wave_size += Rules.CAMPAIGN_FINALE_WAVE_BONUS
		population_cap += Rules.CAMPAIGN_FINALE_CAP_BONUS
	wave_clock -= delta
	if not boss_spawned and elapsed >= Rules.CAMPAIGN_FINALE_TIME - 0.00001:
		boss_spawned = true
		slam_clock = Rules.CAMPAIGN_GUARDIAN_SLAM_INTERVAL
		wave_clock = interval
		_spawn_enemy(_spawn_position(), 0.0, true)
		_spawn_wave(wave_size, Rules.CAMPAIGN_FINALE_RUNNERS)
		hud.flash("Final wave · %s approaches" % stage.boss, stage.accent)
	elif wave_clock <= 0.0:
		wave_clock += interval
		var living := get_tree().get_node_count_in_group("enemies")
		var count := mini(wave_size, population_cap - living)
		if count > 0:
			_spawn_wave(count)
	if boss_spawned and not boss_defeated:
		_update_guardian_slam(delta, stage.contact)
	spellbook.step(delta)
	_update_arena_hud()

func _update_guardian_slam(delta: float, contact: float) -> void:
	slam_clock -= delta
	if slam_clock > 0.0:
		return
	var radius := Rules.CAMPAIGN_GUARDIAN_SLAM_RADIUS
	var danger := Color("ff7967")
	if slam_warning == null:
		var at := Vector3(player.position.x, 0.085, player.position.z)
		slam_warning = Art.sigil(visit, at, radius, danger)
		var charge := Art.ring(slam_warning, Vector3.UP * 0.008, radius, 0.14, Color("fff0aa"))
		charge.scale = Vector3.ONE * 0.12
		var fill := charge.create_tween()
		fill.tween_property(charge, "scale", Vector3.ONE, Rules.CAMPAIGN_GUARDIAN_SLAM_WINDUP)
		slam_clock = Rules.CAMPAIGN_GUARDIAN_SLAM_WINDUP
		return
	var center := slam_warning.position
	var offset := player.position - center
	if Vector2(offset.x, offset.z).length_squared() <= radius * radius:
		player.take_damage(contact + Rules.CAMPAIGN_GUARDIAN_SLAM_DAMAGE_BONUS)
	slam_warning.queue_free()
	slam_warning = null
	var impact := Art.ring(visit, center + Vector3.UP * 0.04, radius, 0.34, danger)
	var fade := impact.create_tween()
	fade.tween_property(impact, "scale", Vector3(1.12, 0.1, 1.12), 0.25)
	fade.tween_callback(impact.queue_free)
	slam_clock = Rules.CAMPAIGN_GUARDIAN_SLAM_INTERVAL

func _spawn_position() -> Vector3:
	var center := Region.arena_center(arena)
	var offset := player.position - center
	var at := Vector2(offset.x, offset.z)
	var velocity := Vector2(player.velocity.x, player.velocity.z)
	var forward := velocity.length_squared() > 0.25 and randf() < Rules.ENEMY_SPAWN_FORWARD_CHANCE
	var edge := Rules.CAMPAIGN_ARENA_HALF - 5.3
	for attempt in 28:
		var angle := randf() * TAU
		if forward and attempt < 14:
			angle = velocity.angle() + randf_range(-Rules.ENEMY_SPAWN_FORWARD_HALF_ANGLE, Rules.ENEMY_SPAWN_FORWARD_HALF_ANGLE)
		var point := at + Vector2.from_angle(angle) * randf_range(12.0, 19.0)
		if absf(point.x) < edge and absf(point.y) < edge:
			return center + Vector3(point.x, 0.06, point.y)
	var fallback := at.move_toward(Vector2.ZERO, 15.0) if at.length() > 5.0 else at + Vector2(15.0, 0)
	return center + Vector3(clampf(fallback.x, -edge, edge), 0.06, clampf(fallback.y, -edge, edge))

func _spawn_wave(count: int, runners := 0) -> void:
	var clump_count := ceili(float(count) / 5.0)
	for clump in clump_count:
		var size := (count + clump_count - 1 - clump) / clump_count
		var center := _spawn_position()
		var heading := randf() * TAU
		for index in size:
			var angle := heading + float(index) * TAU / size
			var offset := Vector3(cos(angle), 0, sin(angle)) * (2.1 if size > 1 else 0.0)
			var runner := index * clump_count + clump < runners
			_spawn_enemy(center + offset, float(index) * Rules.ENEMY_EMERGENCE_STAGGER, false, runner)

func _spawn_enemy(at: Vector3, emergence_delay: float, is_boss := false, force_runner := false) -> Enemy:
	var stage: Dictionary = Rules.ARENAS[arena]
	var phase := _wave_phase()
	var enemy: Enemy
	if is_boss:
		var boss := Boss.new()
		boss.boss_title = stage.boss
		boss.add_to_group("bosses")
		enemy = boss
	else:
		enemy = Enemy.new()
		var runner_factor := Rules.CAMPAIGN_VERDANT_RUNNER_FACTOR if arena == 0 else 1.0
		enemy.campaign_runner = force_runner or randf() < Rules.CAMPAIGN_RUNNER_CHANCE[phase] * runner_factor
	enemy.campaign_style = true
	enemy.add_to_group("enemies")
	enemy.position = at
	visit.add_child(enemy)
	var accent: Color = stage.accent
	var color := accent.darkened(0.36)
	if enemy.campaign_runner:
		color = Color("d76391")
	var health_curve := Rules.CAMPAIGN_VERDANT_HEALTH_SCALE if arena == 0 else Rules.CAMPAIGN_HEALTH_SCALE
	var enemy_health: float = float(stage.health) * health_curve[phase]
	enemy.setup(player, arena, stage.boss_health if is_boss else enemy_health * (0.76 if enemy.campaign_runner else 1.0), color)
	if is_boss:
		enemy.scale = Vector3.ONE * 2.30
		enemy.move_speed = stage.speed + 2.55
	else:
		enemy.move_speed = stage.speed + phase * Rules.CAMPAIGN_SPEED_STEP + (Rules.CAMPAIGN_RUNNER_SPEED if enemy.campaign_runner else 0.0)
		enemy.contact_damage = stage.contact
	enemy.begin_emergence(emergence_delay)
	enemy.died.connect(_on_enemy_died)
	var halo := Art.ring(visit, Vector3(at.x, 0.055, at.z), 1.6 if is_boss else 0.86, 0.067, accent)
	var fade := halo.create_tween()
	fade.tween_property(halo, "scale", Vector3.ONE * 0.38, emergence_delay + Rules.ENEMY_EMERGENCE_DURATION)
	fade.tween_callback(halo.queue_free)
	return enemy

func _on_enemy_died(enemy: Node, at: Vector3, _attack_id: int, _damage: float) -> void:
	if visit == null or menu == Menu.RESULTS:
		return
	var is_boss := enemy.is_in_group("bosses")
	var currency: int = Rules.ARENAS[arena].currency
	kills += 1
	_spawn_pickup("arena_xp", Rules.CAMPAIGN_XP_PER_KILL * (4 if is_boss else 1), at + Vector3.LEFT * 0.48)
	if is_boss:
		_spawn_pickup(Rules.CRYSTAL_KINDS[currency], Rules.CAMPAIGN_BOSS_CRYSTALS, at + Vector3.RIGHT * 0.48)
		boss_defeated = true
		if slam_warning != null:
			slam_warning.queue_free()
			slam_warning = null
		hud.flash("%s defeated" % Rules.ARENAS[arena].boss)
	else:
		enemy_crystal_progress += 1
		if enemy_crystal_progress >= Rules.CAMPAIGN_CRYSTAL_KILL_STEP:
			enemy_crystal_progress = 0
			_spawn_pickup(Rules.CRYSTAL_KINDS[currency], 1, at + Vector3.RIGHT * 0.48)

func _spawn_pickup(kind: String, amount: int, at: Vector3) -> void:
	var pickup := Pickup.new()
	pickup.add_to_group("pickups")
	pickup.position = Vector3(at.x, 0.44, at.z)
	pickup.setup(kind, float(amount), player)
	pickup.collection_radius = Rules.CAMPAIGN_PICKUP_RADIUS
	pickup.lifetime = Rules.CAMPAIGN_XP_LIFETIME if kind == "arena_xp" else Rules.CAMPAIGN_CRYSTAL_LIFETIME
	pickup.collected.connect(_on_pickup)
	visit.add_child(pickup)

func _on_pickup(kind: String, amount: float) -> void:
	if visit == null or menu == Menu.RESULTS:
		return
	if kind == "arena_xp":
		xp += int(amount)
		_check_level_up.call_deferred()
	else:
		var currency := Rules.CRYSTAL_KINDS.find(kind)
		if currency >= 0:
			_award_crystals(currency, int(amount))
			_save_progress()

func _award_crystals(currency: int, amount: int) -> void:
	balances[currency] += amount
	run_crystals += amount
	hud.set_balances(balances)

func _on_hurt(amount: float) -> void:
	if visit == null or menu == Menu.RESULTS or world.arena_at(player.position) != arena:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		player.alive = false
		_finish_run.call_deferred(false)

func _finish_run(survived: bool) -> void:
	if visit == null or menu == Menu.RESULTS:
		return
	won = survived
	var stage: Dictionary = Rules.ARENAS[arena]
	var detail := ""
	if survived:
		_award_crystals(stage.currency, Rules.CAMPAIGN_CLEAR_CRYSTALS)
		var previous := open_arenas
		open_arenas = mini(Rules.ARENAS.size(), maxi(open_arenas, arena + 2))
		if open_arenas > previous:
			world.unlock_arena(open_arenas - 1)
			detail = "\n%s is now open." % Rules.ARENAS[open_arenas - 1].name
		_save_progress()
	_update_arena_hud()
	var seconds := floori(elapsed)
	var report := "%d:%02d survived   ·   %d defeats   ·   %d %s crystals%s" % [
		seconds / 60, seconds % 60, kills, run_crystals, Rules.CRYSTAL_NAMES[stage.currency].to_lower(), detail]
	_open_menu(Menu.RESULTS, "Arena cleared" if survived else "You were overwhelmed", report)
	hud.add_option("Continue", "Walk back to the grounds", HUD.PAPER, _continue_after_results)

func _continue_after_results() -> void:
	if menu != Menu.RESULTS:
		return
	_end_visit()
	_show_location()
	_close_menu()

func _update_arena_hud() -> void:
	var stage: Dictionary = Rules.ARENAS[arena]
	var seconds := ceili(Rules.CAMPAIGN_DURATION - elapsed - 0.00001)
	var goal := "Survive the arena"
	if boss_defeated:
		goal = "Final wave · Guardian defeated"
	elif boss_spawned:
		goal = "Final wave · %s" % stage.boss
	hud.objective.text = "%d:%02d  ·  %s" % [seconds / 60, seconds % 60, goal]
	hud.set_vitals(health, level, xp, xp_goal)

func _show_loadout() -> void:
	selected_spells.assign(equipped)
	_open_menu(Menu.LOADOUT, "Choose your spells", "Equip up to four. Spells cast automatically in arenas.")
	_update_loadout()

func _update_loadout() -> void:
	var unlocked: Array[int] = []
	for index in Rules.WEAPONS.size():
		if costs_remaining[index] == 0:
			unlocked.append(index)
	hud.show_loadout(unlocked, selected_spells, _toggle_spell, _equip_spells, _close_menu)

func _toggle_spell(index: int) -> void:
	if menu != Menu.LOADOUT or costs_remaining[index] > 0:
		return
	if index in selected_spells:
		selected_spells.erase(index)
	elif selected_spells.size() < Rules.MAX_WEAPONS:
		selected_spells.append(index)
	_update_loadout()

func _equip_spells() -> void:
	if menu != Menu.LOADOUT or selected_spells.is_empty():
		return
	equipped.assign(selected_spells)
	player.set_weapon_color(Rules.WEAPONS[equipped[0]].color)
	_save_progress()
	_close_menu()

func _check_level_up() -> void:
	if menu != Menu.CLOSED or visit == null or not player.alive:
		return
	if spellbook.spells.all(func(spell: Dictionary) -> bool: return spell.level == Rules.MAX_WEAPON_LEVEL):
		xp_goal = Rules.CAMPAIGN_MAX_RANK_XP
		if xp >= xp_goal:
			health = minf(Rules.PLAYER_MAX_HEALTH, health + Rules.CAMPAIGN_MAX_RANK_HEAL * (xp / xp_goal))
			xp %= xp_goal
		return
	if xp < xp_goal:
		return
	var eligible := spellbook.available_upgrades()
	if eligible.is_empty():
		return
	xp -= xp_goal
	level += 1
	xp_goal += Rules.CAMPAIGN_XP_LEVEL_STEP
	_update_arena_hud()
	_open_menu(Menu.LEVEL_UP, "Level %d" % level, "Choose a spell upgrade for this visit.")
	eligible.shuffle()
	pending_upgrades = eligible.slice(0, 3)
	for index in pending_upgrades.size():
		var offer := pending_upgrades[index]
		var spell: Dictionary = offer.spell
		var stat: String = offer.stat
		var change := "%s  %s to %s" % [Rules.SPELL_STAT_NAMES[stat], Spellbook.stat_text(stat, spell.stats[stat]), Spellbook.stat_text(stat, offer.value)]
		hud.add_option(spell.data.name, change, spell.data.color, _apply_upgrade.bind(index), "Lv %d to %d" % [spell.level, spell.level + 1])
	hud.show_stats(spellbook.spells, level, health)

func _apply_upgrade(choice: int) -> void:
	if menu != Menu.LEVEL_UP or not (choice >= 0 and choice < pending_upgrades.size()):
		return
	spellbook.apply_upgrade(pending_upgrades[choice])
	pending_upgrades.clear()
	health = minf(Rules.PLAYER_MAX_HEALTH, health + Rules.CAMPAIGN_LEVEL_HEAL)
	hud.set_weapons(spellbook.spells)
	_close_menu()
	_check_level_up.call_deferred()

func _show_pause() -> void:
	_open_menu(Menu.PAUSE, "Paused", "Crystals and spell purchases save as you play.")
	hud.add_option("Resume", "Continue playing", HUD.PAPER, _close_menu)
	if arena < 0:
		hud.add_option("Reset all progress", "Start over from the Spell Shop", Color("ff9d9d"), _confirm_reset)
	elif visit != null:
		hud.show_stats(spellbook.spells, level, health)

func _confirm_reset(error := "") -> void:
	var description := "This clears your crystals, spells, loadout,\nand arena unlocks. It cannot be undone."
	if not error.is_empty():
		description += "\n\n" + error
	_open_menu(Menu.RESET, "Start over?", description)
	hud.add_option("Cancel", "Keep your progress", HUD.PAPER, _show_pause)
	hud.add_option("Reset all progress", "Erase your save and restart", Color("ff9d9d"), _reset_progress)

func _reset_progress() -> void:
	if menu != Menu.RESET or arena >= 0:
		return
	var fresh_save := ConfigFile.new()
	# Writing the starter loadout also persists the reset in Web storage.
	fresh_save.set_value("loadout", "equipped", [Rules.WEAPONS[0].id])
	var result := fresh_save.save(progress_path)
	if result != OK:
		_confirm_reset("Couldn't reset your save. Try again or cancel.")
		push_warning("Could not reset spell shop progress: %s" % error_string(result))
		return
	_load_progress()
	_reset_run()
	selected_spells.clear()
	arena = ARMORY
	remove_child(world)
	world.queue_free()
	_build_world()
	restore_look = false
	_close_menu()
	hud.flash("Progress reset")

func _open_menu(which: Menu, title: String, description: String) -> void:
	if menu == Menu.CLOSED:
		restore_look = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	menu = which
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
		balances[index] = maxi(0, int(data.get_value("crystals", Rules.CRYSTAL_KINDS[index], 0)))
	open_arenas = clampi(int(data.get_value("arenas", "open", 1)), 1, Rules.ARENAS.size())
	costs_remaining.clear()
	for weapon in Rules.WEAPONS:
		var cost: int = weapon.cost
		var previous_name: String = "Frost Shard" if weapon.id == "frost_bolt" else weapon.name
		var saved_cost := cost
		if data.has_section_key("weapons", previous_name):
			var old_cost := cost
			if weapon.id == "frost_bolt":
				old_cost = 20
			elif weapon.id == "arcane_bolt":
				old_cost = 24
			var old_remaining: int = data.get_value("weapons", previous_name)
			saved_cost = 0 if old_remaining <= 0 else cost - (old_cost - old_remaining)
		costs_remaining.append(clampi(int(data.get_value("spells", weapon.id, saved_cost)), 0, cost))
	var saved = data.get_value("loadout", "equipped", [])
	var legacy := int(data.get_value("weapons", "equipped", 0))
	if not data.has_section_key("loadout", "equipped") and legacy in range(4):
		saved = [["zap", "fireball", "arcane_bolt", "frost_bolt"][legacy]]
	equipped.clear()
	if saved is Array:
		for spell_id in saved:
			for index in Rules.WEAPONS.size():
				if Rules.WEAPONS[index].id == spell_id and costs_remaining[index] == 0 and index not in equipped:
					equipped.append(index)
					break
			if equipped.size() >= Rules.MAX_WEAPONS:
				break
	if equipped.is_empty():
		equipped.append(0)

func _save_progress() -> void:
	var data := ConfigFile.new()
	for index in balances.size():
		data.set_value("crystals", Rules.CRYSTAL_KINDS[index], balances[index])
	data.set_value("arenas", "open", open_arenas)
	for index in costs_remaining.size():
		data.set_value("spells", Rules.WEAPONS[index].id, costs_remaining[index])
	var spell_ids: Array[String] = []
	for index in equipped:
		spell_ids.append(Rules.WEAPONS[index].id)
	data.set_value("loadout", "equipped", spell_ids)
	var result := data.save(progress_path)
	if result != OK:
		push_warning("Could not save spell shop progress: %s" % error_string(result))
