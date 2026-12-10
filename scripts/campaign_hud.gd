extends CanvasLayer

const Rules = preload("res://scripts/consts.gd")
const Spellbook = preload("res://scripts/spellbook.gd")
const INK := Color("272349")
const PAPER := Color("fff8e9")
const SECONDARY := Color("ddd3ef")
const GOLD := Color("ffe29a")
const BORDER := Color("746393")

var area_title: Label
var objective: Label
var wallet: Array[Label] = []
var vitals: PanelContainer
var health: ProgressBar
var experience: ProgressBar
var level_text: Label
var health_text: Label
var weapon_panel: PanelContainer
var weapon_slots: Array[Label] = []
var controls: Label
var status_panel: PanelContainer
var status: Label
var notice: Label
var notice_tween: Tween
var overlay: ColorRect
var panels: BoxContainer
var card: PanelContainer
var dialog: VBoxContainer
var menu_options: Control
var loadout_grid: GridContainer
var stats_panel: PanelContainer
var actions: Array[Button] = []

func _ready() -> void:
	var header := _corner_panel(Control.PRESET_TOP_LEFT, Vector2(22, 20), Vector2(366, 76))
	var header_content := _column(header)
	area_title = _label(header_content, "", 26, PAPER)
	objective = _label(header_content, "", 15, SECONDARY)
	var bank := _corner_panel(Control.PRESET_TOP_RIGHT, Vector2(-304, 20), Vector2(282, 48))
	var balances := GridContainer.new()
	balances.columns = 2
	balances.add_theme_constant_override("h_separation", 18)
	balances.add_theme_constant_override("v_separation", 2)
	bank.add_child(balances)
	for color in Rules.CRYSTAL_COLORS:
		var purse := HBoxContainer.new()
		purse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		balances.add_child(purse)
		_gem_icon(purse, color, 6.0)
		var label := _label(purse, "", 16, color)
		wallet.append(label)

	vitals = _corner_panel(Control.PRESET_BOTTOM_LEFT, Vector2(22, -130), Vector2(264, 85))
	var bars := _column(vitals)
	health_text = _label(bars, "", 15, PAPER)
	health = _bar(bars, Color("f88ca8"))
	health.max_value = Rules.PLAYER_MAX_HEALTH
	level_text = _label(bars, "", 15, PAPER)
	experience = _bar(bars, GOLD)
	weapon_panel = _corner_panel(Control.PRESET_BOTTOM_RIGHT, Vector2(-314, -126), Vector2(292, 82))
	var loadout := GridContainer.new()
	loadout.columns = 2
	loadout.add_theme_constant_override("h_separation", 10)
	loadout.add_theme_constant_override("v_separation", 3)
	weapon_panel.add_child(loadout)
	for index in Rules.MAX_WEAPONS:
		weapon_slots.append(_label(loadout, "", 14, PAPER))

	status_panel = _corner_panel(Control.PRESET_CENTER_BOTTOM, Vector2(-265, -103), Vector2(530, 43))
	status = _label(status_panel, "", 17, PAPER)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls = _label(self, "", 15, PAPER)
	controls.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	controls.offset_left = -380
	controls.offset_right = 380
	controls.offset_top = -37
	controls.offset_bottom = -8
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_constant_override("outline_size", 6)
	controls.add_theme_color_override("font_outline_color", INK)

	notice = _label(self, "", 26, GOLD)
	notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice.offset_left = -340
	notice.offset_right = 340
	notice.offset_top = 110
	notice.offset_bottom = 154
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_constant_override("outline_size", 8)
	notice.add_theme_color_override("font_outline_color", INK)
	notice.hide()

	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.14, 0.10, 0.24, 0.65)
	add_child(overlay)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overlay.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	panels = BoxContainer.new()
	panels.add_theme_constant_override("separation", 16)
	center.add_child(panels)
	card = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", _style(INK, BORDER, 23, 20))
	panels.add_child(card)
	dialog = _column(card)
	dialog.add_theme_constant_override("separation", 9)
	overlay.hide()
	get_viewport().size_changed.connect(_fit_menu)

func _fit_menu() -> void:
	var width := get_viewport().get_visible_rect().size.x
	panels.vertical = width < 895.0
	card.custom_minimum_size.x = minf(665.0 if is_instance_valid(loadout_grid) else 530.0, width - 28.0)
	if is_instance_valid(stats_panel):
		stats_panel.custom_minimum_size.x = card.custom_minimum_size.x if panels.vertical else 324.0
	if is_instance_valid(loadout_grid):
		loadout_grid.columns = 2 if width >= 660.0 else 1

func set_location(title: String, in_arena: bool, color: Color) -> void:
	area_title.text = title
	area_title.add_theme_color_override("font_color", color)
	vitals.visible = in_arena
	weapon_panel.visible = in_arena

func set_status(message: String) -> void:
	status.text = message
	status_panel.visible = not message.is_empty()

func set_balances(balances: Array[int]) -> void:
	for index in wallet.size():
		wallet[index].text = "%d  %s" % [balances[index], Rules.CRYSTAL_NAMES[index]]

func set_vitals(current_health: float, current_level: int, xp: int, goal: int) -> void:
	health.value = current_health
	health_text.text = "%d / %d HP" % [ceili(current_health), int(Rules.PLAYER_MAX_HEALTH)]
	experience.max_value = goal
	experience.value = xp
	level_text.text = "Level %d   ·   %d / %d XP" % [current_level, mini(xp, goal), goal]

func set_weapons(spells: Array[Dictionary]) -> void:
	for index in weapon_slots.size():
		var slot := weapon_slots[index]
		slot.visible = index < spells.size()
		if slot.visible:
			var spell := spells[index]
			slot.text = "%s  %d" % [spell.data.name, spell.level]
			slot.add_theme_color_override("font_color", spell.data.color)

func set_controls(in_arena: bool) -> void:
	var look := "Mouse / Left and Right to look" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else "Click to look / Left and Right to turn"
	var hint := "WASD Move   ·   %s   ·   P Pause" % look
	if in_arena:
		hint = "WASD Move   ·   %s   ·   Space Jump   ·   E Dash   ·   P Pause" % look
	if controls.text != hint:
		controls.text = hint

func hide_notice() -> void:
	if notice_tween and notice_tween.is_valid():
		notice_tween.kill()
	notice.hide()

func flash(message: String, color: Color = GOLD) -> void:
	hide_notice()
	notice.text = message
	notice.add_theme_color_override("font_color", color)
	notice.modulate.a = 1.0
	notice.show()
	notice_tween = create_tween()
	notice_tween.tween_interval(2.2)
	notice_tween.tween_property(notice, "modulate:a", 0.0, 0.4)
	notice_tween.tween_callback(notice.hide)

func open_menu(title: String, description: String) -> void:
	if is_instance_valid(stats_panel):
		panels.remove_child(stats_panel)
		stats_panel.queue_free()
		stats_panel = null
	_clear_children(dialog)
	loadout_grid = null
	actions.clear()
	_label(dialog, title, 31, GOLD)
	var intro := _label(dialog, description, 16, SECONDARY)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_options = _column(dialog)
	menu_options.add_theme_constant_override("separation", 5)
	_fit_menu()
	overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_loadout(unlocked: Array[int], equipped: Array[int], toggle: Callable, start: Callable, back: Callable) -> void:
	var focused_index := actions.find(get_viewport().gui_get_focus_owner())
	_clear_children(menu_options)
	actions.clear()
	var grid := GridContainer.new()
	loadout_grid = grid
	menu_options.add_child(grid)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	for index in unlocked:
		var spell: Dictionary = Rules.WEAPONS[index]
		var selected := index in equipped
		var button := _option(grid, spell.name, spell.description, spell.color, toggle.bind(index), "Equipped" if selected else "", true)
		button.disabled = not selected and equipped.size() >= Rules.MAX_WEAPONS
		button.set_pressed_no_signal(selected)
	_label(menu_options, "%d / %d equipped" % [equipped.size(), Rules.MAX_WEAPONS], 15, GOLD)
	var footer := HBoxContainer.new()
	menu_options.add_child(footer)
	var begin := _option(footer, "Enter arena", "", GOLD, start)
	begin.disabled = equipped.is_empty()
	_option(footer, "Back to Portal Hall", "", SECONDARY, back)
	_fit_menu()
	if focused_index >= 0 and focused_index < actions.size() and not actions[focused_index].disabled:
		actions[focused_index].grab_focus()
	elif not begin.disabled:
		begin.grab_focus.call_deferred()

func show_stats(spells: Array[Dictionary], player_level: int, hp: float) -> void:
	stats_panel = PanelContainer.new()
	stats_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stats_panel.add_theme_stylebox_override("panel", _style(INK, BORDER, 17, 16))
	panels.add_child(stats_panel)
	var content := _column(stats_panel)
	_label(content, "Spell stats  ·  Level %d" % player_level, 21, GOLD)
	_label(content, "%d / %d HP" % [ceili(hp), int(Rules.PLAYER_MAX_HEALTH)], 15, PAPER)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(408.0, 28.0 * spells.size() + 24.0 * _stat_count(spells))
	content.add_child(scroll)
	var details := _column(scroll)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spell in spells:
		_label(details, "%s  ·  Lv %d" % [spell.data.name, spell.level], 16, spell.data.color)
		var grid := GridContainer.new()
		grid.columns = 2
		details.add_child(grid)
		for stat in spell.stats:
			var key := _label(grid, Rules.SPELL_STAT_NAMES[stat], 14, SECONDARY)
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var value := _label(grid, Spellbook.stat_text(stat, spell.stats[stat]), 14, PAPER)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fit_menu()

func _stat_count(spells: Array[Dictionary]) -> int:
	var count := 0
	for spell in spells:
		count += spell.stats.size()
	return count

func add_option(title: String, description: String, color: Color, action: Callable, badge := "") -> void:
	var button := _option(menu_options, title, description, color, action, badge)
	if actions.size() == 1:
		button.grab_focus.call_deferred()

func _option(parent: Control, title: String, description: String, color: Color, action: Callable, badge := "", toggle := false) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 52 if description.is_empty() else 72)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = toggle
	button.add_theme_stylebox_override("normal", _style(Color("383058"), Color("685781")))
	button.add_theme_stylebox_override("hover", _style(Color("51416f"), color))
	button.add_theme_stylebox_override("pressed", _style(Color("594379"), color))
	button.add_theme_stylebox_override("disabled", _style(Color("312b48"), Color("4b4264")))
	var focus := _style(Color.TRANSPARENT, GOLD, 0, 0)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(action)
	parent.add_child(button)
	actions.append(button)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.offset_top = 5
	row.offset_bottom = -5
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	_gem_icon(row, color, 7.0)
	var body := _column(row)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_theme_constant_override("separation", 0)
	var heading_row := HBoxContainer.new()
	heading_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(heading_row)
	var title_label := _label(heading_row, title, 17, color)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not badge.is_empty():
		_label(heading_row, badge, 14, PAPER)
	if not description.is_empty():
		var detail := _label(body, description, 14, SECONDARY)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

func _gem_icon(parent: Control, color: Color, radius: float) -> void:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2.ONE * (radius * 2.0 + 2.0)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	var gem := Polygon2D.new()
	gem.position = slot.custom_minimum_size * 0.5
	gem.polygon = PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
	gem.scale = Vector2.ONE * radius
	gem.color = color
	slot.add_child(gem)

func choose_option(index: int) -> void:
	if index >= 0 and index < actions.size() and not actions[index].disabled:
		actions[index].pressed.emit()

func close_menu() -> void:
	overlay.hide()

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _corner_panel(anchor: int, offset: Vector2, dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(anchor)
	panel.position = offset
	panel.custom_minimum_size = dimensions
	panel.add_theme_stylebox_override("panel", _style(Color(INK, 0.95), BORDER))
	add_child(panel)
	return panel

func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	parent.add_child(column)
	return column

func _label(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _bar(parent: Control, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("background", _style(Color("544568"), Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(color, Color.TRANSPARENT, 0, 0))
	parent.add_child(bar)
	return bar

func _style(color: Color, border: Color, margin_x := 15, margin_y := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style
