extends Node3D
## Rides a mod bike: put under the game's Rider by the mod loader. It hides the
## game's bike, shows the mod's model, spins its wheels or plays its walk and
## gallop animations by speed, and sits the rider on it every frame, after the
## game has posed the rider (so the mod's seat, hands and feet win).

const GRIP_OFFSET := Vector3(0.0, 0.045, -0.035)   ## palm on top of and behind the grip, as the game does
const CRANK_R := 0.17                               ## the game's crank length
const STANCE := 0.16                                ## pedal distance from the middle

var loader: Node
var rider: Node3D
var bike: Dictionary
var model: Node3D
var _ride: Node                  ## the game's RideScene, for the ride speed
var _body: Node                  ## the game's RiderBody (rigged character), or null
var _wheels: Array[Node3D] = []
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _bone := -1
var _kmh := 0.0
var _last_pos := Vector3.INF
var _phase := 0.0                ## gait phase for "bounce" when there is no follow bone


func _init() -> void:
	process_priority = 1000      # after the ride scene has moved and posed the rider this frame


func setup(p_loader: Node, p_rider: Node3D, p_bike: Dictionary, p_model: Node3D) -> bool:
	loader = p_loader
	rider = p_rider
	bike = p_bike
	model = p_model
	var r: Dictionary = bike.rider
	_body = rider.get("_mixamo")
	_ride = _find_ride(rider)
	# Hide the game's bike; keep the rider, its bar light and (if asked) its cranks.
	var keep := [self, rider.get("_body"), rider.get("_headlight")]
	if r.pedalling and r.game_cranks:
		keep.append_array([rider.get("_crank_l"), rider.get("_crank_r"), rider.get("_pedal_l"), rider.get("_pedal_r")])
	for ch in rider.get_children():
		if ch is Node3D and ch not in keep:
			ch.visible = false
	if not r.visible or _body == null:
		var body_node: Node3D = rider.get("_body")
		if body_node and not r.visible:
			body_node.visible = false
	# The model, turned and scaled into rider space.
	model.scale = bike.scale
	model.rotation_degrees = bike.rotation
	model.position = bike.offset
	add_child(model)
	if bike.cel_shade and rider.has_method("_city_material"):
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i)
				mi.set_surface_override_material(i, rider.call("_city_material", src))
	for n in bike.wheels:
		var w := model.find_child(n, true, false) as Node3D
		if w:
			_wheels.append(w)
		else:
			loader.log_line("  %s: wheel node \"%s\" not found in the model." % [bike.name, n])
	if r.pedalling:
		rider.set("_bb", r.crank_center)
	rider.set("_bar_at", (r.hand_left + r.hand_right) * 0.5)
	if bike.light != null and rider.get("_headlight"):
		(rider.get("_headlight") as Node3D).position = bike.light
	# Animations: loop them and start still.
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_player = players[0]
		for a in bike.animations:
			var real := _anim_name(a.name)
			if real == "":
				loader.log_line("  %s: animation \"%s\" not in the model (it has %s)." % [bike.name, a.name, ", ".join(_player.get_animation_list())])
				continue
			a.name = real
			_player.get_animation(real).loop_mode = Animation.LOOP_LINEAR if a.loop else Animation.LOOP_NONE
		if bike.idle_animation != "":
			bike.idle_animation = _anim_name(bike.idle_animation)
			if bike.idle_animation != "":
				_player.get_animation(bike.idle_animation).loop_mode = Animation.LOOP_LINEAR
		if not bike.animations.is_empty() and _player.has_animation(bike.animations[0].name):
			_player.play(bike.animations[0].name)
			_player.speed_scale = 0.0
	elif not bike.animations.is_empty():
		loader.log_line("  %s: the model has no animations." % bike.name)
	# A bone the rider moves with (the saddle rides up and down on the back).
	if r.follow_bone != "":
		var skels := model.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			_skeleton = skels[0]
			_bone = _skeleton.find_bone(r.follow_bone)
			if _bone < 0:   # Godot renames "a:b" bones from Blender to "a_b"
				_bone = _skeleton.find_bone(r.follow_bone.replace(":", "_"))
		if _bone < 0:
			loader.log_line("  %s: follow_bone \"%s\" not found." % [bike.name, r.follow_bone])
	return true


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var speed := _speed(delta)
	_kmh = lerpf(_kmh, speed * 3.6, clampf(delta * 6.0, 0.0, 1.0))
	var turn: float = speed / bike.wheel_radius * delta
	for w in _wheels:
		w.rotate_object_local(Vector3.RIGHT, -turn)   # forward roll, as the game turns its wheels
	_animate(delta)
	_pose()


## Ride speed in m/s: the game's own when riding, else how far the rider moved.
func _speed(delta: float) -> float:
	if _ride and _ride.get("physics") != null:
		return float(_ride.physics.speed) if bool(_ride.get("riding")) else 0.0
	var p := rider.global_position
	var v := 0.0 if _last_pos == Vector3.INF else p.distance_to(_last_pos) / delta
	_last_pos = p
	return minf(v, 40.0)


func _animate(delta: float) -> void:
	if _player == null or bike.animations.is_empty():
		_phase += _kmh / 3.6 * delta * 2.0
		return
	if _kmh < bike.stop_below_kmh:
		if bike.idle_animation != "":
			_switch(bike.idle_animation, 1.0)
		else:
			_player.speed_scale = move_toward(_player.speed_scale, 0.0, delta * 3.0)   # finish the step, then stand
		return
	var pick: Dictionary = bike.animations[0]
	for a in bike.animations:
		if _kmh >= a.from_kmh:
			pick = a
	_switch(pick.name, clampf(_kmh / pick.normal_kmh, 0.2, 8.0))   # feet keep pace with the ground
	var len := _player.current_animation_length
	_phase = TAU * _player.current_animation_position / len if len > 0.0 else 0.0


func _switch(anim: String, rate: float) -> void:
	if not _player.has_animation(anim):
		return
	if _player.current_animation != anim:
		_player.play(anim, 0.35)
	_player.speed_scale = rate


## Sit the character on the bike: the mod's seat, lean, hands and feet.
func _pose() -> void:
	if _body == null or not _body.call("is_ready"):
		return
	var r: Dictionary = bike.rider
	var lift := Vector3.ZERO
	if _bone >= 0:
		var to_rider: Transform3D = rider.global_transform.affine_inverse() * _skeleton.global_transform
		lift = to_rider * _skeleton.get_bone_global_pose(_bone).origin - to_rider * _skeleton.get_bone_global_rest(_bone).origin
	elif r.bounce > 0.0:
		lift = Vector3(0.0, r.bounce * absf(sin(_phase)), 0.0)
	var hand_l: Vector3 = r.hand_left + GRIP_OFFSET + lift
	var hand_r: Vector3 = r.hand_right + GRIP_OFFSET + lift
	var foot_l: Vector3
	var foot_r: Vector3
	if r.pedalling:
		var bb: Vector3 = r.crank_center
		var a := float(rider.get("crank_angle"))
		foot_l = bb + _pedal(a + PI, STANCE)
		foot_r = bb + _pedal(a, -STANCE)
		var stopped := float(rider.get("_stopped"))
		if stopped > 0.0:   # one foot down on the ground when standing still, like the game's rider
			foot_l = foot_l.lerp(Vector3(0.36, 0.0, bb.z - 0.02), smoothstep(0.0, 1.0, stopped))
	else:
		_body.set("sway_amount", 0.0)   # no pedalling rock on a walking mount
		foot_l = r.foot_left + lift
		foot_r = r.foot_right + lift
	_body.call("pose", r.seat + lift, r.lean, foot_l, foot_r, hand_l, hand_r)
	if not r.pedalling:
		for k in ["_crank_l", "_crank_r", "_pedal_l", "_pedal_r"]:
			var n: Node3D = rider.get(k)
			if n:
				n.visible = false


static func _pedal(a: float, side_x: float) -> Vector3:
	return Vector3(side_x, cos(a) * CRANK_R, sin(a) * CRANK_R)


func _anim_name(want: String) -> String:
	if _player.has_animation(want):
		return want
	for n in _player.get_animation_list():
		if String(n).to_lower() == want.to_lower() or String(n).get_file().to_lower() == want.to_lower():
			return n
	return ""


static func _find_ride(n: Node) -> Node:
	while n:
		var s := n.get_script() as Script
		if s and s.get_global_name() == "RideScene":
			return n
		n = n.get_parent()
	return null
