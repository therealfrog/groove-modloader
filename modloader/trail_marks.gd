extends MeshInstance3D
## A mod's trail: its picture (an SVG or PNG) stamped flat on the ground, one
## stamp per footfall or every so many metres. The oldest stamps fade out and
## are dropped. Laid just above the terrain like the game's own tyre track.

const LIFT := 0.02               ## above the ground, so it does not flicker against it

var max_marks := 80
var opacity := 0.85
var _stamps: Array = []          ## each: four corners (global), in the picture's order
var _mesh := ImmediateMesh.new()


func _init() -> void:
	mesh = _mesh
	top_level = true             # stamps stay where they were put while the rider moves on
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func setup(picture: Texture2D, p_max: int, p_opacity: float) -> void:
	max_marks = maxi(p_max, 1)
	opacity = clampf(p_opacity, 0.0, 1.0)
	# The drawn ground is a mesh of flat triangles, so in places it sits a few
	# centimetres above the true ground height and would cover a stamp. Each
	# stamp is therefore drawn a little nearer the camera, along the line of
	# sight: it stays put on screen but always wins against the ground under it.
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, world_vertex_coords, specular_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform float toward = 0.25;
void vertex() {
	VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * toward;
}
void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb * COLOR.rgb;
	ALPHA = c.a * COLOR.a;
	ROUGHNESS = 1.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("picture", picture)
	material_override = m
	global_transform = Transform3D.IDENTITY


## One stamp centred on `at` (global), the picture's top pointing along
## `forward`, `size` = (width, length) in metres. `height_fn(x, z)` gives the
## ground height, so each corner hugs the slope; without one the stamp is flat.
## `lift` is how far over that height to lay it: on a real-map route the game lays
## the trail itself a few centimetres over the ground, and a stamp under it would
## stay hidden until that piece of trail had moved on.
func stamp(at: Vector3, forward: Vector3, size: Vector2, height_fn: Callable, lift := LIFT) -> void:
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	if f.length() < 0.5:
		f = Vector3.BACK
	var r := f.cross(Vector3.UP)                 # the rider's right
	var corners := PackedVector3Array()
	for c in [f * 0.5 * size.y - r * 0.5 * size.x, f * 0.5 * size.y + r * 0.5 * size.x,
			-f * 0.5 * size.y + r * 0.5 * size.x, -f * 0.5 * size.y - r * 0.5 * size.x]:
		var p: Vector3 = at + c
		p.y = (float(height_fn.call(p.x, p.z)) if height_fn.is_valid() else at.y) + maxf(lift, LIFT)
		corners.append(p)
	_stamps.append(corners)
	if _stamps.size() > max_marks:
		_stamps.pop_front()
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _stamps.is_empty():
		return
	const UVS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := _stamps.size()
	for i in n:
		# Stamps stay solid, then fade over the last third of their life (a
		# stamp's life is max_marks newer stamps).
		var age := float(n - 1 - i) / float(max_marks)          # 0 = newest, 1 = about to go
		var col := Color(1, 1, 1, opacity * clampf((1.0 - age) * 3.0, 0.0, 1.0))
		var c: PackedVector3Array = _stamps[i]
		for k in [0, 1, 2, 0, 2, 3]:
			_mesh.surface_set_normal(Vector3.UP)
			_mesh.surface_set_color(col)
			_mesh.surface_set_uv(UVS[k])
			_mesh.surface_add_vertex(c[k])
	_mesh.surface_end()
