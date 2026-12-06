# Blender script: make a rigged, animated model light enough for a Groove mod.
#   blender --background --factory-startup --python tools/slim_mount.py -- <in.glb> <out.glb> [report] [tris=N] [tex=N]
# The Windows Store build's launcher drops everything after "--": the arguments
# can instead sit one per line in slim_mount.args beside this script.
#
# It keeps the skeleton, the skin and every animation, and:
#  - drops meshes that are not skinned to the skeleton (stray helpers);
#  - slims each mesh to about tris triangles in all (default 30000);
#  - keeps the source's glTF extras (each animation's move_speed);
#  - keeps only the colour texture, at most tex px (default 1024), as PNG (Godot
#    cannot read Blender 5.3's JPEGs; format=WEBP also works), because the
#    game's cel shading reads no normal, roughness or metal maps;
# "report" prints the meshes, bones (with where they sit) and animations, and stops.
import bpy, sys, os

if "--" in sys.argv:
    args = sys.argv[sys.argv.index("--") + 1:]
else:
    args = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "slim_mount.args"), encoding="utf-8").read().splitlines()
    args = [a.strip() for a in args if a.strip()]
src, out = args[0], args[1]
report = "report" in args
opts = dict(a.split("=", 1) for a in args[2:] if "=" in a)
TARGET_TRIS = int(opts.get("tris", 30000))
TEX_MAX = int(opts.get("tex", 1024))

_log = open(out + ".log", "w", encoding="utf-8")
_print = print
def print(*a):
    _print(*a)
    _log.write(" ".join(str(x) for x in a) + chr(10))
    _log.flush()

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
total = sum(tris(o) for o in meshes)
print("[mount] %d meshes, %d triangles, %d armatures, %d actions" % (len(meshes), total, len(arms), len(bpy.data.actions)))
if report:
    for o in meshes:
        print("[mount] mesh %s %d tris, dims %s, location %s" % (o.name, tris(o), tuple(round(v, 3) for v in o.dimensions), tuple(round(v, 3) for v in o.location)))
    for a in arms:
        print("[mount] armature %s, matrix %s" % (a.name, [tuple(round(v, 3) for v in r) for r in a.matrix_world]))
        for b in a.data.bones:
            h = a.matrix_world @ b.head_local
            t = a.matrix_world @ b.tail_local
            print("[mount]   bone %-28s head %s tail %s parent %s" % (b.name, tuple(round(v, 3) for v in h), tuple(round(v, 3) for v in t), b.parent.name if b.parent else "-"))
    for act in bpy.data.actions:
        print("[mount] action %s frames %s" % (act.name, tuple(act.frame_range)))
    for img in bpy.data.images:
        print("[mount] image %s %s" % (img.name, tuple(img.size)))
    sys.exit(0)

# Meshes not skinned to the skeleton (stray helpers such as a bounding sphere) go.
for o in list(meshes):
    if not any(m.type == "ARMATURE" for m in o.modifiers):
        print("[mount] dropped unskinned mesh", o.name)
        meshes.remove(o)
        bpy.data.objects.remove(o, do_unlink=True)
total = sum(tris(o) for o in meshes)

# Slim: a decimate run before the armature, so the skin weights carry over.
ratio = min(1.0, TARGET_TRIS / max(total, 1))
for o in meshes:
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("slim", "DECIMATE")
    m.ratio = ratio
    m.use_collapse_triangulate = True
    while o.modifiers.find("slim") > 0:
        bpy.ops.object.modifier_move_up(modifier="slim")
    bpy.ops.object.modifier_apply(modifier="slim")
print("[mount] slimmed by %.3f to %d triangles" % (ratio, sum(tris(o) for o in meshes)))

# Colour texture only, and smaller.
for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    for node in mat.node_tree.nodes:
        if node.type == "BSDF_PRINCIPLED":
            for sock in ("Normal", "Metallic", "Roughness"):
                for link in list(node.inputs[sock].links):
                    mat.node_tree.links.remove(link)
    changed = True
    while changed:
        changed = False
        for node in list(mat.node_tree.nodes):
            if node.type in ("TEX_IMAGE", "NORMAL_MAP", "SEPARATE_COLOR", "SEPRGB") and not any(o.links for o in node.outputs):
                mat.node_tree.nodes.remove(node)
                changed = True
for img in bpy.data.images:
    w, h = img.size
    if max(w, h) > TEX_MAX:
        k = TEX_MAX / max(w, h)
        img.scale(max(1, int(w * k)), max(1, int(h * k)))
    # Re-encode from the pixels: the scaled picture is stored as a fresh PNG or
    # JPEG (a scaled Tripo JPEG otherwise comes out as bytes Godot cannot read).
    img.file_format = "WEBP" if opts.get("format", "PNG") == "WEBP" else "PNG"
    img.pack()
for img in list(bpy.data.images):
    if img.users == 0:
        bpy.data.images.remove(img)
print("[mount] %d textures kept" % len(bpy.data.images))

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=True,
                          export_image_format="WEBP" if opts.get("format", "PNG") == "WEBP" else "AUTO")

# Blender drops the source's glTF extras (such as each animation's move_speed,
# which the mod loader reads); copy them back into the new file by name.
import json, struct
def read_glb(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[20 + n:]
def write_glb(path, j, rest):
    t = json.dumps(j, separators=(",", ":")).encode("utf-8")
    t += b" " * (-len(t) % 4)
    body = struct.pack("<II", len(t), 0x4E4F534A) + t + rest
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 12 + len(body)) + body)
if src.lower().endswith(".glb"):
    sj, _ = read_glb(src)
    oj, rest = read_glb(out)
    kept = 0
    if "extras" in sj.get("asset", {}):
        oj["asset"]["extras"] = sj["asset"]["extras"]
    by_name = {a.get("name"): a.get("extras") for a in sj.get("animations", []) if a.get("extras")}
    for a in oj.get("animations", []):
        if a.get("name") in by_name:
            a["extras"] = by_name[a["name"]]
            kept += 1
    write_glb(out, oj, rest)
    print("[mount] kept the extras of %d animations" % kept)
print("[mount] wrote", out, os.path.getsize(out), "bytes")
