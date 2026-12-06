extends CanvasLayer
## The loading screen: shown while the game builds a ride or goes back to the
## menu, so it does not look frozen. The chosen mod's "loading" splash picture
## when there is one, the word "Loading" and a ring chasing its tail.
##
## The game builds a scene in one go on the main thread, so the first picture is
## pushed to the screen by hand (force_draw) before that work starts; the ring
## turns again as soon as frames flow, and the screen stays a moment so it is
## seen moving rather than flashing by.

const MIN_TIME := 0.9            ## never shorter than this, seconds
const CALM_TIME := 0.35          ## frames must have run smoothly for this long before it goes
const SMOOTH := 0.06             ## a frame under this many seconds counts as smooth
const FADE := 0.3
const INK := Color("000c18")

var loader: Node
var _root: Control
var _ring: Control
var _shown := 0.0
var _calm := 0.0
var _fading := false


func _ready() -> void:
	layer = 100
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


## The chosen mod's "loading" picture, or "".
func picture_path() -> String:
	return loader.current_splash().get("loading", "")


## Build it afresh next time (another splash mod was chosen, or the mods changed).
func reset() -> void:
	if _root and not visible:
		_root.queue_free()
		_root = null


func show_now() -> void:
	if _root == null:
		_build()
	_shown = 0.0
	_calm = 0.0
	_fading = false
	_root.modulate.a = 1.0
	visible = true
	# Put it on the screen now: the work that follows blocks every frame until it is done.
	RenderingServer.force_draw(true)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var path := picture_path()
	if path != "":
		var tex: Texture2D = loader.load_picture(path)
		if tex:
			var pic := TextureRect.new()
			pic.texture = tex
			pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_root.add_child(pic)
			# A shade rising from the bottom, so the word and the ring read on any picture.
			var shade := TextureRect.new()
			var grad := GradientTexture2D.new()
			grad.gradient = Gradient.new()
			grad.gradient.offsets = PackedFloat32Array([0.0, 1.0])
			grad.gradient.colors = PackedColorArray([Color(INK, 0.0), Color(INK, 0.85)])
			grad.fill_from = Vector2(0, 0)
			grad.fill_to = Vector2(0, 1)
			shade.texture = grad
			shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			shade.offset_top = -260.0
			shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			shade.stretch_mode = TextureRect.STRETCH_SCALE
			_root.add_child(shade)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -92.0
	row.offset_bottom = -28.0
	_root.add_child(row)
	_ring = _Ring.new()
	_ring.custom_minimum_size = Vector2(44, 44)
	_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_ring)
	var word := Label.new()
	word.text = "Loading"
	word.add_theme_font_size_override("font_size", 30)
	word.add_theme_color_override("font_color", Color("f4f5f5"))
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in ProjectSettings.get_global_class_list():      # the game's own type, when it has it
		if c["class"] == "HudStyle":
			var style: GDScript = load(c["path"])
			word.add_theme_font_override("font", style.font(700, 30))
	row.add_child(word)


func _process(delta: float) -> void:
	if not visible:
		return
	_ring.turn(delta)
	_shown += delta
	_calm = _calm + delta if delta < SMOOTH else 0.0
	if not _fading and _shown >= MIN_TIME and _calm >= CALM_TIME:
		_fading = true
		var t := create_tween()
		t.tween_property(_root, "modulate:a", 0.0, FADE)
		t.tween_callback(func() -> void: visible = false)


## A ring chasing its tail: a bright head going round, its tail fading out behind it.
class _Ring extends Control:
	const PIECES := 36
	const TAIL := 0.8             ## how much of the circle the tail covers
	const TURNS_PER_SECOND := 0.9
	var _angle := 0.0

	func turn(delta: float) -> void:
		_angle = fmod(_angle + minf(delta, 0.1) * TAU * TURNS_PER_SECOND, TAU)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		var width := maxf(4.0, r * 0.28)
		draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.12), width, true)
		var span := TAU * TAIL / PIECES
		for i in PIECES:
			var a := _angle - span * i
			var fade := 1.0 - float(i) / PIECES
			draw_arc(c, r, a - span * 1.15, a, 4, Color(0.0, 0.718, 0.961, fade * fade), width, true)
		draw_circle(c + Vector2(cos(_angle), sin(_angle)) * r, width * 0.5, Color(0.0, 0.718, 0.961), true, -1.0, true)
