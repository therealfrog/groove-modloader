"""Writes the loader's fingerprint: modloader/fingerprint.txt and this version's line in fingerprints.json.
Run it last before a release (any change to modloader/ changes it). With --check it only looks.
The same sum as modloader/competition.gd and for-the-game/competition_check.gd."""
import hashlib, json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
loader = root / "modloader"
sha = lambda b: hashlib.sha256(b).hexdigest()
names = sorted(f.relative_to(loader).as_posix() for f in loader.rglob("*") if f.is_file())
names = [n for n in names if n not in ("fingerprint.txt", "INSTALLED.txt", ".gdignore")]
now = sha("".join(f"{sha((loader / n).read_bytes().replace(bytes([13, 10]), bytes([10])))} {n}\n" for n in names).encode())
version = re.search(r'const VERSION := "([^"]+)"', (loader / "mod_loader.gd").read_text(encoding="utf-8")).group(1)
listed = root / "fingerprints.json"
known = json.loads(listed.read_text()) if listed.exists() else {}
if "--check" in sys.argv:
    ok = known.get(version) == now == (loader / "fingerprint.txt").read_text().strip()
    print(version, now, "ok" if ok else "OUT OF DATE: run tools/fingerprint.py")
    sys.exit(not ok)
(loader / "fingerprint.txt").write_text(now + "\n", newline="\n")
known[version] = now
listed.write_text(json.dumps(known, indent=2) + "\n", newline="\n")
print(version, now)
