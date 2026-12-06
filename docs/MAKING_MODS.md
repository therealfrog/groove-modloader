# Making a Groove mod

A mod is one **.zip file** in Groove's `mods` folder. It has to be a zip: loose folders
are not read.

```
mods/
  my-horse.zip
    mod.json      the settings file: what the mod is, the speeds, everything the rider needs
    horse.glb     the model (glTF binary; .gltf works too)
    CREDITS.txt   who made what (recommended)
```

`mod.json` may sit at the top of the zip or inside one folder in it. To share a mod,
zip those files and send the zip; people drop it in their mods folder and press Reload.

## Directions and units

All positions are in metres, in **rider space**: the point on the ground under the
middle of the bike, with

- **+Z forward** (where the bike goes),
- **+Y up**,
- **+X the rider's left**.

The game's own bike, for comparison: saddle at `[0, 1.0, -0.14]`, handlebar grips at
`[±0.27, 1.05, 0.47]`, cranks at `[0, 0.34, 0]`, wheels 0.36 m in radius 1.17 m apart.
Speeds are in km/h. Angles are in degrees.

## mod.json

```json
{
  "id": "yourname.horse",
  "name": "Horse",
  "version": "1.0.0",
  "author": "Your name",
  "description": "One or two sentences for the Mods panel.",
  "loader_version": ">=1.0.0",
  "bikes": [ { ...one bike, see below... } ]
}
```

| Field | Needed | What it is |
|---|---|---|
| `id` | yes | Unique id: lower-case letters, digits, `.` `_` `-`. Put your name first. |
| `name`, `version`, `author`, `description` | no | Shown in the Mods panel. |
| `loader_version` | no | The loader versions this mod works with, like `>=1.0.0`. |
| `bikes` | yes | One or more bikes (a mod can add several). |

### A bike

| Field | Default | What it is |
|---|---|---|
| `id` | needed | Unique inside the mod. |
| `name` | the id | Shown in the bike picker. |
| `kind` | `"bike"` | `"bike"`: wheels and pedals. `"mount"`: anything that walks (horse, dragon, robot). |
| `model` | needed | The `.glb`/`.gltf` file, inside the mod zip. |
| `scenes` | `"all"` | `"all"`, `"not_snow"` (the game's fat bike stays in the snow) or `"snow"`. |
| `transform.scale` | `1` | A number, or `[x, y, z]`. |
| `transform.rotation_degrees` | `[0,0,0]` | Turn the model so its front faces +Z. A model facing +X needs `[0, -90, 0]`. |
| `transform.offset` | `[0,0,0]` | Move it so the wheels or hooves touch the ground at y = 0. |
| `cel_shade` | `true` | Draw it with the game's cartoon shading (uses the model's colour texture). |
| `light` | the game's | Where the bar light sits (`[x, y, z]`). |
| `rider` | | Everything the rider needs, below. |
| `wheels.nodes` | `["WheelFront", "WheelRear"]` | Names of the wheel nodes in the model. Each spins about its own X axis, so put each wheel's origin at its hub. |
| `wheels.radius` | `0.34` | Wheel radius in metres (sets how fast they turn). |
| `animations` | none | The model's animations and the speeds they play at, below. |
| `idle_animation` | none | Played while standing still. Without one the last animation slows to a stop. |
| `stop_below_kmh` | `0.8` | Below this speed counts as standing still. |

### The rider

| Field | Default | What it is |
|---|---|---|
| `seat` | `[0, 1.0, -0.14]` | Where the rider's hips sit. |
| `lean_degrees` | `43` | How far the body leans forward (0 = upright, 43 = the game's road bike). |
| `hand_left`, `hand_right` | the game's grips | Where the hands hold on (grips, reins). |
| `pedalling` | `true` for bikes | Feet go round on pedals. `false`: feet stay on `foot_left`/`foot_right`. |
| `crank_center` | `[0, 0.34, 0]` | Bikes: the middle of the cranks. The pedals turn around it. |
| `game_cranks` | `true` | Bikes: show the game's turning cranks and pedals at `crank_center`. |
| `foot_left`, `foot_right` | | Mounts: where the feet rest (stirrups). |
| `follow_bone` | none | A bone of the model's skeleton (its back, under the saddle). The rider moves with it, so they bounce with a gallop. Blender's `a::b` names work. |
| `bounce` | `0` | Without a follow bone: how many metres the rider bobs with each step. |
| `visible` | `true` | `false` hides the rider (for a bike that has its own rider in the model). |

### Animations by speed

```json
"animations": [
  { "name": "Walk",   "from_kmh": 0, "move_speed": 0.1692 },
  { "name": "Gallop", "from_kmh": 6, "move_speed": 0.649 }
]
```

Instead of `normal_kmh` you can give the animation's own **`move_speed`**: how many
model units the model travels per second when the animation plays at normal speed, so
its feet do not slide (the Horse uses `"move_speed": 0.1692` for Walk). The loader turns
it into km/h with the model's scale. Without either, it reads `move_speed` from the
model file's glTF extras on that animation, if there is one.

The loader plays the animation with the highest `from_kmh` at or below the current speed,
blending between them. At `normal_kmh` the animation plays at its own pace; faster riding
plays it faster, slower riding slower, so hooves keep up with the ground. Animations loop.
The names are the model's animation names (any upper/lower case).

## Making the model

- Any `.glb` with the front along an axis you can turn with `rotation_degrees`.
- Keep it light: about 30,000 triangles and one colour texture of 1024 px. The game shades
  everything itself, so normal, roughness and metal maps are not needed.
- [tools/slim_mount.py](../tools/slim_mount.py) does all that in Blender for a rigged,
  animated model (it keeps the skeleton and every animation):

  ```
  blender --background --factory-startup --python tools/slim_mount.py -- in.glb out.glb
  blender --background --factory-startup --python tools/slim_mount.py -- in.glb out.glb report
  ```

  `report` lists the bones (with where they sit) and animations, to fill in `mod.json`.

## Checking a mod

Open the Mods panel. A broken mod shows its problems in red (it is not loaded) and small
mistakes in yellow (it loads with a default). The full log is `mod_loader.log` in Groove's
user-data folder (`%APPDATA%\Groove` on Windows, `~/Library/Application Support/Groove`
on a Mac, `~/.local/share/Groove` on Linux).
