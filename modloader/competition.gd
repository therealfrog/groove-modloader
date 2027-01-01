extends RefCounted
## May a ride with these mods count in a competition? Not while a mod is on that
## rides the bike with something else than a trainer or brings code of its own, and not when the loader's
## files are not the released ones, this one included.
##
## Someone who changes the loader can change this answer too, so a game must not
## take it on trust: it first checks these files itself (docs/COMPETITIONS.md).

const OFFICIAL := "fingerprint.txt"          ## the released files' fingerprint (tools/fingerprint.py)
const NOT_COUNTED := [OFFICIAL, "INSTALLED.txt", ".gdignore"]     ## that one, and what the installers write


## Why not, a sentence each; empty when it may.
static func reasons(loader: Node) -> PackedStringArray:
	var out := PackedStringArray()
	var now := fingerprint(loader.here)
	if now == "" or now != FileAccess.get_file_as_string(loader.here.path_join(OFFICIAL)).strip_edges():
		out.append("The mod loader's files are not the released ones. Install it again to fix that.")
	for m: Dictionary in loader.mods:
		if m.enabled and not m.get("hold", false) and m.errors.is_empty() and not m.controls.is_empty():
			out.append("%s is on. It can ride the bike without a trainer." % m.name)
		if m.enabled and not m.get("hold", false) and m.errors.is_empty() and not m.get("display", {}).is_empty():
			out.append("%s is on. It brings code of its own." % m.name)
	return out


## One SHA-256 for every file in a folder: their names, and what is in them
## (line endings aside). A file changed, added or taken out changes it. "" when one cannot be read.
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
