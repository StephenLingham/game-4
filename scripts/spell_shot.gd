extends CharacterBody3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const Enemy = preload("res://scripts/enemy.gd")

var spell: Dictionary
var stats: Dictionary
var direction: Vector3
var target: Enemy
var shooter: Node3D
var flight_left: float
var bounces: int
var radius: float
var piercing: bool
var hit: Dictionary = {}
var visual: Node3D

static func aim_point(enemy: Enemy) -> Vector3:
	return enemy.global_position + Vector3.UP * 0.68 * enemy.scale.y

static func can_hit(enemy: Enemy) -> bool:
	return is_instance_valid(enemy) and not (enemy.defeated or enemy.emerging)

static func cast_damage(enemy: Enemy, buffs: Dictionary, origin: Vector3) -> void:
	var critical := randf() < float(buffs.crit)
	var amount: float = buffs.damage * (Rules.CRIT_DAMAGE_MULTIPLIER if critical else 1.0)
	enemy.take_damage(amount, critical)
	if critical and DisplayServer.get_name() != "headless":
		_critical_number(enemy, amount)
	if not enemy.defeated:
		if buffs.has("slow"):
			enemy.slow(buffs.slow, Rules.SPELL_SLOW_DURATION)
		if buffs.has("push"):
			enemy.apply_knockback(origin, float(buffs.push) * (0.35 if enemy.is_in_group("bosses") else 1.0))

static func _critical_number(enemy: Enemy, amount: float) -> void:
	var text := Label3D.new()
	text.text = "CRIT %d" % roundi(amount)
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.modulate = Color("ffe398")
	text.outline_modulate = Color("50396b")
	text.font_size = 34
	text.outline_size = 7
	text.pixel_size = 0.012
	text.position = enemy.position + Vector3.UP * (1.36 * enemy.scale.y)
	enemy.get_parent().add_child(text)
	var rise := text.create_tween().set_parallel()
	rise.tween_property(text, "position:y", text.position.y + 0.9, 0.48).set_ease(Tween.EASE_OUT)
	rise.tween_property(text, "modulate:a", 0.0, 0.27).set_delay(0.22)
	rise.chain().tween_callback(text.queue_free)

func _ready() -> void:
	add_to_group("spell_shots")
	collision_layer = 0
	collision_mask = 1 | 4
	flight_left = (spell.range + 3.0) / spell.speed
	bounces = stats.get("bounces", 0)
	piercing = spell.id in ["fire_blast", "tornado"]
	radius = stats.size if spell.id == "fire_blast" else (0.84 if spell.id == "tornado" else 0.21)
	var marker := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	marker.shape = sphere
	add_child(marker)
	# Wide spells travel low, but their collision sphere needs floor clearance.
	if piercing:
		position.y = radius + 0.12
		direction.y = 0.0
		direction = direction.normalized()
	visual = Node3D.new()
	add_child(visual)
	_build_visual()

func _physics_process(delta: float) -> void:
	flight_left -= delta
	if flight_left <= 0.0:
		queue_free()
		return
	if is_instance_valid(target) and can_hit(target):
		direction = (aim_point(target) - global_position).normalized()
	else:
		target = null
	if not direction.is_zero_approx():
		visual.look_at(visual.global_position + direction)
	if spell.id == "tornado":
		visual.rotation.y += flight_left * 7.0
	var motion := direction * float(spell.speed) * delta
	# Sweep the remaining motion after every piercing hit, including touching enemies.
	while motion.length_squared() > 0.000001:
		var collision := move_and_collide(motion)
		if collision == null:
			return
		var enemy := collision.get_collider() as Enemy
		if enemy == null:
			_explode()
			queue_free()
			return
		if can_hit(enemy) and not hit.has(enemy.get_instance_id()):
			hit[enemy.get_instance_id()] = true
			cast_damage(enemy, stats, shooter.global_position)
		if piercing:
			add_collision_exception_with(enemy)
			motion = collision.get_remainder()
			continue
		_explode()
		if bounces > 0:
			target = _next_bounce()
			if target != null:
				bounces -= 1
				add_collision_exception_with(enemy)
				flight_left = maxf(flight_left, Rules.ARCANE_BOUNCE_RANGE / float(spell.speed) + 0.2)
				return
		queue_free()
		return

func _next_bounce() -> Enemy:
	var nearest: Enemy
	var best := Rules.ARCANE_BOUNCE_RANGE ** 2
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not can_hit(enemy) or hit.has(enemy.get_instance_id()):
			continue
		var point := aim_point(enemy)
		var distance := global_position.distance_squared_to(point)
		if distance < best:
			var ray := PhysicsRayQueryParameters3D.create(global_position, point, 1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				nearest = enemy
				best = distance
	return nearest

func _explode() -> void:
	if not stats.has("radius"):
		return
	var blast: float = stats.radius
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if can_hit(enemy) and not hit.has(enemy.get_instance_id()) and global_position.distance_squared_to(aim_point(enemy)) <= blast * blast:
			cast_damage(enemy, stats, shooter.global_position)
	var effect := Art.ball(get_parent(), position, Vector3.ONE * 0.32, Color(spell.color, 0.43), true)
	var tween := effect.create_tween()
	tween.tween_property(effect, "scale", Vector3.ONE * blast * 2.0, 0.19).set_ease(Tween.EASE_OUT)
	tween.tween_callback(effect.queue_free)

func _build_visual() -> void:
	var color: Color = spell.color
	match spell.id:
		"fire_blast", "fireball":
			var width := (radius if piercing else 0.32) * 2.0
			Art.ball(visual, Vector3.ZERO, Vector3.ONE * width, color, true)
			Art.ball(visual, Vector3.ZERO, Vector3.ONE * width * 0.68, Color("fff2b2"), true)
			Art.ball(visual, Vector3.ZERO, Vector3.ONE * width * 1.30, Color(color, 0.32), true)
		"tornado":
			for layer in 4:
				var ring := Art.ring(visual, Vector3.DOWN * 0.58 + Vector3.UP * 0.45 * layer, 0.21 + 0.26 * layer, 0.13, Color(color, 0.90 - 0.1 * layer))
				ring.rotation.z = 0.14 * (layer - 1)
		_:
			Art.gem(visual, Vector3.ZERO, Vector3(0.34, 0.36, 0.94), color, true)
			Art.gem(visual, Vector3.BACK * 0.53, Vector3(0.21, 0.22, 0.83), Color(color, 0.43), true)
