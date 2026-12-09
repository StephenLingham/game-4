extends Node3D

const Rules = preload("res://scripts/consts.gd")
const GATE_HALF_WIDTH := 2.25
const GATE_HEIGHT := 4.3
const GATE_DIRECTIONS := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
const PAD_POSITIONS := [Vector3(-5.7, 0, 3.3), Vector3(-5.7, 0, -3.4), Vector3(5.7, 0, -3.4), Vector3(5.7, 0, 3.3)]
const PAD_STONE := Color("292c41")

var gates: Array[Node3D] = []
var pad_counts: Array[Label3D] = []
var pad_states: Array[Label3D] = []
var pad_rims: Array[MeshInstance3D] = []
var material_cache: Dictionary = {}

func build_armory(open_arenas: int) -> void:
	_light_scene(Color("34324b"), Color("666684"))
	var half := Rules.ARMORY_HALF
	_build_room(half, Color("252637"), Color("474359"))
	for stripe in [-8.7, -2.85, 2.85, 8.7]:
		_box(Vector3(0.035, 0.02, 23.0), Vector3(stripe, 0.011, 0), Color("64546a"))
		_box(Vector3(23.0, 0.02, 0.035), Vector3(0, 0.011, stripe), Color("64546a"))
	for x in [-10.7, 10.7]:
		for z in [-10.7, 10.7]:
			_box(Vector3(0.94, 2.55, 0.94), Vector3(x, 1.27, z), Color("524b68"))
			_live_box(Vector3(0.42, 0.30, 0.42), Vector3(x, 2.7, z), Color("e3bd82"))
	for index in Rules.ARENAS.size():
		var stage: Dictionary = Rules.ARENAS[index]
		var locked := index >= open_arenas
		var caption := "ARENA %d  ·  %s" % [index + 1, stage.name.to_upper()]
		var subtitle := "Defeat the Arena %d boss" % index if locked else "%s crystal drops" % ["Green", "Blue"][stage.currency]
		_add_gate(index, half, caption, subtitle, stage.accent, locked)
	for index in Rules.WEAPONS.size():
		_build_pad(index)

func build_arena(index: int) -> void:
	var stage: Dictionary = Rules.ARENAS[index]
	var half := Rules.CAMPAIGN_ARENA_HALF
	_light_scene(stage.ground.darkened(0.56), stage.stone.lightened(0.20))
	_build_room(half, stage.ground, stage.stone.darkened(0.25), [false, false, true, false])
	_add_gate(2, half, "RETURN TO ARMORY", "Crystals and unlocks are saved", Color("f6c47c"), false)
	for direction in GATE_DIRECTIONS:
		for offset in [-26.0, -17.0, 17.0, 26.0]:
			var at: Vector3 = direction * (half - 1.2) + direction.cross(Vector3.UP) * offset
			_box(Vector3(1.45, 4.8, 1.45), at + Vector3.UP * 2.4, stage.stone)
			_live_box(Vector3(0.46, 0.42, 0.46), at + Vector3.UP * 5.0, stage.accent)
			_box(Vector3(2.2, 0.22, 2.2), at + Vector3.UP * 0.11, stage.stone.darkened(0.35))
	for x in range(-30, 31, 10):
		for z in range(-30, 31, 10):
			_box(Vector3(0.58, 0.018, 0.58), Vector3(x, 0.014, z), stage.ground.lightened(0.19)).rotation.y = PI * 0.25
	for angle in range(0, 360, 30):
		var radians := deg_to_rad(angle)
		var at := Vector3(sin(radians), 0.019, cos(radians)) * Vector3(6, 1, 6)
		_box(Vector3(0.75, 0.025, 0.22), at, stage.stone.lightened(0.14)).rotation.y = radians

func _light_scene(dark: Color, horizon: Color) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = dark
	sky_material.sky_horizon_color = horizon
	sky_material.ground_bottom_color = dark.darkened(0.55)
	sky_material.ground_horizon_color = horizon
	sky_material.sun_angle_max = 12.0
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c9c4eb")
	environment.ambient_light_energy = 0.76
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58, -30, 0)
	key.light_color = Color("ffead6")
	key.light_energy = 0.99
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 55.0
	add_child(key)

func _build_room(half: float, ground: Color, stone: Color, openings: Array = [true, true, true, true]) -> void:
	var full := half * 2.0
	_box(Vector3(full + 5.0, 0.8, full + 5.0), Vector3(0, -0.4, 0), ground, self, true)
	for index in GATE_DIRECTIONS.size():
		var wall := Node3D.new()
		wall.position = GATE_DIRECTIONS[index] * half
		wall.rotation.y = -float(index) * PI * 0.5
		add_child(wall)
		if openings[index]:
			var length := half - GATE_HALF_WIDTH + 0.45
			var middle := GATE_HALF_WIDTH + length * 0.5
			for side in [-1.0, 1.0]:
				_build_wall_section(wall, side * middle, length, stone)
		else:
			_build_wall_section(wall, 0.0, full + 0.9, stone)

func _build_wall_section(wall: Node3D, center: float, width: float, stone: Color) -> void:
	_box(Vector3(width, 2.8, 0.7), Vector3(center, 1.4, 0), stone, wall, true)
	_box(Vector3(width, 0.20, 0.86), Vector3(center, 2.75, 0), stone.lightened(0.24), wall)
	_box(Vector3(width, 0.34, 0.80), Vector3(center, 0.18, 0), stone.darkened(0.23), wall)
	_box(Vector3(width, 0.045, 0.73), Vector3(center, 0.94, 0), stone.lightened(0.16), wall)

func _add_gate(index: int, half: float, title: String, subtitle: String, accent: Color, locked: bool) -> void:
	var gate := Node3D.new()
	gate.position = GATE_DIRECTIONS[index] * half
	gate.rotation.y = -float(index) * PI * 0.5
	add_child(gate)
	gates.append(gate)
	var frame := Color("363346")
	var light := accent if not locked else Color("958497")
	for side in [-1.0, 1.0]:
		_box(Vector3(0.58, GATE_HEIGHT, 1.0), Vector3(side * GATE_HALF_WIDTH, GATE_HEIGHT / 2, 0.03), frame, gate, true)
		_live_box(Vector3(0.09, 3.45, 0.04), Vector3(side * GATE_HALF_WIDTH, 2.02, 0.55), light, gate)
	_box(Vector3(5.25, 0.84, 1.0), Vector3(0, 4.02, 0.03), frame, gate, true)
	_live_box(Vector3(4.9, 0.045, 0.07), Vector3(0, 3.60, 0.55), light, gate)
	_box(Vector3(4.1, 0.045, 2.75), Vector3(0, 0.02, 0.5), frame, gate)
	_live_box(Vector3(3.65, 0.018, 0.13), Vector3(0, 0.05, 1.65), light, gate)
	_word(gate, title, Vector3(0, 4.05, 0.56), Color("fff0df"), 0.0084)
	if locked:
		_box(Vector3(4.15, 3.6, 0.34), Vector3(0, 1.8, 0.03), Color("383348"), gate, true)
		for x in [-1.55, -0.78, 0.0, 0.78, 1.55]:
			_box(Vector3(0.055, 3.25, 0.055), Vector3(x, 1.78, 0.23), Color("594b65"), gate)
		_word(gate, "LOCKED", Vector3(0, 2.35, 0.28), light, 0.0095)
		_word(gate, subtitle, Vector3(0, 1.80, 0.28), Color("e2d8e6"), 0.008)
	else:
		_portal_surface(gate, light)
		_word(gate, subtitle, Vector3(0, 3.26, 0.49), light, 0.008)

func _portal_surface(gate: Node3D, color: Color) -> void:
	var effect := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.93, 3.52)
	effect.mesh = quad
	effect.position = Vector3(0, 1.80, -0.17)
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 tint : source_color;
void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float frame = smoothstep(0.25, 1.0, max(edge.x, edge.y));
	float ripple = 0.5 + 0.5 * sin(UV.y * 32.0 + cos(UV.x * 9.0) - TIME * 1.8);
	ALBEDO = mix(tint.rgb * 0.22, tint.rgb, frame);
	ALPHA = 0.23 + frame * 0.40 + ripple * 0.08;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", color)
	effect.material_override = material
	gate.add_child(effect)

func _build_pad(index: int) -> void:
	var weapon: Dictionary = Rules.WEAPONS[index]
	var size := Rules.ARMORY_PAD_SIZE
	var pad := Node3D.new()
	pad.position = PAD_POSITIONS[index]
	add_child(pad)
	pad_rims.append(_live_box(Vector3(size, 0.06, size), Vector3(0, 0.025, 0), weapon.color.darkened(0.26), pad))
	_box(Vector3(size - 0.17, 0.075, size - 0.17), Vector3(0, 0.029, 0), PAD_STONE, pad)
	var title := _word(pad, weapon.name.to_upper(), Vector3(0, 0.075, -1.04), weapon.color, 0.0092)
	title.rotation.x = -PI * 0.5
	var count := _word(pad, "", Vector3(0, 0.076, 0.66), Rules.CRYSTAL_COLORS[weapon.currency], 0.023)
	count.rotation.x = -PI * 0.5
	pad_counts.append(count)
	var state := _word(pad, "", Vector3(0, 0.077, 1.37), Color("e5d9ec"), 0.0075)
	state.rotation.x = -PI * 0.5
	pad_states.append(state)

func update_pad(index: int, remaining: int, ready: bool, active: bool) -> void:
	var weapon: Dictionary = Rules.WEAPONS[index]
	pad_counts[index].text = str(remaining)
	pad_states[index].text = "UNLOCKED" if remaining == 0 else ["GREEN CRYSTALS", "BLUE CRYSTALS"][weapon.currency]
	if not ready:
		pad_states[index].text = "AFTER %s" % Rules.WEAPONS[index - 1].name.to_upper()
	pad_rims[index].material_override = _material(weapon.color if active else weapon.color.darkened(0.40 if ready else 0.72), true)

func armory_exit_at(at: Vector3, open_arenas: int) -> int:
	for index in open_arenas:
		var outward: Vector3 = GATE_DIRECTIONS[index]
		if at.dot(outward) > Rules.ARMORY_HALF + 0.38 and absf(at.dot(outward.cross(Vector3.UP))) < GATE_HALF_WIDTH:
			return index
	return -1

func word(text: String, color: Color, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 49
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = Color("232134")
	label.outline_size = 10
	return label

func _word(parent: Node3D, text: String, at: Vector3, color: Color, pixel_size: float) -> Label3D:
	var label := word(text, color, pixel_size)
	label.position = at
	parent.add_child(label)
	return label

func crystal_mesh() -> SphereMesh:
	var crystal := SphereMesh.new()
	crystal.radius = 0.15
	crystal.height = 0.48
	crystal.radial_segments = 4
	crystal.rings = 1
	return crystal

func _live_box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var piece := _box(size, at, color, parent)
	piece.material_override = _material(color, true)
	return piece

func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D = self, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _material(color)
	if solid:
		var base := StaticBody3D.new()
		base.position = at
		base.collision_mask = 0
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		base.add_child(collision)
		base.add_child(piece)
		parent.add_child(base)
	else:
		piece.position = at
		parent.add_child(piece)
	return piece

func _material(color: Color, glow := false) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if not material_cache.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.87
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material_cache[key] = material
	return material_cache[key]
