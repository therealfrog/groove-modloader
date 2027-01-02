extends Node
## Rides the bike with something else than a trainer: whatever a mod's "controls"
## part describes, like the Steering Wheel mod that comes with the loader. Without
## such a mod there is nothing to pick, and this does nothing.
##
## Seven things can be done: steer_left, steer_right, gas and brake (0 to 1 each),
## pause and skip (pressed), and talk (held: push to talk, in a Groove with voice chat). Each has a list of inputs, and an input is a
## Dictionary: {"key": keycode}, {"button": n} or {"axis": n, "from": released,
## "to": pressed}, the last two with "device" (part of the device's name; "" for any).
##
## With no smart trainer connected the gas makes watts (control_trainer.gd). With
## one, the legs do that and the controller steers and brakes. Steering moves the
## rider across the trail; the trail itself is followed as always.

signal setup_changed             ## the setup moved on a step, or ended

const ANALOG := ["steer_left", "steer_right", "gas", "brake"]
const PRESSED := ["pause", "skip"]
const HELD := "talk"             ## held down to talk to the group (Groove's voice chat, set to Push to talk)
const REACH := 1.2               ## metres either side of the trail's middle that can be ridden
const REACH_NARROW := 0.45       ## on a real mountain path
const GLIDE := 1.4               ## m/s across the trail, at most
const SETTLE := 1.6              ## how eagerly the bike makes for where the wheel points, per second
const BRAKING := 6.0             ## m/s² with the brake all the way in
const COASTING := 1.2            ## and with the gas let go, on top of the game's own slowing: it rolls on, not for ages
const STOPPING := 2.0            ## and paused, on a Groove that would ride on
const KEY_RISE := 1.2            ## how fast a key works its way in, per second (a pedal is as fast as the foot)
const KEY_STEER_RISE := 4.0
const FALL := 4.0

var loader: Node
var picked := ""                 ## "" (off) or "mod_id/controls"
var wheel := {}                  ## what the setup found, for mods with "setup": action -> [input]
var steer := 0.0                 ## -1 left .. 1 right
var gas := 0.0
var brake := 0.0
var aside := 0.0                 ## metres right of where the game puts the rider
var screen: Node                 ## the ride screen, during a ride with controls
var any_ride: Node               ## and during any ride: others in the group may be steering

var _Trainer: GDScript
var _Lane: GDScript
var _Share: GDScript
var _theirs := {}                ## rider id -> metres right they are drawn, eased
var _Bars: GDScript
var _bars := {}                  ## rider node -> its handlebars.gd, or null for a bike whose bars stay put
var _their_steer := {}           ## rider id -> -1 left .. 1 right, from how they move across the trail
const BARS_SEEN := 45.0          ## metres within which the others' bars turn
var _look := 0.0                 ## seconds until the home screen is looked at again
var _trainer: Node               ## ours, while it is the game's trainer
var _keys := {}                  ## keycode -> true while held
var _axes := {}                  ## "device name|axis" -> value, once it has moved
var _buttons := {}               ## "device name|button" -> true while held
var _talking := false            ## the talk button is down, as the game was last told
var _value := {}                 ## action -> 0..1, eased
var _drift := 0.0                ## metres a second to the right


func _ready() -> void:
	process_priority = 1000          # after the ride scene has put the rider and the camera in their places
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://devices/sim/simulated_trainer.gd"):
		_Trainer = load(loader.here.path_join("control_trainer.gd"))
	_Share = load(loader.here.path_join("control_share.gd"))
	_Bars = load(loader.here.path_join("handlebars.gd"))
	if ResourceLoader.exists("res://scene/rider/other_riders.gd"):
		_Lane = load(loader.here.path_join("control_lane.gd"))
	Input.joy_connection_changed.connect(_on_joy)
	get_tree().node_added.connect(_on_node_added)


## Everything there is to pick: {key, name, about}.
func choices() -> Array:
	if loader.mod_controls.is_empty():
		return []
	var out := [{"key": "", "name": "Your trainer", "about": "Pedal, as always", "setup": false}]
	for c: Dictionary in loader.mod_controls:
		out.append({"key": c.key, "name": c.name, "about": wheel_text() if c.setup else c.about, "setup": c.setup})
	return out


func wheel_text() -> String:
	if wheel.is_empty():
		return "Not set up yet. Plug it in and press Set up wheel."
	var parts := PackedStringArray()
	for a: String in ANALOG + PRESSED:
		if a != "steer_right" and wheel.has(a):
			parts.append("%s: %s" % [{"steer_left": "steering"}.get(a, a), describe(wheel[a][0])])
	return "Set up. " + ", ".join(parts)


## An input in words, with the numbers someone making a mod would write.
static func describe(input: Dictionary) -> String:
	if input.has("key"):
		return "key " + OS.get_keycode_string(input.key)
	if input.has("button"):
		return "button %d" % input.button
	return "axis %d (%.2f to %.2f)" % [input.axis, input.from, input.to]


## The inputs in use, action -> [input]; {} when controls are off.
func inputs() -> Dictionary:
	for c: Dictionary in loader.mod_controls:
		if c.key == picked:
			return wheel if c.setup else c.inputs
	return {}


func _picked_name() -> String:
	for c: Dictionary in choices():
		if c.key == picked:
			return c.name
	return "Controller"


func _full_watts() -> int:
	for c: Dictionary in loader.mod_controls:
		if c.key == picked:
			return mini(c.max_watts, loader._Manifest.MAX_WATTS)
	return 0


func pick(key: String) -> void:
	picked = key
	_let_go()
	loader.log_line("Controls: %s" % (key if key != "" else "the trainer"))


# --- the ride --------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	var s := node.get_script() as Script
	if s != null and s.resource_path.get_file().get_basename() == "ride_screen":
		node.ready.connect(_ride_began.bind(node), CONNECT_ONE_SHOT)


func _ride_began(ride: Node) -> void:
	_let_go()
	aside = 0.0
	_drift = 0.0
	any_ride = ride
	_theirs.clear()
	_their_steer.clear()
	_bars.clear()
	if inputs().is_empty():
		return
	if not (ride.get("_scene") is Node3D or ride.get("_scene") is Control) or ride.get("_runner") == null:
		loader.log_line("Controls do not know this Groove's ride screen; riding without them.")
		return
	screen = ride
	# A Groove with group rides can move the rider aside itself. (On a group's member's own route, the
	# others must not hear of us: the plain way in _move then.)
	var group := get_node_or_null("/root/Group")
	if _Lane != null and "others" in ride._scene and ride._scene.others == null and group != null and not group.joined():
		ride._scene.others = _Lane.new(ride._scene, group)
	ride.tree_exited.connect(_ride_ended.bind(ride), CONNECT_ONE_SHOT)
	var devices := get_node_or_null("/root/Devices")
	if devices == null or _Trainer == null:
		return
	if devices.has_real_trainer() and devices.has_trainer():
		loader.log_line("%s steers and brakes; the trainer has the pedals." % _picked_name())
		return
	devices._drop_trainer()
	_trainer = _Trainer.new()
	_trainer.name = "ControlTrainer"
	_trainer.label = _picked_name()
	devices.add_child(_trainer)
	devices.trainer = _trainer
	_trainer.connect_device()
	devices.trainer_changed.emit(_trainer)
	loader.log_line("Riding with %s." % _picked_name())


func _ride_ended(ride: Node) -> void:
	if screen != ride or not is_inside_tree():      # (or the whole game is closing)
		return
	screen = null
	_let_go()
	var devices := get_node_or_null("/root/Devices")
	# Ours only while riding: in the menus the game looks for the real trainer again.
	if devices != null and is_instance_valid(_trainer) and devices.trainer == _trainer:
		devices._drop_trainer()
	_trainer = null


func _process(delta: float) -> void:
	if _setup_step >= 0:
		_setup_wait(delta)
	_look -= delta
	if screen == null and _look <= 0.0:
		_look = 0.25
		_home_button()
	if is_instance_valid(any_ride) and any_ride.is_inside_tree():
		_show_others(any_ride._scene if "_scene" in any_ride else null, delta)
	_talk()
	if screen == null or not is_instance_valid(screen):
		return
	var map := inputs()
	for a: String in ANALOG:
		var want := 0.0
		var eased := true
		for i: Dictionary in map.get(a, []):
			var v := _read(i)
			if v > want:
				want = v
				eased = i.has("key") or i.has("button")
		var now: float = _value.get(a, 0.0)
		var rate := 1000.0
		if want < now:
			rate = FALL
		elif eased:
			rate = KEY_STEER_RISE if a.begins_with("steer") else KEY_RISE
		_value[a] = move_toward(now, want, rate * delta)
	steer = _value.steer_right - _value.steer_left
	gas = _value.gas
	brake = _value.brake
	if is_instance_valid(_trainer):
		var push := gas if brake < 0.05 else 0.0
		_trainer.watts = roundi(push * _full_watts())
		_trainer.rpm = roundi(60.0 + 35.0 * push) if push > 0.02 else 0
		if push > 0.1:
			screen._runner.start()      # only when it is waiting to begin
	_move(delta)
	_tell_others()


## In a group ride, our place across the trail goes along with our distance.
func _tell_others() -> void:
	var others: Object = screen._scene.get("others")
	var group := get_node_or_null("/root/Group")
	if others == null or others.get_script() == _Lane or group == null or not group.get("_me") is PackedByteArray:
		return
	var me: PackedByteArray = group._me
	if me.size() == 16:                  # (GroupProtocol.state: the distance is at 4)
		me.encode_double(4, _Share.hide(me.decode_double(4), aside))
		group._me = me


## The others who steer, moved to where they ride. The game has just put them in their lanes.
func _show_others(scene: Node, delta: float) -> void:
	var others: Object = scene.get("others") if scene != null else null
	var group := get_node_or_null("/root/Group")
	if others == null or others.get_script() == _Lane or group == null or not others.get("_shown") is Dictionary:
		return
	for id in others._shown:
		if not group.riders.has(id):
			continue
		var track: Object = group.riders[id].track
		var last = track.get("_last")
		var to: float = _Share.find(last.distance) if last is Dictionary and last.has("distance") else NAN
		var at: float = lerpf(_theirs.get(id, 0.0), 0.0 if is_nan(to) else to, 1.0 - exp(-6.0 * delta))
		var shown: bool = "aside" in track      # a Groove that moves those who steer itself: only the bars are left to do
		if shown:
			at = track.aside
		var r: Node3D = others._shown[id].rider
		# Which way their bars point is not sent, but a rider moves across the trail as they steer.
		var across: float = (at - _theirs.get(id, at)) / maxf(delta, 0.001)
		_theirs[id] = at
		var turned: float = clampf(across / clampf(track.speed * 0.45, 0.4, 2.4), -1.0, 1.0) if track.speed > 0.3 else 0.0
		_their_steer[id] = lerpf(_their_steer.get(id, 0.0), turned, 1.0 - exp(-4.0 * delta))
		if not r.visible:
			continue
		if r.global_position.distance_to(scene.rider.global_position) < BARS_SEEN and (absf(_their_steer[id]) > 0.02 or _bars.has(r)):
			_turn_bars(r, _their_steer[id], track.speed, delta)
		if shown or absf(at) < 0.01:
			continue
		var was := r.global_position
		var pos := was + (r.global_basis.z * Vector3(1.0, 0.0, 1.0)).normalized().cross(Vector3.UP) * at
		pos.y = scene.terrain.surface(pos.x, pos.z)
		r.global_position = pos
		var tag: Control = others._shown[id].tag
		if tag.visible and not scene.camera.is_position_behind(pos):
			var up := Vector3.UP * 1.95
			tag.position += (scene.camera.unproject_position(pos + up) - scene.camera.unproject_position(was + up)) / Vector2(scene.view_size()) * others._tags.size


## Home's big button asks for a trainer: with controls picked it starts the ride instead.
func _home_button() -> void:
	var home := get_tree().current_scene
	var page = home.get("_content") if home != null else null
	var devices := get_node_or_null("/root/Devices")
	if not page is Node or devices == null or not page.get("_ride") is Button or not page.has_method("start") or not page.has_method("_on_ride"):
		return
	var b: Button = page._ride
	if inputs().is_empty() or devices.real_trainer_ready():
		if b.has_meta("controls"):
			b.remove_meta("controls")
			page.refresh_ride()
		return
	b.text = "Ride with " + _picked_name()
	b.set_meta("controls", true)
	if b.pressed.is_connected(page._on_ride):
		b.pressed.disconnect(page._on_ride)
		b.pressed.connect(func() -> void:
			if b.has_meta("controls"):
				page.start()
			else:
				page._on_ride())


func _turn_bars(r: Node3D, to: float, speed: float, delta: float) -> void:
	if not _bars.has(r):
		_bars[r] = _Bars.new(r) if _Bars.fits(r) else null
	if _bars[r] != null:
		_bars[r].turn(to, speed, delta)


func _move(delta: float) -> void:
	var scene: Node = screen._scene
	var rider: Node3D = scene.rider
	var trail: Object = scene.trail
	if rider == null or trail == null:
		return
	var speed: float = scene.physics.speed if scene.riding else 0.0
	if brake > 0.0 and scene.riding:
		speed = maxf(speed - BRAKING * brake * delta, 0.0)
		scene.physics.speed = speed
	elif is_instance_valid(_trainer) and scene.riding:
		if screen._runner.state == screen._runner.State.PAUSED:
			if not "paused" in scene:        # Groove up to 0.0.20 keeps the last watts while paused, and rides on
				scene.power = 0.0            # (its next tick, on resuming, sets them again)
				scene.cadence = 0.0
				speed = maxf(speed - STOPPING * delta, 0.0)
		elif gas < 0.02 and (scene.physics.grade_effect == 0.0 or scene.current_grade() > -1.0):
			speed = maxf(speed - COASTING * delta, 0.0)      # (a real hill still rolls you down)
		scene.physics.speed = speed
	var others: Object = scene.get("others")
	var group_ride: bool = others != null and others.get_script() != _Lane
	# (The game's "aside" counts to the left, and in a group ride it works it out anew each frame.)
	var lane: float = -others.aside if group_ride else 0.0
	var reach := REACH_NARROW if trail.get("fine") == true else REACH
	# How far the wheel is turned is how far over to ride: held still it stays there, straight is back
	# in the lane. The bike glides over, no faster than its speed allows, and settles without swinging past.
	var goal := steer * (reach - lane if steer > 0.0 else reach + lane)
	var fastest := minf(speed * 0.35, GLIDE)
	_drift = lerpf(_drift, clampf((goal - aside) * SETTLE, -fastest, fastest), 1.0 - exp(-6.0 * delta))
	aside = clampf(aside + _drift * delta, -reach - lane, reach - lane)
	var ahead: Vector3 = trail.heading_at(scene.distance)
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	if others != null:
		others.aside = -(lane + aside)     # the game puts the rider, the camera and the tyre tracks there next frame
	else:
		var was := rider.global_position
		var pos := was + ahead.cross(Vector3.UP) * aside
		pos.y = scene.terrain.surface(pos.x, pos.z)
		rider.global_position = pos
		if scene.get("fpv") == true:
			scene.camera.global_position += pos - was
	var turn := clampf(atan2(_drift, maxf(speed, 2.0)), -0.35, 0.35)
	rider.rotation.y -= turn
	rider.lean += turn * 0.6
	if rider.visible:                    # (in first person nobody sees them)
		# Rolling, the bars turn as the bike moves over, and are straight again once it is there.
		_turn_bars(rider, lerpf(steer, clampf(_drift / GLIDE, -1.0, 1.0), smoothstep(0.3, 1.5, speed)), speed, delta)
	if scene.get("fpv") == true:
		scene.camera.global_rotate(Vector3.UP, -turn * 0.5)


# --- reading the devices -----------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_on_key(event)
	elif event is InputEventJoypadMotion:
		_axes["%s|%d" % [_device(event.device), event.axis]] = event.axis_value
		_setup_axis(_device(event.device), event.axis, event.axis_value)
	elif event is InputEventJoypadButton:
		var id := "%s|%d" % [_device(event.device), event.button_index]
		if event.pressed:
			_buttons[id] = true
			_setup_button(_device(event.device), event.button_index)
			_press({"button": event.button_index, "device": _device(event.device)})
		else:
			_buttons.erase(id)


## Keys the controls use are kept from the game during a ride: S and D are Skip and Devices there.
func _on_key(event: InputEventKey) -> void:
	var code := event.keycode
	if not event.pressed:
		_keys.erase(code)
	if screen == null or not is_instance_valid(screen) or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if screen._side.is_open() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var ours := false
	for list: Array in inputs().values():
		for i: Dictionary in list:
			ours = ours or i.get("key", KEY_NONE) == code
	if not ours:
		return
	if event.pressed and not event.echo:
		_keys[code] = true
		_press({"key": code})
	get_viewport().set_input_as_handled()


## Push to talk from the controller: tell the game's voice chat while the button is down.
## A Groove without voice chat has no "Talk", and nothing happens.
func _talk() -> void:
	var talk := get_node_or_null("/root/Talk")
	if talk == null or not talk.has_method("hold"):
		return
	var down := false
	if picked != "" and _setup_step < 0:
		for i: Dictionary in inputs().get(HELD, []):
			if i.has("button"):
				for id: String in _buttons:
					down = down or (id.get_slice("|", 1) == str(i.button) and _matches(i.device, id.get_slice("|", 0)))
			elif i.has("key"):
				down = down or _keys.has(i.key)
	if down != _talking:
		_talking = down
		talk.hold("controls", down)


func _press(what: Dictionary) -> void:
	if screen == null or not is_instance_valid(screen) or screen._side.is_open():
		return
	var map := inputs()
	for a: String in PRESSED:
		for i: Dictionary in map.get(a, []):
			var same: bool = i.key == what.get("key") if i.has("key") else \
				i.has("button") and i.button == what.get("button") and _matches(i.device, what.device)
			if same:
				if a == "pause":
					screen._runner.toggle_pause()
				elif screen.has_method("_skip"):
					screen._skip()
				return


func _read(i: Dictionary) -> float:
	if i.has("key"):
		return 1.0 if _keys.has(i.key) else 0.0
	var best := 0.0
	var from: Dictionary = _buttons if i.has("button") else _axes
	var number: int = i.button if i.has("button") else i.axis
	for id: String in from:
		var cut := id.rfind("|")
		if int(id.substr(cut + 1)) != number or not _matches(i.device, id.substr(0, cut)):
			continue
		best = maxf(best, 1.0 if i.has("button") else clampf((from[id] - i.from) / (i.to - i.from), 0.0, 1.0))
	return best


static func _matches(want: String, device_name: String) -> bool:
	return want == "" or device_name.to_lower().contains(want.to_lower())


func _device(id: int) -> String:
	var n := Input.get_joy_name(id)
	return n if n != "" else "Device %d" % id


func _on_joy(_id: int, on: bool) -> void:
	if not on:
		# Unplugged: nothing stays pressed. What is still there speaks up as soon as it moves.
		_axes.clear()
		_buttons.clear()
	setup_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_keys.clear()                    # their release would go to another window


func _let_go() -> void:
	_keys.clear()
	_value = {"steer_left": 0.0, "steer_right": 0.0, "gas": 0.0, "brake": 0.0}
	steer = 0.0
	gas = 0.0
	brake = 0.0


# --- setting up a wheel ------------------------------------------------------------
# Every make numbers its axes differently, and pedals rest at either end or in the
# middle: rather than guess, watch which one moves while the rider is asked to use it.

const STEPS := ["steer", "gas", "brake", "pause", "talk"]
const ASK := {
	"steer": "Turn the wheel to the LEFT, as far as a hard turn should be, and hold it there.",
	"gas": "Let go of the wheel. Press the GAS pedal all the way down, then let it go.",
	"brake": "Press the BRAKE pedal all the way down, then let it go.",
	"pause": "Press the button on the wheel that should pause the ride.",
	"talk": "Press the button to HOLD while you talk to other riders (voice chat, push to talk). Not using voice chat? Skip this."}
const HOLD := 0.8                ## seconds it has to stay still

var _setup_step := -1
var _setup_for := ""             ## the controls to ride with once it is done
var _found := {}
var _seen := {}                  ## axis id -> {device, axis, first, low, high, now}
var _still := 0.0


func setting_up() -> bool:
	return _setup_step >= 0


func setup_text() -> String:
	return "%d of %d: %s" % [_setup_step + 1, STEPS.size(), ASK[STEPS[_setup_step]]]


## The gas can be left out (a wheel with no pedals, beside a trainer), and so can the rest but not the steering.
func setup_can_skip() -> bool:
	return _setup_step > 0


func start_setup(key: String) -> void:
	_setup_for = key
	_found = {}
	_next_step(0)


func cancel_setup() -> void:
	_setup_step = -1
	setup_changed.emit()


func skip_step() -> void:
	_next_step(_setup_step + 1)


func _next_step(n: int) -> void:
	_seen.clear()
	_still = 0.0
	_setup_step = n
	if n >= STEPS.size():
		_setup_step = -1
		wheel = _found
		loader.log_line("Steering wheel: " + wheel_text())
		loader.pick_controls(_setup_for)
	setup_changed.emit()


func _setup_axis(device: String, axis: int, v: float) -> void:
	if _setup_step < 0:
		return
	var id := "%s|%d" % [device, axis]
	if not _seen.has(id):
		_seen[id] = {"device": device, "axis": axis, "first": v, "low": v, "high": v, "now": v}
	var s: Dictionary = _seen[id]
	if absf(v - s.now) > 0.01:
		_still = 0.0
	s.now = v
	s.low = minf(s.low, v)
	s.high = maxf(s.high, v)


func _setup_button(device: String, button: int) -> void:
	if _setup_step < 0 or STEPS[_setup_step] == "steer":
		return
	_found[STEPS[_setup_step]] = [{"button": button, "device": device}]
	_next_step(_setup_step + 1)


func _setup_wait(delta: float) -> void:
	_still += delta
	var step: String = STEPS[_setup_step]
	if step == "pause" or step == HELD or _still < HOLD:
		return
	var best := {}
	for s: Dictionary in _seen.values():
		if step != "steer" and _found.has("steer_left") and s.axis == _found.steer_left[0].axis and s.device == _found.steer_left[0].device:
			continue                     # the wheel, swinging back
		if best.is_empty() or s.high - s.low > best.high - best.low:
			best = s
	if best.is_empty():
		return
	if step == "steer":
		if absf(best.now) < 0.08:
			return
		var full: float = best.now
		var dead := signf(full) * 0.01
		_found.steer_left = [{"axis": best.axis, "from": dead, "to": full, "device": best.device}]
		_found.steer_right = [{"axis": best.axis, "from": -dead, "to": -full, "device": best.device}]
	else:
		# (It began to move from where it rests: a pedal held down is not let go yet.)
		if best.high - best.low < 0.4 or absf(best.now - best.first) > 0.3 * (best.high - best.low):
			return
		# Let go again: where it is now is up, and the far end is all the way down.
		var up: float = best.now
		var down: float = best.low if up - best.low > best.high - up else best.high
		_found[step] = [{"axis": best.axis, "from": lerpf(up, down, 0.04), "to": lerpf(up, down, 0.97), "device": best.device}]
	_next_step(_setup_step + 1)
