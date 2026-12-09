extends CanvasLayer

const Rules = preload("res://scripts/consts.gd")
const INK := Color("141625")
const PAPER := Color("fff0e0")
const SECONDARY := Color("bdb5cb")
const GOLD := Color("efbf80")

var area_title: Label
var objective: Label
var wallet: Array[Label] = []
var vitals: PanelContainer
var health: ProgressBar
var experience: ProgressBar
var level_text: Label
var health_text: Label
var weapon_panel: PanelContainer
var weapon_text: Label
var weapon_detail: Label
var controls: Label
var status_panel: PanelContainer
var status: Label
var notice: Label
var notice_tween: Tween
var overlay: ColorRect
var dialog: VBoxContainer
var actions: Array[Button] = []

func _ready() -> void:
	var header := _corner_panel(Control.PRESET_TOP_LEFT, Vector2(23, 21), Vector2(345, 76))
	var header_content := _column(header)
	area_title = _label(header_content, "", 25, PAPER)
	objective = _label(header_content, "", 15, SECONDARY)
	var bank := _corner_panel(Control.PRESET_TOP_RIGHT, Vector2(-262, 21), Vector2(239, 48))
	var balances := HBoxContainer.new()
	balances.add_theme_constant_override("separation", 19)
	bank.add_child(balances)
	for color in Rules.CRYSTAL_COLORS:
		wallet.append(_label(balances, "", 16, color))

	vitals = _corner_panel(Control.PRESET_BOTTOM_LEFT, Vector2(23, -117), Vector2(274, 87))
	var bars := _column(vitals)
	health_text = _label(bars, "", 15, PAPER)
	health = _bar(bars, Color("df777c"))
	health.max_value = Rules.PLAYER_MAX_HEALTH
	level_text = _label(bars, "", 15, PAPER)
	experience = _bar(bars, GOLD)
	weapon_panel = _corner_panel(Control.PRESET_BOTTOM_RIGHT, Vector2(-269, -106), Vector2(246, 71))
	var loadout := _column(weapon_panel)
	weapon_text = _label(loadout, "", 22, PAPER)
	weapon_detail = _label(loadout, "", 14, SECONDARY)

	status_panel = _corner_panel(Control.PRESET_CENTER_BOTTOM, Vector2(-260, -105), Vector2(520, 43))
	status = _label(status_panel, "", 17, PAPER)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls = _label(self, "", 15, PAPER)
	controls.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	controls.offset_left = -380
	controls.offset_right = 380
	controls.offset_top = -46
	controls.offset_bottom = -14
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_constant_override("outline_size", 6)
	controls.add_theme_color_override("font_outline_color", INK)

	notice = _label(self, "", 26, GOLD)
	notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice.offset_left = -340
	notice.offset_right = 340
	notice.offset_top = 103
	notice.offset_bottom = 153
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_constant_override("outline_size", 8)
	notice.add_theme_color_override("font_outline_color", INK)
	notice.hide()

	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.075, 0.13, 0.78)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 430
	card.add_theme_stylebox_override("panel", _style(INK, Color("66566c"), 22, 18))
	center.add_child(card)
	dialog = _column(card)
	dialog.add_theme_constant_override("separation", 9)
	overlay.hide()

func set_location(title: String, in_arena: bool, color: Color) -> void:
	area_title.text = title
	area_title.add_theme_color_override("font_color", color)
	vitals.visible = in_arena
	weapon_panel.visible = in_arena

func set_status(message: String) -> void:
	status.text = message
	status_panel.visible = not message.is_empty()

func set_balances(balances: Array[int]) -> void:
	wallet[0].text = "%d Green" % balances[0]
	wallet[1].text = "%d Blue" % balances[1]

func set_vitals(current_health: float, current_level: int, xp: int, goal: int) -> void:
	health.value = current_health
	health_text.text = "%d / %d HP" % [ceili(current_health), int(Rules.PLAYER_MAX_HEALTH)]
	experience.max_value = goal
	experience.value = xp
	level_text.text = "Level %d   ·   %d / %d XP" % [current_level, xp, goal]

func set_weapon(weapon: Dictionary) -> void:
	weapon_text.text = weapon.name
	weapon_text.add_theme_color_override("font_color", weapon.color)
	weapon_detail.text = "Auto-fire  ·  %.0fm range" % weapon.range

func set_controls(in_arena: bool) -> void:
	var look := "Mouse or Left/Right to look" if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else "Click or use Left/Right to look"
	controls.text = "WASD Move   ·   %s   ·   Space Jump   ·   E Dash   ·   P Pause" % look if in_arena else "WASD Move   ·   %s   ·   P Pause" % look

func flash(message: String, color: Color = GOLD) -> void:
	if notice_tween and notice_tween.is_valid():
		notice_tween.kill()
	notice.text = message
	notice.add_theme_color_override("font_color", color)
	notice.modulate.a = 1.0
	notice.show()
	notice_tween = create_tween()
	notice_tween.tween_interval(2.2)
	notice_tween.tween_property(notice, "modulate:a", 0.0, 0.4)
	notice_tween.tween_callback(notice.hide)

func open_menu(title: String, description: String) -> void:
	for child in dialog.get_children():
		dialog.remove_child(child)
		child.queue_free()
	actions.clear()
	_label(dialog, title, 29, GOLD)
	_label(dialog, description, 16, SECONDARY)
	overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func add_option(title: String, description: String, color: Color, action: Callable) -> void:
	var button := Button.new()
	button.text = "%d   %s\n      %s" % [actions.size() + 1, title, description]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 60
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", color)
	button.add_theme_stylebox_override("normal", _style(Color("252437"), Color("4d455c")))
	button.add_theme_stylebox_override("hover", _style(Color("343049"), color))
	button.add_theme_stylebox_override("pressed", _style(Color("403655"), color))
	button.pressed.connect(action)
	dialog.add_child(button)
	actions.append(button)

func choose_option(index: int) -> void:
	if index >= 0 and index < actions.size():
		actions[index].pressed.emit()

func close_menu() -> void:
	overlay.hide()

func _corner_panel(anchor: int, offset: Vector2, dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(anchor)
	panel.position = offset
	panel.custom_minimum_size = dimensions
	panel.add_theme_stylebox_override("panel", _style(Color(0.078, 0.086, 0.145, 0.94), Color("50485e")))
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
	bar.custom_minimum_size.y = 5
	bar.add_theme_stylebox_override("background", _style(Color("343246"), Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(color, Color.TRANSPARENT, 0, 0))
	parent.add_child(bar)
	return bar

func _style(color: Color, border: Color, margin_x := 15, margin_y := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style
