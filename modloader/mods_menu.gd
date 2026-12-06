extends CanvasLayer
## The Mods button and panel. The button shows on the game's home screen only;
## the panel lists every mod (with its problems, if any), switches mods on and
## off and picks the bike to ride. Styled with the game's own HudStyle when the
## game has it, so it looks part of the game; plain Godot controls otherwise.

var loader: Node
var _style: GDScript             ## the game's HudStyle, or null
var _button: Button
var _dim: ColorRect
var _panel: Control
var _body: VBoxContainer
var _check := 0.0

const CYAN := Color("00b7f5")
const YELLOW := Color("feb801")
const RED := Color("dc352d")
const GREEN := Color("3ccf6a")
const TEXT := Color("f4f5f5")
const DIM := Color(0.957, 0.961, 0.961, 0.6)


func _ready() -> void:
	layer = 90
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == "HudStyle":
			_style = load(c["path"])
	var corner := MarginContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.add_theme_constant_override("margin_left", 18)
	corner.add_theme_constant_override("margin_bottom", 18)
	add_child(corner)
	_button = _make_button(corner, "Mods", _open, "secondary")
	_button.tooltip_text = "Groove Mod Loader %s" % loader.VERSION
	_button.visible = false
	loader.mods_changed.connect(_refresh)
	loader.selection_changed.connect(_refresh)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	var home := _on_home_screen()
	_button.visible = home and _panel == null
	if _panel and not home:
		_close()


## The Mods button belongs to the home screen; rides and settings stay untouched.
func _on_home_screen() -> bool:
	var scene := get_tree().current_scene
	if scene == null or scene.get_script() == null:
		return false
	return (scene.get_script() as Script).resource_path.get_file() == "home_screen.gd" and _top_is(scene)


## Nothing (a dialog, a settings screen) is open over the home screen.
func _top_is(scene: Node) -> bool:
	for n in get_tree().root.get_children():
		if n != scene and n is Control and n.visible and n.get_index() > scene.get_index():
			return false
	return true


func _open() -> void:
	if _panel:
		return
	_dim = ColorRect.new()
	_dim.color = Color(0, 0.02, 0.06, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_close())
	add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = center
	var p := _make_panel(center, 18)
	p.custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_label(head, "Mods", 28, 700, TEXT)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_label(head, "Groove Mod Loader %s" % loader.VERSION, 13, 500, DIM)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	_make_button(foot, "Open mods folder", func() -> void: OS.shell_open(loader.mods_dir))
	_make_button(foot, "Reload", func() -> void: loader.scan())
	var gap2 := Control.new()
	gap2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap2)
	_make_button(foot, "Done", _close, "primary")
	_refresh()


func _close() -> void:
	if _dim:
		_dim.queue_free()
	if _panel:
		_panel.queue_free()
	_dim = null
	_panel = null
	_body = null


func _refresh() -> void:
	if _body == null:
		return
	for c in _body.get_children():
		c.queue_free()
	_label(_body, "BIKE", 13, 700, CYAN)
	_choice("The game's own bike", "Fat bike in the snow, city bike everywhere else", "")
	for b in loader.bikes:
		var where: String = {"all": "every scene", "not_snow": "every scene but the snow", "snow": "the snow only"}[b.scenes]
		var mod := _mod_of(b.mod_id)
		_choice(b.name, "%s · %s · %s" % [mod.get("name", b.mod_id), "walks and gallops" if b.kind == "mount" else "pedals", where], b.key)
	_label(_body, "INSTALLED MODS", 13, 700, CYAN)
	if loader.mods.is_empty():
		_label(_body, "No mods yet. Put a mod's .zip file in the mods folder, then press Reload.", 15, 500, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for m in loader.mods:
		_mod_row(m)


func _choice(title: String, sub: String, key: String) -> void:
	var on: bool = loader.selected == key
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = ("●  " if on else "○  ") + title + "\n      " + sub
	b.add_theme_font_size_override("font_size", 15)
	if _style:
		b.add_theme_font_override("font", _style.font(500, 15))
		_style.style_button(b, "secondary" if on else "ghost", 14, 9)
	b.pressed.connect(func() -> void: loader.select(key))
	_body.add_child(b)


func _mod_row(m: Dictionary) -> void:
	var p := _make_panel(_body, 12)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_label(top, "%s  %s" % [m.name, m.version], 18, 700, TEXT)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	if m.errors.is_empty():
		var t := CheckButton.new()
		t.button_pressed = m.enabled
		t.focus_mode = Control.FOCUS_NONE
		t.tooltip_text = "Switch this mod on or off"
		t.toggled.connect(func(on: bool) -> void: loader.set_enabled(m.id, on))
		top.add_child(t)
	_label(v, "by %s · %s" % [m.author, m.get("source", m.dir.get_file())], 13, 500, DIM)
	if m.description != "":
		_label(v, m.description, 14, 500, TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for e in m.errors:
		_label(v, "✕ " + e, 13, 500, RED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for w in m.warnings:
		_label(v, "! " + w, 13, 500, YELLOW).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if m.errors.is_empty() and m.warnings.is_empty():
		_label(v, "✓ Working", 13, 500, GREEN)


func _mod_of(id: String) -> Dictionary:
	for m in loader.mods:
		if m.id == id:
			return m
	return {}


func _label(parent: Control, text: String, size: int, weight: int, color: Color) -> Label:
	if _style:
		return _style.label(parent, text, size, weight, color)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _make_button(parent: Control, text: String, on_pressed: Callable, kind := "ghost") -> Button:
	if _style:
		return _style.button(parent, text, 15, on_pressed, kind)
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b


func _make_panel(parent: Control, pad: int) -> PanelContainer:
	if _style:
		return _style.panel(parent, _style.PANEL, _style.RADIUS, pad)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.008, 0.055, 0.12, 0.92)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(pad)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p
