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
var _told := false               ## the panel has opened itself once to show broken mods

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
	loader.controls.setup_changed.connect(_refresh)
	loader.updater.changed.connect(_refresh)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	var home := _on_home_screen()
	_button.visible = home and _panel == null
	_button.text = "Mods" if loader.problems == 0 else "Mods  ·  %d problem%s" % [loader.problems, "" if loader.problems == 1 else "s"]
	if loader.updater.state in ["available", "done"]:
		_button.text += "  ·  update" if loader.updater.state == "available" else "  ·  restart to update"
	# A mod that should load but cannot: say so as soon as the menu is up, once.
	if home and _panel == null and loader.problems > 0 and not _told:
		_told = true
		_open()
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
	p.custom_minimum_size = Vector2(680, 0)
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
	# As tall as the window allows: the game's menu text is large in its glass look.
	scroll.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 300.0, 300.0, 560.0))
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
	if loader.controls.setting_up():
		loader.controls.cancel_setup()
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
	if loader.controls.setting_up():
		_wheel_setup()
		return
	var u: Node = loader.updater
	var news: bool = u.state in ["available", "getting", "done"] or (u.state == "failed" and u.latest != "")
	if news:                         # something to do about it: first thing in the panel
		_updates()
	if loader.game_characters() != null:
		# A newer Groove lists the mods' characters in its own Character screen.
		if not loader.bikes.is_empty() or loader.mods.any(func(m): return not m.people.is_empty()):
			var note := _label(_body, "Pick mod characters in Groove's Character screen: people under Body, things to ride under Bike.", 15, 500, DIM)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		_section("Character")
		_choice("The game's own bike", "Fat bike in the snow, city bike everywhere else", loader.selected == "", func() -> void: loader.select(""))
		for b in loader.bikes:
			var where: String = {"all": "every scene", "not_snow": "every scene but the snow", "snow": "the snow only"}[b.scenes]
			var mod := _mod_of(b.mod_id)
			var key: String = b.key
			var moves: String = {"mount": "walks and gallops", "car": "drives"}.get(b.kind, "pedals")
			_choice(b.name, "%s · %s · %s" % [mod.get("name", b.mod_id), moves, where], loader.selected == key, func() -> void: loader.select(key))
	# What rides the bike: the trainer or a mod's controls, like a steering wheel.
	var ways: Array = loader.controls.choices()
	if not ways.is_empty():
		_ride_with(ways)
	# Where the ride is shown: a mod's own script can move the view for a device that is plugged in.
	if not loader.mod_displays.is_empty():
		_show_on()
	# Splash screens: the picture while the game opens and while a level loads.
	if not loader.splashes.is_empty():
		_section("Splash screens")
		var now: String = loader.current_splash().get("key", "")
		_choice("The game's own" if loader.game_has_own_splash() else "Plain", "The picture that comes with Groove" if loader.game_has_own_splash() else "Dark blue, no picture", now == "", func() -> void: loader.select_splash(""))
		for sp in loader.splashes:
			var id: String = sp.key
			_choice(sp.name, "While the game opens (from the next start) and while levels load", now == id, func() -> void: loader.select_splash(id))
	_section("Competitions")
	var why: PackedStringArray = loader.competition_reasons()
	if why.is_empty():
		_label(_body, "✓ Nothing here keeps you out of a competition.", 13, 500, GREEN).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for r in why:
		_label(_body, "✕ Not allowed: " + r, 13, 500, YELLOW).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_section("Installed mods")
	if loader.mods.is_empty():
		_label(_body, "No mods yet. Put a mod's .zip file in the mods folder, then press Reload.", 15, 500, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Mods that need fixing come first, then the ones waiting on their load.txt.
	var rows: Array = loader.mods.duplicate()
	var rank := func(m: Dictionary) -> int:
		return 0 if (not m.errors.is_empty() and not m.get("hold", false)) else (1 if m.get("hold", false) else 2)
	rows.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	for m in rows:
		_mod_row(m)
	if not news:
		_updates()


func _ride_with(ways: Array) -> void:
	_section("Ride with")
	var wheel := ""
	for c: Dictionary in ways:
		if c.setup:
			wheel = c.key
		var pick: String = c.key
		_choice(c.name, c.about, loader.controls.picked == pick, func() -> void:
			if c.setup and loader.controls.wheel.is_empty():
				loader.controls.start_setup(pick)
			else:
				loader.pick_controls(pick))
	if wheel != "":
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_body.add_child(row)
		_make_button(row, "Set up wheel", func() -> void: loader.controls.start_setup(wheel))
		var plugged := PackedStringArray()
		for id in Input.get_connected_joypads():
			plugged.append(Input.get_joy_name(id))
		var see := _label(row, "Plugged in: " + ", ".join(plugged) if not plugged.is_empty() else "No wheel plugged in", 13, 500, DIM)
		see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		see.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		see.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(_body, "With a trainer connected you still pedal, and these only steer and brake. Without one, the gas is not real exercise, so please don't share those rides as workouts.", 13, 500, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_on() -> void:
	_section("Show on")
	var now: String = loader.display.picked
	_choice("The screen only", "The view the game gives", now == "", func() -> void: loader.pick_display(""))
	for d: Dictionary in loader.mod_displays:
		var key: String = d.key
		var about: String = d.about
		if now == key and loader.display.status() != "":
			about = loader.display.status() if about == "" else "%s · %s" % [about, loader.display.status()]
		_choice(d.name, about, now == key, func() -> void: loader.pick_display(key))
	var plugged := PackedStringArray()
	for id in Input.get_connected_joypads():
		plugged.append(Input.get_joy_name(id))
	_label(_body, "Plugged in: " + ", ".join(plugged) if not plugged.is_empty() else "Nothing is plugged in that Godot sees as a controller.", 13, 500, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(_body, "These mods run code their maker wrote, which can do anything a program can. Pick one only from someone you trust. It starts on a ride, when its device is plugged in.", 13, 500, YELLOW).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Setting up a wheel: one thing to do at a time; the panel moves on by itself when it is done.
func _wheel_setup() -> void:
	_section("Set up your steering wheel")
	_label(_body, loader.controls.setup_text(), 18, 700, TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(_body, "It goes on by itself." if not Input.get_connected_joypads().is_empty() else "No wheel is plugged in yet. Plug it in now.", 14, 500, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	_make_button(row, "Cancel", func() -> void: loader.controls.cancel_setup())
	if loader.controls.setup_can_skip():
		_make_button(row, "I don't have one", func() -> void: loader.controls.skip_step())


## A small heading, in the game's own section style when it has one.
## The loader's own updates: what is known, and the one thing to do about it.
func _updates() -> void:
	var u: Node = loader.updater
	_section("Updates")
	var line := ""
	var color := DIM
	match u.state:
		"checking": line = "Looking for a newer mod loader…"
		"latest": line = "✓ Groove Mod Loader %s is the newest." % loader.VERSION; color = GREEN
		"available": line = "Groove Mod Loader %s is out. You have %s." % [u.latest, loader.VERSION]; color = TEXT
		"getting": line = "Getting Groove Mod Loader %s…" % u.latest; color = TEXT
		"done": line = "✓ %s Restart Groove to use it." % u.message; color = GREEN
		"failed": line = "✕ " + u.message; color = YELLOW
		_: line = "Not looked yet."
	_label(_body, line, 14, 500, color).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	match u.state:
		"available":
			if u.can_install():
				_make_button(row, "Update now", func() -> void: u.install(), "primary")
			_make_button(row, "Download page", func() -> void: u.open_page())
		"done":
			_make_button(row, "Restart Groove", func() -> void: u.restart(), "primary")
		"failed":
			_make_button(row, "Try again", func() -> void: u.check())
			_make_button(row, "Download page", func() -> void: u.open_page())
		"latest", "idle":
			_make_button(row, "Look now", func() -> void: u.check())
	if u.state in ["latest", "idle", "failed", "available"]:
		_make_button(row, "Check when Groove starts: %s" % ("on" if u.on else "off"), func() -> void: loader.set_update_look(not u.on))


func _section(text: String) -> void:
	if _style and _style.has_method("section_label"):
		_style.section_label(_body, text, 12)
	else:
		_label(_body, text.to_upper(), 13, 700, CYAN)


## One thing to pick (a bike, a set of splash screens): a card with a round marker, the name and a line about it.
## The whole card is the button; the one being ridden is lit in cyan.
func _choice(title: String, sub: String, on: bool, pick: Callable) -> void:
	var p := _make_panel(_body, 12)
	if on:
		if p.has_method("set_tint"):          # the game's glass panel
			p.call("set_tint", Color(CYAN, 0.3))
		else:
			p.self_modulate = Color(0.75, 1.25, 1.5)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var dot := _Dot.new()
	dot.on = on
	dot.custom_minimum_size = Vector2(22, 22)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(dot)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_label(v, title, 15, 700, TEXT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := _label(v, sub, 12, 500, DIM)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			pick.call())
	p.mouse_entered.connect(func() -> void: p.modulate = Color(1.15, 1.15, 1.2))
	p.mouse_exited.connect(func() -> void: p.modulate = Color.WHITE)


## The round marker on a bike card: a ring, filled when that bike is chosen.
class _Dot extends Control:
	var on := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.5
		draw_arc(c, r, 0.0, TAU, 40, Color("00b7f5") if on else Color(0.957, 0.961, 0.961, 0.6), 2.0, true)
		if on:
			draw_circle(c, r - 4.0, Color("00b7f5"), true, -1.0, true)


func _mod_row(m: Dictionary) -> void:
	var p := _make_panel(_body, 12)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_label(top, "%s  %s" % [m.name, m.version], 16, 700, TEXT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var hold: bool = m.get("hold", false)
	if m.errors.is_empty() and not hold:
		if _style and _style.has_method("segmented"):   # the On / Off switch the game's Settings use
			_style.segmented(top, ["On", "Off"], 0 if m.enabled else 1, func(i: int) -> void: loader.set_enabled(m.id, i == 0))
		else:
			var t := CheckButton.new()
			t.button_pressed = m.enabled
			t.focus_mode = Control.FOCUS_NONE
			t.tooltip_text = "Switch this mod on or off"
			t.toggled.connect(func(on: bool) -> void: loader.set_enabled(m.id, on))
			top.add_child(t)
	var source: String = m.get("source", m.dir.get_file())
	_label(v, source if str(m.author).strip_edges() in ["", "?"] else "by %s · %s" % [m.author, source], 13, 500, DIM)
	if m.description != "":
		_label(v, m.description, 14, 500, TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if hold:
		_label(v, "Not loading: the load.txt in this mod says \"load = no\". Change it to \"load = yes\" when the mod is ready.", 13, 500, YELLOW).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not m.errors.is_empty():
		_label(v, "This mod cannot load yet. Fix %s in its settings.json, zip it again and press Reload:" % ("this" if m.errors.size() == 1 else "these"), 13, 700, RED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for e in m.errors:
		_label(v, "✕ " + e, 13, 500, RED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for w in m.warnings:
		_label(v, "! " + w, 13, 500, YELLOW).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if m.errors.is_empty() and not hold:
		_label(v, "✓ Working" if m.warnings.is_empty() else "✓ Loaded, with the small things above", 13, 500, GREEN)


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
