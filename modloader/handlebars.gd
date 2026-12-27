extends RefCounted
## Turns a rider's handlebars, fork and front wheel to where they steer, hands and all.
##
## The game's bikes are drawn in one piece, bars and frame together. So the first time a
## bike is steered, every piece of it (a tube, a grip) that sits on or in front of its
## steering axis, the head tube's line, is taken off the rest and hung on a pivot there. A mod's own bike is left as it is.

const AT := Vector3(0.0, 0.585, 0.485)           ## a point on the axis, in the rider's space,
const UP := Vector3(0.0, 0.958, -0.287)          ## and its way up: head tubes lean back some 17°
const BARS_UP := 0.86                            ## the bars sweep back past the axis, so up here
const BARS_OUT := 0.045                          ## whatever is this far to the side is theirs
const BARS_FROM := 0.3
const NEAR := 0.04                               ## this close behind the axis is on it (the head tube, a fork)
const SLOW_TURN := 0.5                           ## radians at walking pace with the wheel hard over
const FAST_TURN := 0.2                           ## and at speed, where a bike needs far less
const GRIP := Vector3(0.0, 0.045, -0.035)        ## the palm on the grip, as the game puts it

static var _cuts := {}                           ## a mesh of the game's -> [what stays, what turns]

var rider: Node3D
var angle := 0.0                                 ## radians, + = to the right
var _pivot: Node3D


func _init(p_rider: Node3D) -> void:
	rider = p_rider


## Does this rider sit on one of the game's bikes, on a Groove whose rider we know?
static func fits(r: Node3D) -> bool:
	var wheel = r.get("_front_wheel")
	if not wheel is Node3D or not r.get("_body") is Node3D or not r.get("_bar_at") is Vector3:
		return false
	var n: Node = wheel                  # hidden, itself or what it is in, under a mod's horse
	while n != r:
		if not n is Node3D or not n.visible:
			return false
		n = n.get_parent()
	return true


## `steer` -1 left .. 1 right. After the game has posed the rider.
func turn(steer: float, speed: float, delta: float) -> void:
	var to := steer * lerpf(SLOW_TURN, FAST_TURN, clampf(speed / 8.0, 0.0, 1.0))
	angle = lerpf(angle, to, 1.0 - exp(-10.0 * delta))
	if absf(angle) < 0.004:
		if _pivot != null:
			_pivot.transform = Transform3D(Basis.IDENTITY, AT)
		return
	if _pivot == null:
		_cut_loose()
	_pivot.transform = Transform3D(Basis(UP, -angle), AT)      # (forward is +Z, so right is -X)
	_hands()


func _cut_loose() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Steering"
	_pivot.position = AT
	rider.add_child(_pivot)
	var wheel: Node3D = rider._front_wheel
	var leave := [_pivot, rider._body, wheel, rider.get("_rear_wheel"), rider.get("_headlight"),
		rider.get("_crank_l"), rider.get("_crank_r"), rider.get("_pedal_l"), rider.get("_pedal_r"), rider.get("_bmx_crank")]
	var meshes: Array[MeshInstance3D] = []
	for child in rider.get_children():
		if child in leave or not child is Node3D:
			continue
		if child is MeshInstance3D:
			meshes.append(child)
		for mi: MeshInstance3D in child.find_children("*", "MeshInstance3D", true, false):
			meshes.append(mi)
	for mi in meshes:
		_split(mi)
	wheel.reparent(_pivot)


func _split(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var place := rider.global_transform.affine_inverse() * mi.global_transform
	var key := [mi.mesh, place.origin.snapped(Vector3.ONE * 0.001), place.basis.get_euler().snapped(Vector3.ONE * 0.01)]
	if not _cuts.has(key):
		_cuts[key] = _cut(mi.mesh, place)
	var both: Array = _cuts[key]
	if both[1].mesh == null:
		return
	var paints := []
	for i in mi.mesh.get_surface_count():
		var own := mi.get_surface_override_material(i)
		paints.append(own if own != null else mi.mesh.surface_get_material(i))
	var front := MeshInstance3D.new()
	front.material_override = mi.material_override
	front.cast_shadow = mi.cast_shadow
	front.layers = mi.layers
	_pivot.add_child(front)
	front.transform = Transform3D(Basis.IDENTITY, -AT) * place
	_dress(front, both[1], paints)
	_dress(mi, both[0], paints)


static func _dress(mi: MeshInstance3D, part: Dictionary, paints: Array) -> void:
	mi.mesh = part.mesh
	for i in part.from.size():
		mi.set_surface_override_material(i, paints[part.from[i]])


## A mesh in two: {mesh (null when nothing is left), from: the old surface each new one came from}.
static func _cut(mesh: Mesh, place: Transform3D) -> Array:
	var out := [{"mesh": null, "from": []}, {"mesh": null, "from": []}]
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			idx = arrays[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx = PackedInt32Array(range(pts.size()))
		var stays := PackedInt32Array()
		var turns := PackedInt32Array()
		var piece := _pieces(pts, idx)
		var middle := {}                     # piece -> its corners' sum and how many
		for i in idx:
			var m: Array = middle.get(piece[i], [Vector3.ZERO, 0])
			middle[piece[i]] = [m[0] + pts[i], m[1] + 1]
		var ours := {}
		for k in middle:
			ours[k] = _turns(place * (middle[k][0] / middle[k][1]))
		for t in range(0, idx.size() - 2, 3):
			if ours[piece[idx[t]]]:
				turns.append_array([idx[t], idx[t + 1], idx[t + 2]])
			else:
				stays.append_array([idx[t], idx[t + 1], idx[t + 2]])
		var halves := [stays, turns]
		for h in 2:
			if halves[h].is_empty():
				continue
			if out[h].mesh == null:
				out[h].mesh = ArrayMesh.new()
			var part := arrays.duplicate()
			part[Mesh.ARRAY_INDEX] = halves[h]
			out[h].mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
			out[h].from.append(s)
	return out


## Which piece each corner is part of: corners at one spot, or of one triangle, are together.
static func _pieces(pts: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var up := PackedInt32Array(range(pts.size()))
	var at := {}
	for i in pts.size():
		var spot := pts[i].snapped(Vector3.ONE * 0.0002)
		if at.has(spot):
			up[i] = at[spot]
		else:
			at[spot] = i
	for t in range(0, idx.size() - 2, 3):
		var a := _top(up, idx[t])
		for k in [1, 2]:
			var b := _top(up, idx[t + k])
			up[b] = a
	for i in pts.size():
		up[i] = _top(up, i)
	return up


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i


## Is this spot of the bike (in the rider's space) part of what the bars turn?
static func _turns(p: Vector3) -> bool:
	if p.y > BARS_UP and p.z > BARS_FROM and absf(p.x) > BARS_OUT:
		return true
	return p.z > AT.z + (p.y - AT.y) * UP.z / UP.y - NEAR


## The game has put the hands where straight bars would be: pose the rider again, holding these.
func _hands() -> void:
	var body = rider.get("_mixamo")
	if body == null or not body.is_ready() or not rider.has_method("_pose_mixamo") or rider.get("_swing") > 0.0:
		return
	var left: Vector3 = rider._bb + rider._pedal_offset(rider.crank_angle + PI, 0.16)
	var right: Vector3 = rider._bb + rider._pedal_offset(rider.crank_angle, -0.16)
	if rider._stopped > 0.0:
		left = left.lerp(rider.FOOT_DOWN, smoothstep(0.0, 1.0, rider._stopped))
	if rider._kick > 0.0:
		left = left.lerp(rider.KICK_POS, sin(PI * rider._kick))
	var out: float = rider.get("_grip_x") if rider.get("_grip_x") != null else 0.27
	var held := func(side: float) -> Vector3: return _pivot.transform * (rider._bar_at + Vector3(side * out, 0.0, 0.0) + GRIP - AT)
	body.pose(Vector3(0.0, 1.0, -0.14), rider.lean_amount, left, right, held.call(1.0), held.call(-1.0))
