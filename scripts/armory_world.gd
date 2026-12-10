extends Node3D

const Rules = preload("res://scripts/consts.gd")
const Art = preload("res://scripts/mage_art.gd")
const GATE_HALF_WIDTH := 2.25
const GATE_HEIGHT := 4.3
const GATE_DIRECTIONS := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
const PAD_POSITIONS := [
	Vector3(-10.8, 0, 3.6), Vector3(-5.4, 0, 3.6), Vector3(0, 0, 3.6), Vector3(5.4, 0, 3.6), Vector3(10.8, 0, 3.6),
	Vector3(-10.8, 0, -4.8), Vector3(-5.4, 0, -4.8), Vector3(0, 0, -4.8), Vector3(5.4, 0, -4.8), Vector3(10.8, 0, -4.8),
]
const SHOP_PORTAL := Vector3(-8.4, 0, 8.4)
const PAD_STONE := Color("5e4d89")

var gates: Array[Node3D] = []
var pad_counts: Array[Label3D] = []
var pad_states: Array[Label3D] = []
var pad_rims: Array[MeshInstance3D] = []
var pad_gems: Array[MeshInstance3D] = []
var material_cache: Dictionary = {}

func build_armory() -> void:
	_light_scene(Color("aaa4ee"), Color("ffe8cf"))
	var half := Rules.ARMORY_HALF
	_build_room(half, Color("d8cde4"), Color("f4dabc"), [true, false, false, false])
	_add_gate(0, half, "PORTAL HALL", "Choose an arena", Color("ffe093"), false)
	_tiled_floor(half, 4.8, Color("bfa5cf"), Color("a68db7"))
	_box(Vector3(23.0, 0.018, 2.12), Vector3(0, 0.036, -0.60), Color("8c67ad"))
	for edge in [-1.62, 0.42]:
		_live_box(Vector3(23.0, 0.019, 0.032), Vector3(0, 0.047, edge), Color("f5cf9d"))
	Art.sigil(self, Vector3(0, 0.056, 8.15), 2.45, Color("ffe6b8"))
	for x in [-12.0, 12.0]:
		for z in [-12.0, 11.0]:
			_lantern(Vector3(x, 0, z), Color("825cb2"), Color("ffe09b"))
		for z in [-8.0, 7.4]:
			_banner(Vector3(x * 1.16, 2.06, z), Color("956bb9"), Color("ffd79b"), signf(x) * -PI * 0.5)
	for side in [-1, 1]:
		_shelf(Vector3(9 * side, 0, -12.4), side)
		_shelf(Vector3(5 * side, 0, -12.4), side)
	for index in Rules.WEAPONS.size():
		_build_pad(index)

func build_portal_hall(open_arenas: int) -> void:
	_light_scene(Color("78cddc"), Color("fbebd9"))
	var half := Rules.ARMORY_HALF
	_build_room(half, Color("bed9db"), Color("f3dfb8"))
	_tiled_floor(half, 4.8, Color("accecc"), Color("8cbbbe"))
	Art.sigil(self, Vector3.UP * 0.055, 4.1, Color("fff0be"))
	for direction in GATE_DIRECTIONS:
		var runner := _box(Vector3(2.13, 0.022, 9.2), direction * 9.0 + Vector3.UP * 0.039, Color("6384aa"))
		runner.rotation.y = atan2(direction.x, direction.z)
	for index in Rules.ARENAS.size():
		var stage: Dictionary = Rules.ARENAS[index]
		var locked := index >= open_arenas
		var subtitle := "Survive 5:00 in Arena %d" % index if locked else "%s crystal drops" % Rules.CRYSTAL_NAMES[stage.currency]
		_add_gate(index, half, stage.name.to_upper(), subtitle, stage.accent, locked)
	Art.sigil(self, SHOP_PORTAL + Vector3.UP * 0.055, 1.75, Color("b779dd"))
	Art.gem(self, SHOP_PORTAL + Vector3.UP * 1.17, Vector3(0.58, 0.86, 0.58), Color("ac73d6"), true)
	var shop_sign := _word(self, "SPELL SHOP", SHOP_PORTAL + Vector3.UP * 2.1, Color("fff3cf"), 0.011)
	shop_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	for x in [-12.2, 12.2]:
		for z in [-12.2, 12.2]:
			_lantern(Vector3(x, 0, z), Color("6384aa"), Color("c7fafa"))
			_cloud(Vector3(x * 1.85, 4.6, z * 2.75), 1.0)

func build_arena(index: int) -> void:
	var stage: Dictionary = Rules.ARENAS[index]
	var half := Rules.CAMPAIGN_ARENA_HALF
	_light_scene(stage.sky, stage.stone.lightened(0.48))
	_build_room(half, stage.ground, stage.stone, [false, false, false, false])
	_tiled_floor(half, 7.15, stage.ground.darkened(0.05), stage.ground.darkened(0.17))
	Art.sigil(self, Vector3.UP * 0.055, 7.1, Color(stage.stone.lightened(0.45), 0.75))
	Art.sigil(self, Vector3.UP * 0.057, 2.45, Color(stage.stone.lightened(0.45), 0.75))
	for direction in GATE_DIRECTIONS:
		var across: Vector3 = direction.cross(Vector3.UP)
		for offset in [-25.0, -14.0, 0.0, 14.0, 25.0]:
			var at: Vector3 = direction * (half - 1.2) + across * offset
			_lantern(at, stage.stone, stage.accent, 1.52)
			_arena_landmark(index, at + direction * 3.4 + across * 4.5, stage)
		_cloud(direction * 60.0 + across * 20.0 + Vector3.UP * 8.0, 2.4)
		_cloud(direction * 66.0 - across * 13.0 + Vector3.UP * 13.5, 1.8)
	_word(self, stage.name.to_upper(), Vector3(0, 4.3, -half + 0.18), Color("fff6de"), 0.019)

func _tiled_floor(half: float, step: float, first: Color, second: Color) -> void:
	var count := floori(half / step)
	for x in range(-count, count + 1):
		for z in range(-count, count + 1):
			var at := Vector3(x * step, 0.009, z * step)
			_box(Vector3(step - 0.08, 0.018, step - 0.08), at, first if (x + z) % 2 == 0 else second)

func _lantern(at: Vector3, stone: Color, glow: Color, height_scale := 1.0) -> void:
	Art.column(self, at + Vector3.UP * 0.22, 0.86, 0.68, 0.44, stone.lightened(0.14), 8)
	Art.column(self, at + Vector3.UP * (1.43 * height_scale), 0.51, 0.45, 2.75 * height_scale, stone, 8)
	Art.column(self, at + Vector3.UP * (2.82 * height_scale), 0.55, 0.6, 0.20, Color("dbab71"), 8)
	var top := at + Vector3.UP * (2.82 * height_scale + 0.58)
	Art.gem(self, top, Vector3(0.77, 1.00, 0.77), glow, true)
	Art.ring(self, top, 0.58, 0.056, Color("fff2c2")).rotation.z = -0.24

func _banner(at: Vector3, fabric: Color, edge: Color, angle: float) -> void:
	var post := Node3D.new()
	post.position = at
	post.rotation.y = angle
	add_child(post)
	_box(Vector3(1.44, 0.09, 0.10), Vector3.UP * 0.87, edge, post)
	_box(Vector3(1.13, 1.43, 0.050), Vector3.UP * 0.11, fabric, post)
	var taper := Art.gem(post, Vector3.DOWN * 0.56, Vector3(1.36, 0.84, 0.08), fabric)
	taper.rotation.y = PI * 0.25
	Art.gem(post, Vector3(0, 0.12, 0.05), Vector3(0.42, 0.64, 0.05), edge, true)

func _cloud(at: Vector3, width: float) -> void:
	var tint := Color("fff3e5")
	for index in 3:
		var puff := Art.ball(self, at + Vector3(float(index - 1) * width * 1.6, (index % 2) * width * 0.47, 0), Vector3(2.9, 1.39, 1.65) * width, tint, true)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _shelf(at: Vector3, side: int) -> void:
	_box(Vector3(3.75, 2.85, 0.60), at + Vector3.UP * 1.45, Color("7d547f"))
	for y in [0.42, 1.18, 1.94, 2.70]:
		_box(Vector3(4.04, 0.12, 0.84), at + Vector3(0, y, 0.20), Color("b77e6d"))
		for index in range(5):
			var tint: Color = Rules.WEAPONS[(index + roundi(y * 5.0) * side + 20) % Rules.WEAPONS.size()].color
			var height := 0.25 + float(index % 3) * 0.09
			var book := _box(Vector3(0.23, height, 0.35), at + Vector3((index - 2) * 0.36, y + height * 0.5 + 0.07, 0.49), tint)
			book.rotation.z = float(index % 3 - 1) * 0.14

func _arena_landmark(index: int, at: Vector3, stage: Dictionary) -> void:
	match index:
		0:
			Art.column(self, at + Vector3.UP * 2.45, 0.46, 0.25, 4.9, Color("a77362"), 8)
			Art.ball(self, at + Vector3.UP * 5.0, Vector3(4.5, 4.8, 4.4), Color("89c665"))
			Art.ball(self, at + Vector3(1.15, 5.3, 0.25), Vector3(2.9, 3.1, 3.0), Color("b3d97b"))
		1:
			Art.column(self, at + Vector3.UP * 2.2, 1.35, 0.85, 4.4, Color("b6d5e9"), 8)
			Art.gem(self, at + Vector3.UP * 5.7, Vector3(2.90, 4.1, 2.90), stage.accent)
			Art.gem(self, at + Vector3(1.35, 4.5, 0.4), Vector3(1.4, 2.3, 1.4), Color("d0f5ff"))
		2:
			Art.column(self, at + Vector3.UP * 2.6, 1.28, 1.10, 5.2, Color("aa90c9"), 8)
			Art.column(self, at + Vector3.UP * 5.7, 1.55, 0.06, 2.5, Color("865ca9"), 8)
			Art.ring(self, at + Vector3.UP * 7.10, 0.75, 0.13, Color("fff0bd")).rotation.x = PI * 0.5
		3:
			Art.column(self, at + Vector3.UP * 2.25, 0.87, 1.38, 4.5, Color("d68a75"), 8)
			Art.ball(self, at + Vector3.UP * 5.0, Vector3(3.6, 1.80, 3.6), Color("ed927a"))
			for offset in [-1.0, 0.0, 1.0]:
				Art.gem(self, at + Vector3(offset, 6.05, 0), Vector3(0.90, 2.6 - absf(offset) * 0.8, 0.9), stage.accent, true)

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
	environment.ambient_light_color = Color("f4e9fc")
	environment.ambient_light_energy = 0.52
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58, -30, 0)
	key.light_color = Color("ffead6")
	key.light_energy = 0.55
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
	var frame := Color("685285")
	var light := accent if not locked else Color("d1bad7")
	for side in [-1.0, 1.0]:
		_box(Vector3(0.58, GATE_HEIGHT, 1.0), Vector3(side * GATE_HALF_WIDTH, GATE_HEIGHT / 2, 0.03), frame, gate, true)
		_live_box(Vector3(0.09, 3.45, 0.04), Vector3(side * GATE_HALF_WIDTH, 2.02, 0.55), light, gate)
		Art.column(gate, Vector3(side * (GATE_HALF_WIDTH + 0.22), 0.37, 0.05), 0.56, 0.47, 0.74, Color("d7a679"), 8)
		Art.gem(gate, Vector3(side * 2.2, 4.60, 0), Vector3(0.65, 0.76, 0.50), light, true)
	_box(Vector3(5.25, 0.84, 1.0), Vector3(0, 4.02, 0.03), frame, gate, true)
	Art.gem(gate, Vector3(0, 4.55, 0.06), Vector3(0.70, 0.73, 0.59), Color("ffe8a9"), true)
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
	vec2 p = UV - 0.5;
	float spiral = 0.5 + 0.5 * cos(length(p) * 38.0 - 3.0 * atan(p.y, p.x + 0.0001) + TIME * 2.6);
	ALBEDO = mix(tint.rgb * 0.55, mix(tint.rgb, vec3(1.0), 0.27), spiral);
	ALPHA = 0.38 + frame * 0.27 + ripple * 0.08;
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
	Art.ring(pad, Vector3(0, 0.078, -0.15), 0.59, 0.037, weapon.color)
	pad_gems.append(Art.gem(pad, Vector3(0, 0.46, -0.15), Vector3(0.49, 0.67, 0.49), weapon.color, true))
	var title := _word(pad, weapon.name.to_upper(), Vector3(0, 0.075, -1.04), weapon.color, 0.0092)
	title.rotation.x = -PI * 0.5
	var count := _word(pad, "", Vector3(0, 0.076, 0.66), Rules.CRYSTAL_COLORS[weapon.currency], 0.023)
	count.rotation.x = -PI * 0.5
	pad_counts.append(count)
	var state := _word(pad, "", Vector3(0, 0.077, 1.37), Color("e5d9ec"), 0.0075)
	state.rotation.x = -PI * 0.5
	pad_states.append(state)

func update_pad(index: int, remaining: int, active: bool) -> void:
	var weapon: Dictionary = Rules.WEAPONS[index]
	pad_counts[index].text = str(remaining) if remaining > 0 else ""
	pad_states[index].text = "UNLOCKED" if remaining == 0 else "%s CRYSTALS" % Rules.CRYSTAL_NAMES[weapon.currency].to_upper()
	pad_rims[index].material_override = _material(weapon.color if active else weapon.color.darkened(0.28), true)
	pad_gems[index].material_override = _material(weapon.color if active or remaining == 0 else weapon.color.darkened(0.30), true)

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
