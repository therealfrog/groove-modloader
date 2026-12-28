extends Node
## Looks on GitHub for a newer Groove Mod Loader and, when asked, puts it in: the
## loader's own files, and a newer copy of each example mod that is installed.
## Files come from this project's releases page and nowhere else, are checked
## against the sum GitHub gives for them and against their own fingerprint, and
## the files in use are kept aside until the new ones are all in.

signal changed

const REPO := "therealfrog/groove-modloader"
const ASSET := "groovemodupdate.zip"                 ## the release file an update is read from
const PAGE := "https://github.com/therealfrog/groove-modloader/releases/latest"
const ZIP := "user://mod_loader_update.zip"
const NEW := "user://mod_loader_update"              ## the new files, unpacked and checked here first
const OLD := "user://mod_loader_before_update"       ## the files in use, to put back if a copy fails
const MOD := "user://mod_loader_update_mod.zip"
const KEEP := ["INSTALLED.txt", ".gdignore"]         ## what the installers write, not part of a release
const BIGGEST := 60 * 1024 * 1024

var api := "https://api.github.com/repos/%s/releases/latest" % REPO
var source := "https://github.com/%s/releases/download/" % REPO     ## an update comes from under here or not at all

var loader: Node
var on := true                 ## look when the game starts
var state := "idle"            ## idle | checking | latest | available | getting | done | failed
var latest := ""               ## the newest released version, once known
var message := ""              ## what went wrong, or what was done
var _url := ""
var _sum := ""                 ## the SHA-256 GitHub gives for the file
var _http: HTTPRequest


func _ready() -> void:
	if on:
		check()


## Ask GitHub which version is the newest.
func check() -> void:
	if state in ["checking", "getting", "done"]:
		return
	_now("checking")
	var http := _fresh()
	http.request_completed.connect(_checked)
	if http.request(api, ["Accept: application/vnd.github+json", "User-Agent: GrooveModLoader"]) != OK:
		_now("failed", "Could not look for updates.")


func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_now("failed", "Could not reach GitHub to look for updates. Are you online?")
		return
	var d: Variant = _json(body.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY:
		_now("failed", "GitHub's answer could not be read.")
		return
	var tag := str((d as Dictionary).get("tag_name", "")).trim_prefix("v")
	if not _is_version(tag):
		_now("failed", "GitHub's answer could not be read.")
		return
	latest = tag
	_url = ""
	_sum = ""
	var assets: Variant = (d as Dictionary).get("assets", [])
	for a: Variant in (assets if typeof(assets) == TYPE_ARRAY else []):
		if typeof(a) == TYPE_DICTIONARY and str(a.get("name", "")) == ASSET:
			var url := str(a.get("browser_download_url", ""))
			var sum := str(a.get("digest", ""))
			if url.begins_with(source) and not ".." in url and sum.begins_with("sha256:") and int(a.get("size", 0)) <= BIGGEST:
				_url = url
				_sum = sum.trim_prefix("sha256:").to_lower()
	if loader._Manifest.compare(latest, loader.VERSION) <= 0:
		_now("latest")
	else:
		loader.log_line("Update: %s is out (this is %s)." % [latest, loader.VERSION])
		_now("available")


## Can the newer version be put in from here? (Otherwise: the download page.)
func can_install() -> bool:
	return state == "available" and _url != ""


## Get the newer version and put it in. The game must be started again to use it.
func install() -> void:
	if not can_install():
		return
	_now("getting")
	var http := _fresh()
	http.download_file = ZIP
	http.body_size_limit = BIGGEST
	http.request_completed.connect(_got)
	if http.request(_url, ["User-Agent: GrooveModLoader"]) != OK:
		_now("failed", "Could not start the download.")


func _got(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_now("failed", "The download did not finish. Try again, or get it from the download page.")
		return
	if FileAccess.get_sha256(ZIP) != _sum:
		_now("failed", "The downloaded file is not the one GitHub lists, so it was not used.")
		return
	var why := _put_in()
	DirAccess.remove_absolute(ZIP)
	_clear(NEW)
	_clear(OLD)
	if why != "":
		loader.log_line("Update to %s failed: %s" % [latest, why])
		_now("failed", why)
		return
	loader.log_line("Updated to %s. %s" % [latest, message])
	_now("done", message)


## Close the game and open it again, to use what was just put in.
func restart() -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func open_page() -> void:
	OS.shell_open(PAGE)


## Unpack, check, and only then swap the loader's files. "" when it worked, else why not.
func _put_in() -> String:
	var zip := ZIPReader.new()
	if zip.open(ZIP) != OK:
		return "The downloaded file could not be opened."
	_clear(NEW)
	DirAccess.make_dir_recursive_absolute(NEW)
	var names := PackedStringArray()
	var mods := PackedStringArray()
	var file_name := RegEx.create_from_string("^modloader/([a-z0-9_]+\\.gd|fingerprint\\.txt)$")
	var mod_name := RegEx.create_from_string("^mods/[a-z0-9_-]+\\.zip$")
	for f in zip.get_files():
		if f.ends_with("/"):
			continue
		if file_name.search(f):
			var w := FileAccess.open(NEW.path_join(f.get_file()), FileAccess.WRITE)
			if w == null:
				return "Could not unpack the update."
			w.store_buffer(zip.read_file(f))
			w.close()
			names.append(f.get_file())
		elif mod_name.search(f):
			mods.append(f)
		else:
			return "The update has a file in it that does not belong there, so it was not used."
	# The new files must be a whole, unchanged release of the version we asked for.
	var mark := FileAccess.get_file_as_string(NEW.path_join("fingerprint.txt")).strip_edges()
	if mark == "" or loader._Competition.fingerprint(NEW) != mark:
		return "The update's files do not match their fingerprint, so it was not used."
	if not ('const VERSION := "%s"' % latest) in FileAccess.get_file_as_string(NEW.path_join("mod_loader.gd")):
		return "The update is not version %s, so it was not used." % latest
	var why := _swap(names)
	if why != "":
		return why
	var fresh := _update_mods(zip, mods)
	zip.close()
	message = "Groove Mod Loader %s is in." % latest
	if not fresh.is_empty():
		message += " Also newer: %s." % ", ".join(fresh)
	return ""


func _swap(names: PackedStringArray) -> String:
	var dest: String = loader.here
	var cant := "Groove's folder cannot be written to from here. Get the update from the download page."
	var probe := FileAccess.open(dest.path_join("update.tmp"), FileAccess.WRITE)
	if probe == null:
		return cant
	probe.close()
	DirAccess.remove_absolute(dest.path_join("update.tmp"))
	_clear(OLD)
	DirAccess.make_dir_recursive_absolute(OLD)
	var before := DirAccess.get_files_at(dest)
	for f in before:
		if DirAccess.copy_absolute(dest.path_join(f), OLD.path_join(f)) != OK:
			return "Could not keep the files in use aside, so nothing was changed."
	var ok := true
	for f in names:
		ok = ok and DirAccess.copy_absolute(NEW.path_join(f), dest.path_join(f)) == OK
	if ok:
		for f in before:                         # scripts only the older version had
			if f.ends_with(".gd") and not f in names:
				ok = ok and DirAccess.remove_absolute(dest.path_join(f)) == OK
	if not ok:                                   # back to how it was
		for f in names:
			if not f in before:
				DirAccess.remove_absolute(dest.path_join(f))
		for f in before:
			DirAccess.copy_absolute(OLD.path_join(f), dest.path_join(f))
		return cant
	var note := FileAccess.get_file_as_string(dest.path_join("INSTALLED.txt")).split("\n")
	var rest := "\n".join(note.slice(1)) if note.size() > 1 else ""
	var w := FileAccess.open(dest.path_join("INSTALLED.txt"), FileAccess.WRITE)
	if w:
		w.store_string("Groove Mod Loader %s, updated from inside Groove %s.\n%s" % [latest, Time.get_datetime_string_from_system(false, true).left(16), rest])
		w.close()
	return ""


## A newer copy of each example mod that is installed as a zip. Never adds one, and
## never touches a mod that is not in the update. Returns the names it renewed.
func _update_mods(zip: ZIPReader, inside: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for f in inside:
		var bytes := zip.read_file(f)
		var w := FileAccess.open(MOD, FileAccess.WRITE)
		if w == null:
			continue
		w.store_buffer(bytes)
		w.close()
		var z := ZIPReader.new()
		if z.open(MOD) != OK:
			continue
		var d: Variant = _json(z.read_file("settings.json").get_string_from_utf8()) if z.file_exists("settings.json") else null
		z.close()
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var id := str(d.get("id", ""))
		var version := str(d.get("version", ""))
		for m: Dictionary in loader.mods:
			var at := str(m.get("source", ""))
			if id == "" or m.id != id or not at.to_lower().ends_with(".zip") or at != at.get_file():
				continue
			if not _is_version(version) or not _is_version(str(m.version)) or loader._Manifest.compare(version, str(m.version)) <= 0:
				continue
			var t := FileAccess.open(loader.mods_dir.path_join(at), FileAccess.WRITE)
			if t:
				t.store_buffer(bytes)
				t.close()
				out.append("%s %s" % [d.get("name", id), version])
	DirAccess.remove_absolute(MOD)
	return out


func _fresh() -> HTTPRequest:
	if _http:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	add_child(_http)
	return _http


func _now(to: String, why := "") -> void:
	state = to
	message = why
	changed.emit()


## What the text says as JSON, or null (without an error in the log when it is not JSON).
static func _json(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


static func _is_version(v: String) -> bool:
	return RegEx.create_from_string("^[0-9]{1,4}(\\.[0-9]{1,4}){1,3}$").search(v) != null


static func _clear(dir: String) -> void:
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
