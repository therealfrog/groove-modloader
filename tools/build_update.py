"""Builds the file the Mods panel's updater reads (modloader/updater.gd):
dist/groovemodupdate.zip, or the path given, with modloader/*.gd and their fingerprint.txt
and mods/<example>.zip for each example mod. Run tools/fingerprint.py first."""
import pathlib, subprocess, sys, zipfile

root = pathlib.Path(__file__).resolve().parent.parent
out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / "dist" / "groovemodupdate.zip"
if subprocess.run([sys.executable, str(root / "tools" / "fingerprint.py"), "--check"]).returncode:
    sys.exit(1)
STAMP = (2026, 1, 1, 0, 0, 0)          # the same bytes for the same files, whenever it is built


def add(z, name, data):
    z.writestr(zipfile.ZipInfo(name, STAMP), data, zipfile.ZIP_DEFLATED)


def mod_zip(folder):
    import io
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        for f in sorted(p for p in folder.rglob("*") if p.is_file()):
            add(z, f.relative_to(folder).as_posix(), f.read_bytes())
    return b.getvalue()


out.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(out, "w") as z:
    for f in sorted((root / "modloader").iterdir()):
        if f.suffix == ".gd" or f.name == "fingerprint.txt":
            add(z, "modloader/" + f.name, f.read_bytes())
    for ex in sorted((root / "examples").iterdir()):
        if (ex / "settings.json").is_file():
            add(z, f"mods/{ex.name}.zip", mod_zip(ex))
print("Built", out, out.stat().st_size, "bytes")
