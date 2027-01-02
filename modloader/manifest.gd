extends RefCounted
## Reads and checks a mod's settings.json (mod.json, its first name, still works). Every problem found is kept in "errors"
## (the mod is not loaded) or "warnings" (it loads, the Mods panel shows them),
## so a broken mod never crashes the game. Units: metres, degrees and km/h.
## Rider space: +Z is forward, +Y is up, +X is the rider's left.

const KINDS := ["bike", "car", "mount", "person"]
const SCENES := ["all", "not_snow", "snow"]
const FILES := ["settings.json", "mod.json"]
const PLACEMENTS := ["footfall", "distance"]
const DUSTS := ["feet", "game", "none"]
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_.-"
const LOAD_FILE := "load.txt"
const PICTURES := ["png", "jpg", "jpeg", "webp"]
## A mod's two splash pictures: "opening" while the game opens, "loading" while a level loads.
const SPLASHES := ["opening", "loading"]
const SPLASH_DIR := "splashscreens"
## The parts of a mod with a folder and a { ... } of their own in settings.json:
## bike (something to ride), car (something to drive) and person (someone to be).
## Any of them may be there; one with no model in its folder is simply not used.
const SECTIONS := ["bike", "car", "person"]
const MODELS := ["glb", "gltf"]
## Where a trail picture is looked for when settings.json names none (the last two are older layouts).
const TRAIL_DIRS := ["bike/trails", "car/trails", "characters/trails", "trails"]
const YES := ["yes", "true", "on", "1"]
const NO := ["no", "false", "off", "0"]


## A mod's own switch: load.txt beside settings.json with the line "load = yes"
## or "load = no" (lines starting with # are notes). Returns "yes", "no", or ""
## when there is no such file (the mod loads, as mods without one always did).
static func load_switch(dir: String, mod: Dictionary) -> String:
	var path := dir.path_join(LOAD_FILE)
	if not FileAccess.file_exists(path):
		return ""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		line = line.strip_edges()
		if line == "" or line.begins_with("#") or not line.to_lower().begins_with("load"):
			continue
		var value := line.substr(4).strip_edges().trim_prefix("=").trim_prefix(":").strip_edges().to_lower()
		if value in YES:
			return "yes"
		if value in NO:
			return "no"
		mod.warnings.append("load.txt says \"%s\"; it should say \"load = yes\" or \"load = no\". Loading the mod." % line)
		return "yes"
	mod.warnings.append("load.txt has no \"load = yes\" or \"load = no\" line. Loading the mod.")
	return "yes"


## The settings file in a mod's folder, or "".
static func settings_path(dir: String) -> String:
	for f in FILES:
		if FileAccess.file_exists(dir.path_join(f)):
			return dir.path_join(f)
	return ""


## Parse <dir>/settings.json. Returns a mod Dictionary; check its "errors".
static func read(dir: String, loader_version: String) -> Dictionary:
	var mod := {"dir": dir, "id": dir.get_file(), "name": dir.get_file(), "version": "?", "author": "?",
		"description": "", "bikes": [], "people": [], "controls": {}, "display": {}, "splash": {}, "errors": [], "warnings": [], "hold": false}
	mod.hold = load_switch(dir, mod) == "no"
	var path := settings_path(dir)
	if path == "":
		mod.errors.append("No settings.json in this zip.")
		return mod
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		mod.errors.append("%s line %d: %s" % [path.get_file(), json.get_error_line(), json.get_error_message()])
		return mod
	var d = json.data
	if typeof(d) != TYPE_DICTIONARY:
		mod.errors.append("%s must be one { ... } object." % path.get_file())
		return mod
	mod.id = _text(d, "id", "", mod)
	if mod.id == "":
		mod.errors.append("\"id\" is empty. Type a short name for your mod between its quotes, your name first, like \"yourname.horse\".")
		mod.id = dir.get_file()
	elif not _is_id(mod.id):
		mod.errors.append("\"id\" can only have lower-case letters, digits and . _ - (like \"yourname.horse\"), no spaces or capitals.")
	mod.name = _text(d, "name", mod.id, mod)
	if mod.name.strip_edges() == "":
		mod.errors.append("\"name\" is empty. Type the name people will see between its quotes.")
		mod.name = dir.get_file()
	mod.version = _text(d, "version", "1.0.0", mod)
	mod.author = _text(d, "author", "unknown", mod)
	if mod.author.strip_edges() == "":
		mod.errors.append("\"author\" is empty. Type your name between its quotes.")
	mod.description = _text(d, "description", "", mod)
	if d.has("description") and mod.description.strip_edges() == "":
		mod.warnings.append("\"description\" is empty. A sentence about the mod looks good in the Mods panel.")
	var needs := _text(d, "loader_version", ">=1.0.0", mod)
	if not version_ok(loader_version, needs):
		mod.errors.append("Needs mod loader %s; this is %s. Update the mod loader." % [needs, loader_version])
	# A mod can bring characters (things to ride), splash screens, or both.
	mod.splash = _splash(d.get("splashscreens", null), mod)
	mod.controls = _controls(d.get("controls", {}), mod)
	mod.display = _display(d.get("display", null), mod)
	var bikes = d.get("characters", d.get("bikes", []))
	if typeof(bikes) != TYPE_ARRAY:
		mod.errors.append("\"characters\" must be a [ ... ] list.")
		return mod
	bikes = bikes.duplicate()
	for part: String in SECTIONS:
		var one := _section(d.get(part, {}), part, mod)
		if not one.is_empty():
			bikes.append(one)
	if bikes.is_empty() and mod.splash.is_empty() and mod.controls.is_empty() and mod.display.is_empty() and mod.errors.is_empty():
		mod.errors.append("This mod has nothing in it yet. Put a .glb model in the bike, car or person folder, opening and loading pictures in the splashscreens folder, fill in \"controls\" in settings.json, or write the display folder's script and name its device.")
		return mod
	var seen := {}
	for i in bikes.size():
		var b := _bike(bikes[i], i, mod)
		if b.is_empty():
			continue
		if seen.has(b.id):
			mod.errors.append("Two characters share the id \"%s\"." % b.id)
			continue
		seen[b.id] = true
		b["key"] = "%s/%s" % [mod.id, b.id]
		b["mod_id"] = mod.id
		(mod.people if b.kind == "person" else mod.bikes).append(b)
	return mod


## A mod's "bike" or "person" part as one entry like those in "characters",
## or {} when the mod does not use it. The model is the first one in the
## part's folder, unless "model" names another; the name is the mod's own.
static func _section(src, part: String, mod: Dictionary) -> Dictionary:
	if typeof(src) != TYPE_DICTIONARY:
		mod.errors.append("\"%s\" must be a { ... } part." % part)
		return {}
	var out: Dictionary = src.duplicate()
	var model := str(out.get("model", ""))
	if model == "":
		var others := []
		for f in _files_in(mod.dir.path_join(part)):
			if f.get_extension().to_lower() in MODELS:
				model = part + "/" + f
				break
			if f.get_extension().to_lower() in ["fbx", "obj", "blend", "dae", "stl"]:
				others.append(f)
		if model == "":
			if not others.is_empty():
				mod.errors.append("%s/%s: the model must be a .glb or .gltf file (Blender can save one: File > Export > glTF)." % [part, others[0]])
			return {}
	elif not FileAccess.file_exists(mod.dir.path_join(model)) and FileAccess.file_exists(mod.dir.path_join(part).path_join(model)):
		model = part + "/" + model       # just the file's name
	out.model = model
	if str(out.get("id", "")) == "":
		out.id = part
	if str(out.get("name", "")).strip_edges() == "":
		out.name = mod.name
	if part == "person":
		out.kind = "person"
	elif part == "car":
		out.kind = "car"
	return out


static func _bike(src, i: int, mod: Dictionary) -> Dictionary:
	var where := "characters[%d]" % i
	if typeof(src) != TYPE_DICTIONARY:
		mod.errors.append("%s must be a { ... } object." % where)
		return {}
	var b := {}
	b.id = str(src.get("id", ""))
	if b.id == "":
		mod.errors.append("In \"characters\", the \"id\" is empty. Type a short name for the thing you ride, like \"horse\".")
		return {}
	if not _is_id(b.id):
		mod.errors.append("%s: its \"id\" can only have lower-case letters, digits and . _ - (no spaces or capitals)." % where)
		return {}
	where = "%s \"%s\"" % ["person" if str(src.get("kind", "")) == "person" else "bike", b.id]
	b.name = str(src.get("name", b.id))
	if b.name.strip_edges() == "":
		mod.errors.append("%s: \"name\" is empty. Type the name shown in the character picker." % where)
		b.name = b.id
	b.kind = str(src.get("kind", "bike"))
	if b.kind not in KINDS:
		mod.errors.append("%s: \"kind\" must be \"bike\" (wheels and pedals), \"car\" (wheels, no pedals, sit and steer), \"mount\" (an animal or anything that walks) or \"person\" (someone who rides)." % where)
		return {}
	b.model = str(src.get("model", ""))
	var model_path: String = mod.dir.path_join(b.model)
	if b.model == "":
		mod.errors.append("%s: \"model\" is empty. Write where your .glb file is, like \"bike/horse.glb\"." % where)
		return {}
	if not FileAccess.file_exists(model_path):
		mod.errors.append("%s: model file \"%s\" not found in the mod zip (paths start at settings.json, like \"bike/horse.glb\")." % [where, b.model])
		return {}
	if b.model.get_extension().to_lower() not in MODELS:
		mod.errors.append("%s: the model must be a .glb or .gltf file." % where)
		return {}
	b.model_path = model_path
	if b.kind == "person":
		# Someone to be, not something to ride: the game finds the bones and the size itself.
		b.size = float(src.get("size", 1.0))
		b.turn_degrees = float(src.get("turn_degrees", 0.0))
		b.bones = src.get("bones", {})
		if typeof(b.bones) != TYPE_DICTIONARY:
			mod.errors.append("%s: \"bones\" must be a { ... } list like { \"head\": \"MyHeadBone\" }." % where)
			return {}
		if b.size < 0.3 or b.size > 1.5:
			mod.warnings.append("%s: \"size\" works from 0.3 to 1.5 (1 fits the bikes)." % where)
		return b
	b.scenes = str(src.get("scenes", "all"))
	if b.scenes not in SCENES:
		mod.warnings.append("%s: \"scenes\" should be all, not_snow or snow; using all." % where)
		b.scenes = "all"
	b.cel_shade = bool(src.get("cel_shade", true))
	var t = src.get("transform", {})
	t = t if typeof(t) == TYPE_DICTIONARY else {}
	var s = t.get("scale", 1.0)
	b.scale = _vec(s, Vector3.ONE, mod, where + " transform.scale") if typeof(s) == TYPE_ARRAY else Vector3.ONE * float(s)
	b.rotation = _vec(t.get("rotation_degrees", [0, 0, 0]), Vector3.ZERO, mod, where + " transform.rotation_degrees")
	b.offset = _vec(t.get("offset", [0, 0, 0]), Vector3.ZERO, mod, where + " transform.offset")
	b.light = _vec(src.get("light", null), Vector3(0.0, 1.0, 0.5), mod, where + " light") if src.has("light") else null

	# The rider: everything the character needs to sit on it.
	var r = src.get("rider", {})
	if typeof(r) != TYPE_DICTIONARY:
		mod.errors.append("%s: \"rider\" must be a { ... } object." % where)
		return {}
	var rider := {}
	var car: bool = b.kind == "car"
	# A car rider sits upright, hands close together on a wheel, feet forward on the floor.
	var d_hand: Array = [0.18, 1.0, 0.40] if car else [0.27, 1.05, 0.47]
	var d_foot: Array = [0.16, 0.5, 0.42] if car else [0.3, 0.6, -0.05]
	rider.visible = bool(r.get("visible", true))
	rider.seat = _vec(r.get("seat", [0, 1.0, -0.14]), Vector3(0, 1.0, -0.14), mod, where + " rider.seat")
	rider.lean = deg_to_rad(float(r.get("lean_degrees", 0.0 if car else 43.0)))
	rider.hand_left = _vec(r.get("hand_left", d_hand), Vector3(d_hand[0], d_hand[1], d_hand[2]), mod, where + " rider.hand_left")
	rider.hand_right = _vec(r.get("hand_right", [-d_hand[0], d_hand[1], d_hand[2]]), Vector3(-d_hand[0], d_hand[1], d_hand[2]), mod, where + " rider.hand_right")
	rider.pedalling = bool(r.get("pedalling", b.kind == "bike"))
	if rider.pedalling:
		rider.crank_center = _vec(r.get("crank_center", [0, 0.34, 0]), Vector3(0, 0.34, 0), mod, where + " rider.crank_center")
		rider.game_cranks = bool(r.get("game_cranks", true))
	else:
		rider.foot_left = _vec(r.get("foot_left", d_foot), Vector3(d_foot[0], d_foot[1], d_foot[2]), mod, where + " rider.foot_left")
		rider.foot_right = _vec(r.get("foot_right", [-d_foot[0], d_foot[1], d_foot[2]]), Vector3(-d_foot[0], d_foot[1], d_foot[2]), mod, where + " rider.foot_right")
	rider.follow_bone = str(r.get("follow_bone", ""))
	rider.bounce = float(r.get("bounce", 0.0))
	b.rider = rider

	# Wheels (bikes) and animations (anything).
	var w = src.get("wheels", {})
	w = w if typeof(w) == TYPE_DICTIONARY else {}
	b.wheels = []
	for n in w.get("nodes", ["WheelFront", "WheelRear"] if b.kind == "bike" else []):
		b.wheels.append(str(n))
	b.wheel_radius = maxf(0.05, float(w.get("radius", 0.34)))
	b.animations = []
	var anims = src.get("animations", [])
	var model_speeds := {}   # animation name (lower case) -> move_speed from the model file, units/s
	var size: float = (b.scale.x + b.scale.y + b.scale.z) / 3.0
	if typeof(anims) == TYPE_ARRAY:
		for a in anims:
			if typeof(a) != TYPE_DICTIONARY or str(a.get("name", "")) == "":
				mod.warnings.append("%s: an animation has an empty \"name\". Type the animation's name from the model (like \"Walk\"), or it will not play." % where)
				continue
			var normal := 10.0
			if a.has("normal_kmh"):
				normal = float(a.normal_kmh)
			elif a.has("move_speed"):
				# The speed written in settings.json: model units per second at normal
				# playback (how far the model goes so its feet do not slide).
				normal = float(a.move_speed) * size * 3.6
			else:
				# No speed typed in: the model's own, from its glTF extras ("move_speed",
				# model units per second at normal playback), grown with the model's scale.
				if model_speeds.is_empty():
					model_speeds = model_move_speeds(model_path)
					model_speeds["_read"] = true
				var ms := float(model_speeds.get(str(a.name).to_lower(), 0.0))
				if ms > 0.0:
					normal = ms * size * 3.6
				else:
					mod.warnings.append("%s: animation \"%s\" has no normal_kmh and the model gives no move_speed; using 10 km/h." % [where, a.name])
			b.animations.append({"name": str(a.name), "from_kmh": float(a.get("from_kmh", 0.0)),
				"normal_kmh": maxf(0.1, normal), "loop": bool(a.get("loop", true))})
	b.animations.sort_custom(func(x, y): return x.from_kmh < y.from_kmh)
	b.idle_animation = str(src.get("idle_animation", ""))
	b.stop_below_kmh = float(src.get("stop_below_kmh", 0.8))
	b.trail = _trail(src.get("trail", null), b.kind, mod, where)
	if b.kind == "mount" and b.animations.is_empty():
		mod.warnings.append("%s: a mount with no \"animations\" will not move its legs." % where)
	return b


## The most watts a mod's gas may make. A mod that asks for more does not load.
const MAX_WATTS := 200
const ACTIONS := ["steer_left", "steer_right", "gas", "brake", "pause", "skip", "talk"]
const INPUT_HELP := "write \"key W\", \"button 5\", \"axis 2\" or \"axis 2 from 1 to -1\""

## A mod's "controls": another device that rides the bike. {key, name, about,
## max_watts, setup, inputs}, or {} when every action is empty (the mod has none).
## "setup": true asks the player to turn and press things instead (a steering wheel).
static func _controls(src, mod: Dictionary) -> Dictionary:
	if typeof(src) != TYPE_DICTIONARY:
		mod.errors.append("\"controls\" must be a { ... } part.")
		return {}
	var device := str(src.get("device", "")).strip_edges()
	var found := {}
	for action: String in ACTIONS:
		var list = src.get(action, "")
		if typeof(list) != TYPE_ARRAY:
			list = [list]
		var out := []
		for text in list:
			if str(text).strip_edges() == "":
				continue
			var one := _input(str(text), device)
			if one.is_empty():
				mod.errors.append("controls \"%s\": \"%s\" is not something to press or turn; %s." % [action, text, INPUT_HELP])
			else:
				out.append(one)
		if not out.is_empty():
			found[action] = out
	for key: String in src:
		if key not in ACTIONS and key not in ["name", "about", "device", "max_watts", "setup"]:
			mod.warnings.append("controls: \"%s\" is not a setting; the actions are %s." % [key, ", ".join(ACTIONS)])
	var setup: bool = typeof(src.get("setup")) == TYPE_BOOL and src.setup
	if setup and not found.is_empty():
		mod.warnings.append("controls: with \"setup\": true the player's own setup is used, not the inputs written here.")
	if found.is_empty() and not setup:
		return {}
	if not setup and not found.has("gas") and not (found.has("steer_left") and found.has("steer_right")):
		mod.errors.append("\"controls\" needs a \"gas\", or a \"steer_left\" and a \"steer_right\".")
	var asked = src.get("max_watts", MAX_WATTS)
	if typeof(asked) not in [TYPE_FLOAT, TYPE_INT] or not float(asked) <= MAX_WATTS:
		mod.errors.append("controls: \"max_watts\" must be a number, %d at most. That is the limit for every mod." % MAX_WATTS)
		return {}
	if asked < 50:
		mod.warnings.append("controls: \"max_watts\" works from 50 to %d; using 50." % MAX_WATTS)
	var watts := int(maxf(asked, 50.0))
	var called := str(src.get("name", "")).strip_edges()
	var about := str(src.get("about", "")).strip_edges()
	return {"key": mod.id + "/controls", "name": called if called != "" else mod.name,
		"about": about if about != "" else "From the mod %s" % mod.name, "max_watts": watts, "setup": setup, "inputs": found}


## "key W", "button 5", "axis 2" (0 let go, 1 all the way) or "axis 2 from 1 to -1".
## {} when it is none of these.
## A mod's "display": a script of the mod's own that moves the view for a device
## that is plugged in, like a head tracker (display.gd). {key, name, about, script,
## device, openxr, sum, folder, mod_id}, or {} when the mod has none. "openxr": true has Godot
## start its VR part (OpenXR) with the game, from the start after the mod is picked. The script is the
## first .gd in the mod's display folder, unless "script" names another.
const DISPLAY_KEYS := ["name", "about", "script", "device", "openxr"]

static func _display(src, mod: Dictionary) -> Dictionary:
	var found := PackedStringArray()
	for f in _files_in(mod.dir.path_join("display")):
		if f.get_extension().to_lower() == "gd":
			found.append(f)
	found.sort()
	if src == null:
		if found.is_empty():
			return {}
		src = {}
	if typeof(src) != TYPE_DICTIONARY:
		mod.errors.append("\"display\" must be a { ... } part.")
		return {}
	for key in src:
		if not key in DISPLAY_KEYS:
			mod.warnings.append("display: \"%s\" is not a setting; there are %s." % [key, ", ".join(DISPLAY_KEYS)])
	var script := str(src.get("script", "")).strip_edges().replace("\\", "/")
	if script == "":
		if found.is_empty():
			mod.errors.append("display: there is no script. Put your .gd file in the mod's display folder.")
			return {}
		script = "display/" + found[0]
	if script.contains("..") or script.begins_with("/") or script.contains(":") or script.get_extension().to_lower() != "gd":
		mod.errors.append("display: \"script\" must be a .gd file inside the mod, like \"display/look.gd\".")
		return {}
	var path: String = mod.dir.path_join(script)
	if not FileAccess.file_exists(path):
		mod.errors.append("display: the script %s is not in the mod." % script)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var device := str(src.get("device", "")).strip_edges()
	var asks := _has_func(text, "plugged_in")
	if device == "" and not asks and not src.has("script"):
		return {}        # the template's script, not filled in: the mod does not use this part
	if not _has_func(text, "frame"):
		mod.errors.append("display: %s needs a func frame(view, delta). That is where it changes what is shown." % script)
	if device == "" and not asks:
		mod.errors.append("display: say which device it is for. Write part of its name as \"device\" in settings.json, or give %s a func plugged_in(view) that answers true or false." % script)
	if src.has("openxr") and typeof(src.openxr) != TYPE_BOOL:
		mod.errors.append("display: \"openxr\" must be true or false (no quotes).")
	var called := str(src.get("name", "")).strip_edges()
	return {"key": mod.id + "/display", "openxr": src.get("openxr", false) == true, "name": called if called != "" else mod.name, "about": str(src.get("about", mod.description)),
		"script": path, "device": device, "sum": text.sha256_text(), "folder": mod.dir, "mod_id": mod.id}


## Does this GDScript have a function of that name? (Not one that is commented out.)
static func _has_func(text: String, called: String) -> bool:
	for line in text.split("\n"):
		if line.begins_with("func %s(" % called) or line.begins_with("static func %s(" % called):
			return true
	return false


static func _input(text: String, device: String) -> Dictionary:
	var words := text.strip_edges().split(" ", false)
	if words.size() < 2:
		return {}
	match words[0].to_lower():
		"key":
			var code := OS.find_keycode_from_string(" ".join(words.slice(1)))
			return {"key": code} if code != KEY_NONE else {}
		"button":
			return {"button": int(words[1]), "device": device} if words.size() == 2 and words[1].is_valid_int() else {}
		"axis":
			if not words[1].is_valid_int():
				return {}
			if words.size() == 2:
				return {"axis": int(words[1]), "from": 0.03, "to": 1.0, "device": device}
			if words.size() == 6 and words[2] == "from" and words[4] == "to" and words[3].is_valid_float() and words[5].is_valid_float() \
					and not is_equal_approx(float(words[3]), float(words[5])):
				return {"axis": int(words[1]), "from": float(words[3]), "to": float(words[5]), "device": device}
	return {}


## A mod's splash screens: {"opening": path, "loading": path}, or {} when it
## has none. Found by name in the splashscreens folder (opening.png,
## loading.png; jpg and webp too), or named in settings.json. A mod that brings
## splash screens must bring both.
static func _splash(src, mod: Dictionary) -> Dictionary:
	var named := {}
	if typeof(src) == TYPE_DICTIONARY:
		named = src
	elif src != null:
		mod.warnings.append("\"splashscreens\" must be a { ... } object; looking in the splashscreens folder instead.")
	var out := {}
	var missing := []
	for kind in SPLASHES:
		var path := ""
		if named.has(kind) and str(named[kind]) != "":
			path = mod.dir.path_join(str(named[kind]))
			if not FileAccess.file_exists(path):
				mod.errors.append("Splash screen \"%s\": the picture \"%s\" is not in the mod zip." % [kind, named[kind]])
				continue
			if path.get_extension().to_lower() not in PICTURES:
				mod.errors.append("Splash screen \"%s\" must be a .png, .jpg or .webp picture." % kind)
				continue
		else:
			for ext in PICTURES:
				var p: String = mod.dir.path_join(SPLASH_DIR).path_join("%s.%s" % [kind, ext])
				if FileAccess.file_exists(p):
					path = p
					break
		if path == "":
			missing.append(kind)
		else:
			out[kind] = path
	if out.is_empty():
		return {}
	if not missing.is_empty():
		mod.errors.append("Splash screens come as a pair. This mod has no \"%s\" picture: put %s.png in its splashscreens folder (opening = while the game opens, loading = while a level loads)." % [missing[0], missing[0]])
		return {}
	return out


## A bike's trail: a picture stamped on the ground where its feet land
## ("footfall") or every so many metres ("distance"). {} when it has none.
## Nothing has to be written for one: a picture in the mod's "trails" folder is
## found and used by itself, with the feet found from the model.
static func _trail(t, kind: String, mod: Dictionary, where: String) -> Dictionary:
	where += " trail"
	if t != null and typeof(t) != TYPE_DICTIONARY:
		mod.warnings.append("%s must be a { ... } object; using the automatic one." % where)
		t = null
	if t == null:
		t = {}
	var image := str(t.get("image", ""))
	if image == "":
		# Automatic: the first picture in the mod's trails folder.
		for folder in TRAIL_DIRS:
			var found := []
			for f in _files_in(mod.dir.path_join(folder)):
				if f.get_extension().to_lower() in ["svg", "png"]:
					found.append(f)
			if not found.is_empty():
				found.sort()
				image = folder + "/" + found[0]
				break
		if image == "":
			if not t.is_empty():
				mod.warnings.append("%s: no \"image\" and no picture in the trails folder; no trail." % where)
			return {}
	var image_path: String = mod.dir.path_join(image)
	if image == "" or not FileAccess.file_exists(image_path):
		mod.warnings.append("%s: image \"%s\" not found in the mod zip; no trail." % [where, image])
		return {}
	if image.get_extension().to_lower() not in ["svg", "png"]:
		mod.warnings.append("%s: the image must be an .svg or .png; no trail." % where)
		return {}
	var out := {"image_path": image_path}
	var size = t.get("size", [0.2, 0.2])
	out.size = Vector2(float(size[0]), float(size[1])) if typeof(size) == TYPE_ARRAY and size.size() == 2 else Vector2(0.2, 0.2)
	if typeof(size) != TYPE_ARRAY or size.size() != 2:
		mod.warnings.append("%s size should be [width, length] in metres." % where)
	out.placement = str(t.get("placement", "footfall" if kind == "mount" else "distance"))
	if out.placement not in PLACEMENTS:
		mod.warnings.append("%s placement should be footfall or distance; using footfall." % where)
		out.placement = "footfall"
	out.every_m = maxf(0.02, float(t.get("every_m", 0.5)))
	out.rotation = deg_to_rad(float(t.get("rotation_degrees", 0.0)))
	out.max_marks = clampi(int(t.get("max_marks", 80)), 1, 400)
	out.opacity = float(t.get("opacity", 0.85))
	out.hide_game_trail = bool(t.get("hide_game_trail", true))
	# Dust: a puff where and when each stamp appears ("feet", the automatic
	# choice), the game's own stream behind the rear wheel ("game"), or none.
	out.dust = str(t.get("dust", "feet"))
	if out.dust not in DUSTS:
		mod.warnings.append("%s dust should be feet, game or none; using feet." % where)
		out.dust = "feet"
	# Where the stamps go: feet (a bone each, for footfall) or fixed points under the bike.
	out.feet = []
	var feet = t.get("feet", [])
	if typeof(feet) == TYPE_ARRAY:
		for f in feet:
			if typeof(f) != TYPE_DICTIONARY:
				continue
			var foot := {"bone": str(f.get("bone", "")), "offset": Vector3.ZERO, "mirror": bool(f.get("mirror", false))}
			if f.has("offset"):
				foot.offset = _vec(f.offset, Vector3.ZERO, mod, where + " feet offset")
			out.feet.append(foot)
	# No feet written: for footfall they are found from the model when it loads
	# (the lowest end bones); for distance the stamp goes under the rear wheel.
	if out.placement == "distance" and out.feet.is_empty():
		out.feet.append({"bone": "", "offset": Vector3(0.0, 0.0, -0.55), "mirror": false})
	return out


## Each animation's "move_speed" (model units per second when played at normal
## speed: how far the model would travel so its feet do not slide), read from
## the glTF file's extras. Keys are lower-case animation names.
static func model_move_speeds(path: String) -> Dictionary:
	var out := {}
	var json_text := ""
	if path.get_extension().to_lower() == "gltf":
		json_text = FileAccess.get_file_as_string(path)
	else:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_32() != 0x46546C67:   # "glTF"
			return out
		f.get_32()                   # version
		f.get_32()                   # total length
		var chunk_len := f.get_32()
		if f.get_32() != 0x4E4F534A:  # "JSON"
			return out
		json_text = f.get_buffer(chunk_len).get_string_from_utf8()
	var d = JSON.parse_string(json_text)
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for a in d.get("animations", []):
		var ex = a.get("extras", {})
		if typeof(ex) == TYPE_DICTIONARY and ex.has("move_speed"):
			out[str(a.get("name", "")).to_lower()] = float(ex.move_speed)
	return out


## ">=1.0.0", ">1.2", "1.0.0" (exact) or "*".
static func version_ok(have: String, need: String) -> bool:
	need = need.strip_edges()
	if need == "" or need == "*":
		return true
	var op := "=="
	for o in [">=", "<=", ">", "<", "=="]:
		if need.begins_with(o):
			op = o
			need = need.substr(o.length()).strip_edges()
			break
	var c := compare(have, need)
	match op:
		">=": return c >= 0
		"<=": return c <= 0
		">": return c > 0
		"<": return c < 0
	return c == 0


static func compare(a: String, b: String) -> int:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func _files_in(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()


static func _is_id(s: String) -> bool:
	for c in s:
		if not ID_CHARS.contains(c):
			return false
	return true


static func _text(d: Dictionary, key: String, fallback: String, mod: Dictionary) -> String:
	if not d.has(key):
		return fallback
	if typeof(d[key]) != TYPE_STRING:
		mod.warnings.append("\"%s\" should be text in quotes." % key)
	return str(d[key])


static func _vec(v, fallback: Vector3, mod: Dictionary, where: String) -> Vector3:
	if typeof(v) == TYPE_ARRAY and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	mod.warnings.append("%s should be three numbers like [0, 1.0, 0.2]." % where)
	return fallback
