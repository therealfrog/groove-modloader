extends RefCounted
## What a mod's display script is handed as "view": the camera the game has just
## put in its place for this frame, ways to turn and move it, and ways to read the
## device. Everything done here lasts one frame: the game places the camera anew
## each frame, so the script says each frame where the player is looking.
## docs/MAKING_MODS.md has the whole list with examples.

var camera: Camera3D             ## the ride's camera; change it any way you like
var scene: Node                  ## the ride's 3D world (the game's ride_scene.gd)
var rider: Node3D                ## the rider and bike
var viewport: Viewport           ## what the camera draws into
var folder := ""                 ## the mod's own folder, to load its other files from
var device := ""                 ## "device" from the mod's settings.json
var loader: Node                 ## the mod loader
var mod_name := ""


## Turn the view away from where the game points it: degrees to the right, up,
## and tilted (right ear down). look(0, 0) is straight ahead.
func look(right: float, up: float, tilt := 0.0) -> void:
	if not is_instance_valid(camera):
		return
	camera.global_rotate(Vector3.UP, -deg_to_rad(right))
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(up))
	camera.rotate_object_local(Vector3.FORWARD, deg_to_rad(tilt))


## Move the eye from where the game has it: metres to the right, up and back, as the camera sees them.
func move(right: float, up: float, back := 0.0) -> void:
	if is_instance_valid(camera):
		camera.translate_object_local(Vector3(right, up, back))


## How wide the view is, in degrees top to bottom (the game's own is about 60 to 75).
func zoom(degrees: float) -> void:
	if is_instance_valid(camera):
		camera.fov = clampf(degrees, 1.0, 179.0)


## True in first person (eyes of the rider), false when the camera looks at the rider.
func first_person() -> bool:
	return is_instance_valid(scene) and scene.get("fpv") == true


## How fast the bike goes, in metres a second.
func speed() -> float:
	if not is_instance_valid(scene) or scene.get("physics") == null:
		return 0.0
	return float(scene.physics.speed)


## The name of everything plugged in that Godot sees as a game controller.
## (Head trackers and the like often show up as one; opentrack can pretend to be one.)
func devices() -> PackedStringArray:
	var out := PackedStringArray()
	for id in Input.get_connected_joypads():
		out.append(Input.get_joy_name(id))
	return out


## The number Godot gave the plugged-in device whose name has this text in it
## (capitals do not matter), or -1 when it is not plugged in. Without a text: "device" from settings.json.
func find_device(part := "") -> int:
	var want := (part if part != "" else device).to_lower()
	for id in Input.get_connected_joypads():
		if want == "" or Input.get_joy_name(id).to_lower().contains(want):
			return id
	return -1


## One of the device's axes, -1 to 1 (0 when it is not plugged in).
func axis(number: int, part := "") -> float:
	var id := find_device(part)
	return Input.get_joy_axis(id, number as JoyAxis) if id >= 0 and number >= 0 and number < JOY_AXIS_MAX else 0.0


## Is one of the device's buttons held down?
func button(number: int, part := "") -> bool:
	var id := find_device(part)
	return id >= 0 and number >= 0 and number < JOY_BUTTON_MAX and Input.is_joy_button_pressed(id, number as JoyButton)


## Write a line in the mod loader's log (the Mods panel has a button that opens it).
func say(text: String) -> void:
	if is_instance_valid(loader):
		loader.log_line("%s: %s" % [mod_name, text])
