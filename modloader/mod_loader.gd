extends Node
## Groove Mod Loader. The installer adds this script to the game's override.cfg
## as an autoload, so Godot starts it right after the game's own autoloads.
## It finds the mods, one .zip each with a settings.json inside, in <game>/mods, shows the Mods panel on the
## home screen and swaps the rider's bike for the chosen mod bike on each ride.
## In a Groove with a Character screen (CharacterLook), the mods' characters are
## listed there with the game's bikes instead, and the game asks for them; riders
## who do not have the mod see the game's bike.
## A mod's controls, like the Steering Wheel mod's, can ride the bike (controls.gd).
## A mod's display script can move the view for a device that is plugged in (display.gd).
## It changes no file of the game: uninstalling removes it completely.

const VERSION := "1.11.0"
const SETTINGS := "user://mod_loader.cfg"
const LOG := "user://mod_loader.log"
const ZIP_CACHE := "user://mod_loader_zips"   ## zipped mods are unpacked here to be read

signal mods_changed
signal selection_changed

var here: String                 ## this script's folder (<game>/modloader)
var game_dir: String             ## the game's folder
var mods_dir: String             ## <game>/mods
var mods: Array = []             ## every mod found, broken ones too (see "errors")
var bikes: Array = []            ## every bike of every working, enabled mod
var problems := 0                ## mods that were asked to load but have errors
var selected := ""               ## "mod_id/bike_id", or "" for the game's own bike
var mod_controls: Array = []     ## every working, enabled mod's controls: {key, name, about, max_watts, setup, inputs}
var controls: Node               ## what rides the bike besides a trainer (controls.gd)
var mod_displays: Array = []     ## every working, enabled mod's display: {key, name, about, script, device, sum, folder}
var display: Node                ## runs the picked one's script while its device is plugged in (display.gd)
var updater: Node                ## looks for a newer mod loader and puts it in (updater.gd)
var splashes: Array = []         ## every working, enabled mod's splash screens: {key, name, opening, loading}
var splash := AUTO               ## the chosen splash mod's id, "" for plain, or AUTO (never chosen: the first there is)
const AUTO := "*"
var disabled := {}               ## mod id -> true for mods switched off in the panel
var _models := {}                ## model path -> PackedScene, so a ride reloads fast
var _log_file: FileAccess
var _Manifest: GDScript
var _Controller: GDScript
var _Competition: GDScript
var _loading: Node               ## the loading screen (loading_screen.gd)


func _enter_tree() -> void:
	name = "GrooveModLoader"
	here = ProjectSettings.globalize_path((get_script() as Script).resource_path.get_base_dir())
	game_dir = here.get_base_dir()
	mods_dir = game_dir.path_join("mods")
	_log_file = FileAccess.open(LOG, FileAccess.WRITE)


func _ready() -> void:
	_Manifest = load(here.path_join("manifest.gd"))
	_Controller = load(here.path_join("bike_controller.gd"))
	_Competition = load(here.path_join("competition.gd"))
	log_line("Groove Mod Loader %s (Godot %s on %s); mods in %s" % [VERSION, Engine.get_version_info().string, OS.get_name(), mods_dir])
	controls = load(here.path_join("controls.gd")).new()
	controls.name = "Controls"
	controls.loader = self
	display = load(here.path_join("display.gd")).new()
	display.name = "Display"
	display.loader = self
	updater = load(here.path_join("updater.gd")).new()
	updater.name = "Updater"
	updater.loader = self
	_load_settings()
	scan()
	add_child(controls)
	add_child(display)
	add_child(updater)
	get_tree().node_added.connect(_on_node_added)
	var menu: Node = load(here.path_join("mods_menu.gd")).new()
	menu.loader = self
	add_child(menu)
	_loading = load(here.path_join("loading_screen.gd")).new()
	_loading.loader = self
	add_child(_loading)
	_sync_boot_splash()
	for why in competition_reasons():
		log_line("Not for competitions: %s" % why)


## Why a ride with these mods may not count in a competition; empty when it may.
## The game checks the loader's files before it believes this: docs/COMPETITIONS.md.
func competition_reasons() -> PackedStringArray:
	return _Competition.reasons(self)


## The picture shown while the game opens. Godot reads it from override.cfg
## before any script runs, so the loader keeps that file in step with the mods
## chosen mod's "opening" splash picture: the game opens on it from the next
## start; with none, on plain dark blue. (Never the Godot logo.)
const BOOT_PICTURE := "user://mod_loader_boot_splash.png"
var _boot_source := ""
const XR_ON := "openxr/enabled=true"
const BOOT_COLOUR := "boot_splash/bg_color=Color(0, 0.047, 0.094, 1)"

func _sync_boot_splash() -> void:
	var nl := char(10)
	var cfg := ""
	for dir in [OS.get_executable_path().get_base_dir(), ProjectSettings.globalize_path("res://")]:
		var c: String = dir.path_join("override.cfg")
		if FileAccess.file_exists(c) and FileAccess.get_file_as_string(c).contains("GrooveModLoader="):
			cfg = c
			break
	if cfg == "":
		return
	var want := PackedStringArray(["[application]", "boot_splash/show_image=false", BOOT_COLOUR, ""])
	if game_has_own_splash():
		want = PackedStringArray()        # the game opens on its own picture: leave it alone
	var source: String = current_splash().get("opening", "")
	if source != "":
		# Godot wants a PNG; whatever picture the mod brings is saved as one.
		var boot := ProjectSettings.globalize_path(BOOT_PICTURE)
		if _boot_source != source or not FileAccess.file_exists(boot):
			_boot_source = source
			var img := Image.new()
			if img.load(source) != OK or img.save_png(boot) != OK:
				log_line("Could not read the splash picture %s." % source)
				source = ""
		if source != "":
			want = PackedStringArray(["[application]", "boot_splash/show_image=true", 'boot_splash/image="%s"' % boot,
				"boot_splash/fullsize=true", "boot_splash/stretch_mode=4", BOOT_COLOUR, ""])
	# A picked display that is for a VR headset: Godot starts its VR part (OpenXR) only with the game.
	if display != null and display.wants_openxr():
		want.append_array(PackedStringArray(["[xr]", XR_ON, "shaders/enabled=true", "openxr/startup_alert=false", ""]))
	var text := FileAccess.get_file_as_string(cfg)
	var crlf := char(13) + nl
	var eol := crlf if text.contains(crlf) else nl
	var lines := text.replace(crlf, nl).split(nl)
	# Our block runs from the ">>> Groove Mod Loader" line to its [autoload] line.
	var start := -1
	var stop := -1
	for i in lines.size():
		if start < 0 and lines[i].begins_with("; >>> Groove Mod Loader"):
			start = i
		elif start >= 0 and lines[i].strip_edges() == "[autoload]":
			stop = i
			break
	if start < 0 or stop < 0:
		return
	var out := PackedStringArray()
	out.append_array(lines.slice(0, start + 1))
	out.append_array(want)
	out.append_array(lines.slice(stop))
	var fresh := eol.join(out)
	if fresh == text:
		return
	var f := FileAccess.open(cfg, FileAccess.WRITE)
	if f == null:
		log_line("Could not update %s for the splash picture." % cfg)
		return
	f.store_string(fresh)
	if text.contains(XR_ON) != fresh.contains(XR_ON):
		log_line("VR (OpenXR) is switched %s from the next start of the game." % ("on" if fresh.contains(XR_ON) else "off"))
	else:
		log_line("Opening picture %s; the game opens with it from the next start." % ("set to " + source if source != "" else "removed"))


## The game keeps what mods added, with calls back into these scripts: let go of it
## before they are gone, or the game crashes as it closes.
func _exit_tree() -> void:
	var looks := game_characters()
	if looks:
		for m in mods:
			looks.unregister_mod(str(m.id))


func log_line(text: String) -> void:
	print("[mods] ", text)
	if _log_file:
		_log_file.store_line(text)
		_log_file.flush()


## Find (again) every mod in the mods folder.
func scan() -> void:
	var looks := game_characters()
	if looks:
		for m in mods:
			looks.unregister_mod(str(m.id))      # listed again below, if they are still here
	mods.clear()
	bikes.clear()
	splashes.clear()
	mod_controls.clear()
	mod_displays.clear()
	_models.clear()
	DirAccess.make_dir_recursive_absolute(mods_dir)
	var found := []   # [zip name, unpacked folder with settings.json]; every mod is one .zip
	for f in DirAccess.get_files_at(mods_dir):
		if f.get_extension().to_lower() == "zip":
			found.append([f, _unzip(mods_dir.path_join(f))])
	var ids := {}
	problems = 0
	for entry in found:
		var d: String = entry[0]
		var mod: Dictionary
		if entry[1] == "":
			mod = {"dir": "", "id": "zip:" + d, "name": d.get_basename(), "version": "?", "author": "?", "description": "",
				"bikes": [], "people": [], "controls": {}, "display": {}, "warnings": [], "errors": ["This zip could not be opened, or has no settings.json inside."]}
		else:
			mod = _Manifest.read(entry[1], VERSION)
		mod.source = d
		if ids.has(mod.id):
			mod.errors.append("Another mod (\"%s\") already uses the id \"%s\"." % [ids[mod.id], mod.id])
		ids[mod.id] = d
		mod.enabled = not disabled.has(mod.id)
		mods.append(mod)
		for w in mod.warnings:
			log_line("  warning in %s: %s" % [d, w])
		if not mod.errors.is_empty():
			for e in mod.errors:
				log_line("  ERROR in %s: %s" % [d, e])
			if not mod.get("hold", false):
				problems += 1
			continue
		var has := PackedStringArray()
		var count: int = mod.bikes.size() + mod.people.size()
		if count > 0:
			has.append("%d character%s" % [count, "" if count == 1 else "s"])
		if not mod.splash.is_empty():
			has.append("splash screens")
		if not mod.controls.is_empty():
			has.append("controls")
		if not mod.display.is_empty():
			has.append("a display script")
		log_line("Found %s %s by %s (%s)%s" % [mod.name, mod.version, mod.author, ", ".join(has),
			" - its load.txt says load = no" if mod.get("hold", false) else ("" if mod.enabled else " - switched off")])
		if mod.enabled and not mod.get("hold", false) and not mod.splash.is_empty():
			splashes.append({"key": mod.id, "name": mod.name, "opening": mod.splash.opening, "loading": mod.splash.loading})
		if mod.enabled and not mod.get("hold", false):
			if not mod.controls.is_empty():
				mod_controls.append(mod.controls)
			if not mod.display.is_empty():
				mod_displays.append(mod.display)
			bikes.append_array(mod.bikes)
			problems += _register_people(mod)
	if selected != "" and get_bike(selected).is_empty():
		log_line("The chosen bike %s is gone; riding the game's own." % selected)
		selected = ""
	if controls.picked != "" and controls.inputs().is_empty():
		log_line("The chosen controls %s are gone; back to the trainer." % controls.picked)
		controls.picked = ""
	display.refresh()
	_register_with_game()
	mods_changed.emit()
	if _loading:
		_loading.reset()
		_sync_boot_splash()


## Unpack a zipped mod into the cache and return the folder holding its
## settings.json (at the top of the zip or in one folder inside it), or "".
func _unzip(zip_path: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return ""
	var files := zip.get_files()
	var root := ""
	var has_manifest := false
	for f in files:
		if f.get_file() in _Manifest.FILES and f.count("/") <= 1:
			root = f.get_base_dir()
			has_manifest = true
			break
	var dest := ProjectSettings.globalize_path(ZIP_CACHE).path_join(zip_path.get_file().get_basename())
	_remove_tree(dest)
	if not has_manifest:
		zip.close()
		return ""
	for f in files:
		if f.ends_with("/") or f.contains("..") or f.begins_with("/") or f.contains(":"):
			continue   # folders, and nothing may land outside the cache
		if root != "" and not f.begins_with(root + "/"):
			continue
		var rel := f.substr(root.length() + 1) if root != "" else f
		var out := dest.path_join(rel)
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var w := FileAccess.open(out, FileAccess.WRITE)
		if w:
			w.store_buffer(zip.read_file(f))
			w.close()
	zip.close()
	return dest


func _remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func get_bike(key: String) -> Dictionary:
	for b in bikes:
		if b.key == key:
			return b
	return {}


func select(key: String) -> void:
	selected = key
	_save_settings()
	log_line("Bike: %s" % (key if key != "" else "the game's own"))
	selection_changed.emit()


## Look for a newer mod loader each time the game starts, or not.
func set_update_look(on: bool) -> void:
	updater.on = on
	_save_settings()
	selection_changed.emit()


## Pick what rides the bike: "" for the trainer (see controls.gd).
func pick_controls(key: String) -> void:
	controls.pick(key)
	_save_settings()
	selection_changed.emit()


## Pick the mod whose display script moves the view: "" for none (see display.gd).
func pick_display(key: String) -> void:
	display.pick(key)
	_save_settings()
	_sync_boot_splash()
	selection_changed.emit()


## The splash screens in use ({key, name, opening, loading}), or {} for plain dark blue.
func current_splash() -> Dictionary:
	if splash == AUTO and game_has_own_splash():
		return {}      # the game's own picture, until a mod's is picked
	if splash == AUTO:
		return splashes[0] if not splashes.is_empty() else {}
	for s in splashes:
		if s.key == splash:
			return s
	return {}


## True when the game itself has a splash picture and a loading screen (newer Groove):
## the loader then adds its own only when a mod brings splash screens.
func game_has_own_splash() -> bool:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == "LoadingScreen":
			return true
	return false


## Pick a mod's splash screens by its id; "" for none.
func select_splash(key: String) -> void:
	splash = key
	_save_settings()
	log_line("Splash screens: %s" % (key if key != "" else "none"))
	_loading.reset()
	_sync_boot_splash()
	selection_changed.emit()


func set_enabled(mod_id: String, on: bool) -> void:
	if on:
		disabled.erase(mod_id)
	else:
		disabled[mod_id] = true
	_save_settings()
	scan()


## A picture file (.svg or .png) as a texture about `pixels` across, or null.
func load_picture(path: String, pixels := 256) -> Texture2D:
	var img := Image.new()
	var err := OK
	if path.get_extension().to_lower() == "svg":
		var data := FileAccess.get_file_as_bytes(path)
		err = img.load_svg_from_buffer(data, 1.0)
		if err == OK and maxi(img.get_width(), img.get_height()) > 0:
			var scale := float(pixels) / float(maxi(img.get_width(), img.get_height()))
			img = Image.new()
			err = img.load_svg_from_buffer(data, scale)      # drawn again at the size wanted: sharp, not stretched
	else:
		err = img.load(path)
	if err != OK or img.is_empty():
		log_line("Could not read the picture %s (error %d)." % [path, err])
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A fresh copy of a mod's model, or null (and a log line) if it cannot load.
func instance_model(bike: Dictionary) -> Node3D:
	var path: String = bike.model_path
	if not _models.has(path):
		# Built once, then copied: building twice from one GLTFState renames every bone ("Spine_2").
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(path, state)
		if err != OK:
			log_line("Could not read %s (error %d)." % [path, err])
			return null
		var built := doc.generate_scene(state)
		var packed := PackedScene.new()
		if built == null or packed.pack(built) != OK:
			log_line("Could not build %s." % path)
			if built:
				built.free()
			return null
		built.free()
		_models[path] = packed
	return (_models[path] as PackedScene).instantiate() as Node3D


## The game's CharacterLook class (newer Groove), or null for an older game.
func game_characters() -> GDScript:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == "CharacterLook":
			return load(c["path"]) as GDScript
	return null


## A newer Groove picks characters in its own Character screen: list every
## working mod's characters there. The game then calls back when a rider uses one.
func _register_with_game() -> void:
	var looks := game_characters()
	if looks == null:
		return
	for b in bikes:
		var bike: Dictionary = b
		looks.register_mod_bike(str(bike.mod_id), str(bike.key).trim_prefix(str(bike.mod_id) + "/"), str(bike.name),
			func(rider: Node3D) -> Node3D: return _attach_now(rider, bike))
	log_line("Listed %d character%s in the game's Character screen." % [bikes.size(), "" if bikes.size() == 1 else "s"])


## List a mod's people (a rigged .glb each) beside Man and Woman in the game's Character
## screen. The game checks each model; what it cannot use is told in the Mods panel.
## Returns 1 when something was wrong, else 0.
func _register_people(mod: Dictionary) -> int:
	if mod.people.is_empty():
		return 0
	var looks := game_characters()
	if looks == null or not looks.get_script_method_list().any(func(f: Dictionary) -> bool: return f.name == "register_mod_person"):
		mod.warnings.append("Its people need a newer Groove, one that can show mods' people in the Character screen.")
		log_line("  %s: this Groove cannot show mods' people yet." % mod.name)
		return 0
	var bad := 0
	for p in mod.people:
		var wrong: String = looks.register_mod_person(str(mod.id), str(p.id), str(p.name), str(p.model_path),
			{"bones": p.bones, "size": p.size, "turn_degrees": p.turn_degrees})
		if wrong != "":
			mod.errors.append("person \"%s\": %s." % [p.id, wrong])
			log_line("  ERROR in %s: person \"%s\": %s." % [mod.source, p.id, wrong])
			bad = 1
		else:
			log_line("  %s is in the game's Character screen, under Body." % p.name)
	return bad


## The game asks for a mod character on a rider (CharacterLook): put it on, or
## null when it is not used in this scene (the game's bike stays).
func _attach_now(rider: Node3D, bike: Dictionary) -> Node3D:
	var snow := bool(rider.get("fat_bike"))
	if (bike.scenes == "not_snow" and snow) or (bike.scenes == "snow" and not snow):
		log_line("%s is not used in this scene; riding the game's own bike." % bike.name)
		return null
	return _attach(rider, bike)


## Any node the game adds: when it is the rider, put the chosen bike under it.
func _on_node_added(node: Node) -> void:
	# A new screen (the ride, the summary, back to the menu) is about to build
	# itself, which holds every frame until it is done: cover that with the loading screen.
	if node.get_parent() == get_tree().root and node is Control and node.scene_file_path != "":
		# (Not the first screen: the game is still opening then, under the opening splash.)
		# (Nor when the game has its own loading screen and no mod brings another.)
		if Engine.get_process_frames() > 10 and _loading and not (game_has_own_splash() and current_splash().is_empty()):
			_loading.show_now()
	if selected == "" or not node is Node3D or game_characters() != null:
		return      # (a newer Groove asks for the character itself: _register_with_game)
	var s := node.get_script() as Script
	if s == null or s.get_global_name() != "Rider":
		return
	var bike := get_bike(selected)
	if bike.is_empty():
		return
	var snow := bool(node.get("fat_bike"))
	if (bike.scenes == "not_snow" and snow) or (bike.scenes == "snow" and not snow):
		log_line("%s is not used in this scene; riding the game's own bike." % bike.name)
		return
	node.ready.connect(_attach.bind(node, bike), CONNECT_ONE_SHOT)


func _attach(rider: Node3D, bike: Dictionary) -> Node3D:
	var model := instance_model(bike)
	if model == null:
		return null
	var c: Node3D = _Controller.new()
	c.name = "ModBike"
	rider.add_child(c)
	if not c.setup(self, rider, bike, model):
		c.queue_free()
		return null
	log_line("Riding %s." % bike.name)
	return c


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) != OK:
		return
	selected = str(cfg.get_value("mods", "bike", ""))
	splash = str(cfg.get_value("mods", "splash", AUTO))
	controls.picked = str(cfg.get_value("controls", "picked", ""))
	if controls.picked == "wheel":       # (its name before it was a mod)
		controls.picked = "therealfrog.steering-wheel/controls"
	var saved = cfg.get_value("controls", "wheel", {})
	controls.wheel = saved if typeof(saved) == TYPE_DICTIONARY else {}
	for id in cfg.get_value("mods", "disabled", []):
		disabled[str(id)] = true
	display.picked = str(cfg.get_value("display", "picked", ""))
	display.allowed = str(cfg.get_value("display", "allowed", ""))
	updater.on = bool(cfg.get_value("updates", "look", true))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mods", "bike", selected)
	cfg.set_value("mods", "splash", splash)
	cfg.set_value("mods", "disabled", disabled.keys())
	cfg.set_value("controls", "picked", controls.picked)
	cfg.set_value("controls", "wheel", controls.wheel)
	cfg.set_value("display", "picked", display.picked)
	cfg.set_value("display", "allowed", display.allowed)
	cfg.set_value("updates", "look", updater.on)
	cfg.save(SETTINGS)
