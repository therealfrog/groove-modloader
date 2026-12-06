extends RefCounted
## Reads and checks a mod's mod.json. Every problem found is kept in "errors"
## (the mod is not loaded) or "warnings" (it loads, the Mods panel shows them),
## so a broken mod never crashes the game. Units: metres, degrees and km/h.
## Rider space: +Z is forward, +Y is up, +X is the rider's left.

const KINDS := ["bike", "mount"]
const SCENES := ["all", "not_snow", "snow"]
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_.-"


## Parse <dir>/mod.json. Returns a mod Dictionary; check its "errors".
static func read(dir: String, loader_version: String) -> Dictionary:
	var mod := {"dir": dir, "id": dir.get_file(), "name": dir.get_file(), "version": "?", "author": "?",
		"description": "", "bikes": [], "errors": [], "warnings": []}
	var path := dir.path_join("mod.json")
	if not FileAccess.file_exists(path):
		mod.errors.append("No mod.json in this zip.")
		return mod
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		mod.errors.append("mod.json line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return mod
	var d = json.data
	if typeof(d) != TYPE_DICTIONARY:
		mod.errors.append("mod.json must be one { ... } object.")
		return mod
	mod.id = _text(d, "id", "", mod)
	if mod.id == "" or not _is_id(mod.id):
		mod.errors.append("\"id\" is needed: lower-case letters, digits and . _ - only (like \"yourname.horse\").")
	mod.name = _text(d, "name", mod.id, mod)
	mod.version = _text(d, "version", "1.0.0", mod)
	mod.author = _text(d, "author", "unknown", mod)
	mod.description = _text(d, "description", "", mod)
	var needs := _text(d, "loader_version", ">=1.0.0", mod)
	if not version_ok(loader_version, needs):
		mod.errors.append("Needs mod loader %s; this is %s. Update the mod loader." % [needs, loader_version])
	var bikes = d.get("bikes", [])
	if typeof(bikes) != TYPE_ARRAY or bikes.is_empty():
		mod.errors.append("\"bikes\" must list at least one bike.")
		return mod
	var seen := {}
	for i in bikes.size():
		var b := _bike(bikes[i], i, mod)
		if b.is_empty():
			continue
		if seen.has(b.id):
			mod.errors.append("Two bikes share the id \"%s\"." % b.id)
			continue
		seen[b.id] = true
		b["key"] = "%s/%s" % [mod.id, b.id]
		b["mod_id"] = mod.id
		mod.bikes.append(b)
	return mod


static func _bike(src, i: int, mod: Dictionary) -> Dictionary:
	var where := "bikes[%d]" % i
	if typeof(src) != TYPE_DICTIONARY:
		mod.errors.append("%s must be a { ... } object." % where)
		return {}
	var b := {}
	b.id = str(src.get("id", ""))
	if b.id == "" or not _is_id(b.id):
		mod.errors.append("%s needs an \"id\" (lower-case letters, digits, . _ -)." % where)
		return {}
	where = "bike \"%s\"" % b.id
	b.name = str(src.get("name", b.id))
	b.kind = str(src.get("kind", "bike"))
	if b.kind not in KINDS:
		mod.errors.append("%s: \"kind\" must be \"bike\" (wheels and pedals) or \"mount\" (an animal or anything that walks)." % where)
		return {}
	b.model = str(src.get("model", ""))
	var model_path: String = mod.dir.path_join(b.model)
	if b.model == "" or not FileAccess.file_exists(model_path):
		mod.errors.append("%s: model file \"%s\" not found in the mod zip." % [where, b.model])
		return {}
	if b.model.get_extension().to_lower() not in ["glb", "gltf"]:
		mod.errors.append("%s: the model must be a .glb or .gltf file." % where)
		return {}
	b.model_path = model_path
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
	rider.visible = bool(r.get("visible", true))
	rider.seat = _vec(r.get("seat", [0, 1.0, -0.14]), Vector3(0, 1.0, -0.14), mod, where + " rider.seat")
	rider.lean = deg_to_rad(float(r.get("lean_degrees", 43.0)))
	rider.hand_left = _vec(r.get("hand_left", [0.27, 1.05, 0.47]), Vector3(0.27, 1.05, 0.47), mod, where + " rider.hand_left")
	rider.hand_right = _vec(r.get("hand_right", [-0.27, 1.05, 0.47]), Vector3(-0.27, 1.05, 0.47), mod, where + " rider.hand_right")
	rider.pedalling = bool(r.get("pedalling", b.kind == "bike"))
	if rider.pedalling:
		rider.crank_center = _vec(r.get("crank_center", [0, 0.34, 0]), Vector3(0, 0.34, 0), mod, where + " rider.crank_center")
		rider.game_cranks = bool(r.get("game_cranks", true))
	else:
		rider.foot_left = _vec(r.get("foot_left", [0.3, 0.6, -0.05]), Vector3(0.3, 0.6, -0.05), mod, where + " rider.foot_left")
		rider.foot_right = _vec(r.get("foot_right", [-0.3, 0.6, -0.05]), Vector3(-0.3, 0.6, -0.05), mod, where + " rider.foot_right")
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
				mod.warnings.append("%s: each animation needs a \"name\"." % where)
				continue
			var normal := 10.0
			if a.has("normal_kmh"):
				normal = float(a.normal_kmh)
			elif a.has("move_speed"):
				# The speed written in mod.json: model units per second at normal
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
	if b.kind == "mount" and b.animations.is_empty():
		mod.warnings.append("%s: a mount with no \"animations\" will not move its legs." % where)
	return b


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
