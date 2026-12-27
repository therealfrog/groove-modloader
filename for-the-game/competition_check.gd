extends RefCounted
## For Groove itself, not part of the mod loader: may this rider enter a competition?
## Copy it into the game (docs/COMPETITIONS.md). It runs from the game's own files and
## works everything out itself; the loader is only asked once its files are proven official.
## Whatever cannot be checked does not pass.

const LOADER := "GrooveModLoader"
## The only other settings the loader writes in override.cfg (the opening picture).
const SPLASH := ["boot_splash/show_image", "boot_splash/image", "boot_splash/fullsize", "boot_splash/stretch_mode", "boot_splash/bg_color"]
const NOT_COUNTED := ["fingerprint.txt", "INSTALLED.txt", ".gdignore"]


## Why not, a sentence each; empty when they may. `official` is the loader's
## fingerprints.json ({version: fingerprint}), kept in the game or on the competition's
## server, never read from the player's own mod loader.
static func problems(tree: SceneTree, official: Dictionary) -> PackedStringArray:
	var script := ""
	for dir in [OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")]:
		var path: String = dir.path_join("override.cfg")
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			return ["override.cfg cannot be read, so the game cannot be checked."]
		for section in cfg.get_sections():
			for key in cfg.get_section_keys(section):
				if section == "autoload" and key == LOADER:
					script = str(cfg.get_value(section, key)).trim_prefix("*")
				elif section != "application" or key not in SPLASH:
					return ["override.cfg changes the game (%s/%s)." % [section, key]]
	var loader := tree.root.get_node_or_null(LOADER)
	if script == "" and loader == null:
		return []                    # no mods at all
	if script == "" or loader == null or loader.get_script() == null or loader.get_script().resource_path != script:
		return ["The mod loader that is running is not the installed one."]
	var now := fingerprint(script.get_base_dir())
	if now == "" or now not in official.values():
		return ["The mod loader has been changed, or this version is not known."]
	return loader.competition_reasons()


## The same sum as the loader's tools/fingerprint.py.
static func fingerprint(dir: String) -> String:
	var all := PackedStringArray()
	for f in _files(dir):
		if f in NOT_COUNTED:
			continue
		var bytes := FileAccess.get_file_as_bytes(dir.path_join(f))
		if FileAccess.get_open_error() != OK:
			return ""
		all.append("%s %s\n" % [_sha(_lf(bytes)), f])
	return _sha("".join(all).to_utf8_buffer()) if not all.is_empty() else ""


static func _files(dir: String, inside := "") -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir.path_join(inside))
	if d == null:
		return out
	d.include_hidden = true
	for f in d.get_files():
		out.append(inside.path_join(f))
	for sub in d.get_directories():
		out.append_array(_files(dir, inside.path_join(sub)))
	out.sort()
	return out


static func _lf(bytes: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(bytes.size())
	var n := 0
	for i in bytes.size():
		if bytes[i] == 13 and i + 1 < bytes.size() and bytes[i + 1] == 10:
			continue
		out[n] = bytes[i]
		n += 1
	out.resize(n)
	return out


static func _sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish().hex_encode()
