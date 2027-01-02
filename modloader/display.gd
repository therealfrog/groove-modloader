extends Node
## Shows the ride on another kind of device: a mod's "display" part brings a
## script of the mod's own, and while that mod is picked and its device is
## plugged in, the script is called each frame to move the camera. That is how a
## head tracker, or anything else that says where the player is looking, is made
## to work. Unlike every other part of a mod, this is code, and it is the mod
## maker's: it runs only once the player has picked it in the Mods panel, and a
## script that has changed since then has to be picked again.
##
## The script (docs/MAKING_MODS.md):
##   func plugged_in(view) -> bool    is the device there? (or "device" in settings.json: part of its name)
##   func start(view)                 a ride begins with the device plugged in, or it is plugged in during one
##   func frame(view, delta)          every frame, after the game has put the camera in its place
##   func stop(view)                  the ride ends, or the device is pulled out
## "view" is display_view.gd.

var loader: Node
var picked := ""                 ## "" (the screen only) or "mod_id/display"
var allowed := ""                ## the picked script's sum when the player picked it
var screen: Node                 ## the ride screen, during a ride
var state := "off"               ## off, waiting (for the device), on, broken
var message := ""                ## what is wrong, when broken

var _View: GDScript
var _driver: Object              ## the mod's script, made
var _view: RefCounted
var _plugged := false
var _look := 0.0                 ## seconds until the device is looked for again
var _running := false
var _cam: Camera3D               ## the camera being moved
var _base := Transform3D()       ## where the game had it
var _ours := Transform3D()       ## and where the script left it
var _base_fov := 0.0
var _our_fov := 0.0


func _ready() -> void:
	process_priority = 1100          # after the game has placed the camera, and after the controls have moved it
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	Input.joy_connection_changed.connect(func(_id: int, _on: bool) -> void: _look = 0.0)


## The picked mod's display: {key, name, about, script, device, sum, folder}, or {}.
func current() -> Dictionary:
	for d: Dictionary in loader.mod_displays:
		if d.key == picked:
			return d
	return {}


## The player picks one ("" for none). Picking is saying yes to its code as it is now.
func pick(key: String) -> void:
	picked = key
	allowed = str(current().get("sum", ""))
	if current().is_empty():
		picked = ""
	refresh()


## After the mods were read (again): is the picked one still there, and still the script that was picked?
func refresh() -> void:
	_unload()
	var d := current()
	if picked != "" and d.is_empty():
		loader.log_line("The chosen display %s is gone; showing on the screen only." % picked)
		picked = ""
	elif picked != "" and d.sum != allowed:
		loader.log_line("%s's display script has changed since it was picked. Pick it again in the Mods panel to let it run." % d.name)
		picked = ""
	if picked == "":
		state = "off"
		return
	var script = ResourceLoader.load(d.script, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (script is GDScript) or not script.can_instantiate():
		_broken("its script has a mistake in it. The game's own log says on which line.", d)
		return
	var made = script.new()
	if not (made is Object) or not made.has_method("frame"):
		if made is Object and not made is RefCounted:
			made.free()
		_broken("its script could not be started, or has no frame(view, delta).", d)
		return
	_driver = made
	if _driver is Node:
		add_child(_driver)
	if _View == null:
		_View = load(loader.here.path_join("display_view.gd"))
	_view = _View.new()
	_view.loader = loader
	_view.folder = d.folder
	_view.device = d.device
	_view.mod_name = d.name
	state = "waiting"
	message = ""
	_look = 0.0
	loader.log_line("%s's display script is ready; it starts on a ride, when its device is plugged in." % d.name)


## Does the picked display need Godot's VR part (OpenXR) started with the game?
func wants_openxr() -> bool:
	return current().get("openxr", false) == true


## A line for the Mods panel about the picked display.
func status() -> String:
	if state != "off" and state != "broken" and wants_openxr() and not ProjectSettings.get_setting("xr/openxr/enabled", false):
		return "Close Groove and start it again to switch VR on"
	match state:
		"on": return "Showing the ride now"
		"waiting": return "Device plugged in; starts on the next ride" if _plugged else "Waiting for its device to be plugged in"
		"broken": return "Not working: " + message
	return ""


func _broken(why: String, d: Dictionary) -> void:
	state = "broken"
	message = why
	loader.log_line("  ERROR in %s's display: %s" % [d.name, why])


func _unload() -> void:
	_stop()
	if is_instance_valid(_driver) and not _driver is RefCounted:
		if _driver is Node:
			_driver.queue_free()
		else:
			_driver.free()
	_driver = null
	_view = null
	_plugged = false


func _on_node_added(node: Node) -> void:
	var s := node.get_script() as Script
	if s != null and s.resource_path.get_file().get_basename() == "ride_screen":
		node.ready.connect(func() -> void: screen = node, CONNECT_ONE_SHOT)


## The camera of the ride going on, or null.
func _camera() -> Camera3D:
	if not is_instance_valid(screen) or not screen.is_inside_tree():
		return null
	var scene = screen.get("_scene")
	if not (scene is Node) or not is_instance_valid(scene):
		return null
	var cam = scene.get("camera")
	return cam as Camera3D if cam is Camera3D and is_instance_valid(cam) and cam.is_inside_tree() else null


func _process(delta: float) -> void:
	if _driver == null or not is_instance_valid(_driver):
		return
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		var was := _plugged
		_plugged = bool(_driver.call("plugged_in", _view)) if _driver.has_method("plugged_in") else _view.find_device() >= 0
		if was != _plugged:
			loader.log_line("%s: its device %s." % [_view.mod_name, "is plugged in" if _plugged else "was pulled out"])
			loader.selection_changed.emit()
	var cam := _camera()
	if _running and (cam == null or cam != _cam or not _plugged):
		_stop()
	if not _running and _plugged and cam != null:
		_start(cam)
	if not _running:
		return
	# The game places the camera anew each frame; when it has not (paused, say), start from where it had it.
	if cam.global_transform.is_equal_approx(_ours):
		cam.global_transform = _base
	else:
		_base = cam.global_transform
	if is_equal_approx(cam.fov, _our_fov):
		cam.fov = _base_fov
	else:
		_base_fov = cam.fov
	_driver.call("frame", _view, delta)
	if not is_instance_valid(cam):       # (the script may do anything)
		_running = false
		return
	_ours = cam.global_transform
	_our_fov = cam.fov


func _start(cam: Camera3D) -> void:
	_cam = cam
	_base = cam.global_transform
	_ours = _base
	_base_fov = cam.fov
	_our_fov = _base_fov
	_view.camera = cam
	_view.scene = screen.get("_scene")
	_view.rider = _view.scene.get("rider") as Node3D
	_view.viewport = cam.get_viewport()
	_running = true
	state = "on"
	loader.log_line("%s is showing the ride." % _view.mod_name)
	if _driver.has_method("start"):
		_driver.call("start", _view)


func _stop() -> void:
	if not _running:
		return
	_running = false
	state = "waiting"
	if is_instance_valid(_driver) and _driver.has_method("stop"):
		_driver.call("stop", _view)
	if is_instance_valid(_cam) and _cam.is_inside_tree():
		if _cam.global_transform.is_equal_approx(_ours):
			_cam.global_transform = _base
		if is_equal_approx(_cam.fov, _our_fov):
			_cam.fov = _base_fov
	_cam = null
	if _view != null:
		_view.camera = null
		_view.scene = null
		_view.rider = null
		_view.viewport = null
