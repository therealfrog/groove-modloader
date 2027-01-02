# Making a Groove mod

In a hurry? The [template](../template) folder (the groovemodtemplate.zip download on the
Releases page) is a mod with most of this filled in, with a plain how-to text file.

A mod is one **.zip file** in Groove's `mods` folder. It has to be a zip: loose folders
are not read. A mod can bring a **bike** (anything to ride, animals too), a **person** (someone
to be) and **splash screens** (the pictures shown while the game opens and while a level loads):
any one of them, or all three. Each has its own folder, and `settings.json` sits beside them.
It can also bring **controls**, another device that drives the bike; those are only in `settings.json`:

```
mods/
  my-horse.zip
    settings.json        what the mod is, the speeds, everything the rider needs
    load.txt             optional switch: load = yes / load = no
    CREDITS.txt          who made what (recommended)
    bike/                something to ride: one 3D model (.glb or .gltf)
      horse.glb
      trails/              the print it leaves: one picture (.svg or .png)
        hoofprint.svg
    person/              someone to be: one 3D model with a skeleton
      robot.glb
    splashscreens/       two pictures
      opening.png          while the game opens
      loading.png          while a level loads
```

A folder with nothing in it is skipped, so leave out what you do not use or keep it empty. A mod
with nothing at all in it is an error.

Optional: a `load.txt` beside `settings.json` with the line `load = no` keeps the mod from
loading while you build it (`load = yes`, or no file, loads it). A mod that should load but has
mistakes is not loaded: the Mods panel opens by itself and lists what to fix.

`settings.json` may sit at the top of the zip or inside one folder in it. File names in
it start from where `settings.json` is, like `"bike/horse.glb"`. To share a mod, zip
those files and send the zip; people drop it in their mods folder and press Reload.
(`mod.json`, the settings file's first name, still works.)

## Directions and units

All positions are in metres, in **rider space**: the point on the ground under the
middle of the bike, with

- **+Z forward** (where the bike goes),
- **+Y up**,
- **+X the rider's left**.

The game's own bike, for comparison: saddle at `[0, 1.0, -0.14]`, handlebar grips at
`[±0.27, 1.05, 0.47]`, cranks at `[0, 0.34, 0]`, wheels 0.36 m in radius 1.17 m apart.
Speeds are in km/h. Angles are in degrees.

## settings.json

```json
{
  "id": "yourname.horse",
  "name": "Horse",
  "version": "1.0.0",
  "author": "Your name",
  "description": "One or two sentences for the Mods panel.",
  "loader_version": ">=1.6.0",
  "bike": { ...something to ride, see below... },
  "car": { ...something to drive, see below... },
  "person": { ...someone to be, see below... },
  "controls": { ...another way to drive, see below... }
}
```

| Field | Needed | What it is |
|---|---|---|
| `id` | yes | Unique id: lower-case letters, digits, `.` `_` `-`. Put your name first. |
| `name`, `version`, `author`, `description` | no | Shown in the Mods panel. |
| `loader_version` | no | The loader versions this mod works with, like `>=1.0.0`. |
| `bike` | to ride something | How the model in the `bike` folder looks, moves and seats its rider. |
| `car` | to drive something | Like `bike`, for the model in the `car` folder: wheels spin, but the rider sits and steers instead of pedalling. |
| `person` | no | Settings for the model in the `person` folder, if it needs any. |
| `controls` | no | Keys, buttons, pedals or a wheel that drive the bike. |

Splash screens need nothing here.

### The bike (or animal)

| Field | Default | What it is |
|---|---|---|
| `kind` | `"bike"` | `"bike"`: wheels and pedals. `"car"`: wheels, but the rider sits and steers (no pedalling). `"mount"`: anything that walks (horse, dragon). |
| `name` | the mod's name | Shown where you pick it. |
| `id` | `"bike"` | Its own short id. Do not change it later, or people have to pick it again. |
| `model` | the first `.glb` or `.gltf` in `bike/` | Only if there are several: which one, like `"bike/horse.glb"`. |
| `scenes` | `"all"` | `"all"`, `"not_snow"` (the game's fat bike stays in the snow) or `"snow"`. |
| `transform.scale` | `1` | A number, or `[x, y, z]`. |
| `transform.rotation_degrees` | `[0,0,0]` | Turn the model so its front faces +Z. A model facing +X needs `[0, -90, 0]`. |
| `transform.offset` | `[0,0,0]` | Move it so the wheels or hooves touch the ground at y = 0. |
| `cel_shade` | `true` | Draw it with the game's cartoon shading (uses the model's colour texture). |
| `light` | the game's | Where the bar light sits (`[x, y, z]`). |
| `rider` | | Everything the rider needs, below. |
| `wheels.nodes` | `["WheelFront", "WheelRear"]` (a car finds its own) | Names of the wheel nodes in the model. Each spins about its own X axis, so put each wheel's origin at its hub. A `car` with no list spins every node whose name has "wheel", "tyre" or "tire" (but not "steer"). |
| `wheels.radius` | `0.34` | Wheel radius in metres (sets how fast they turn). |
| `animations` | none | The model's animations and the speeds they play at, below. |
| `idle_animation` | none | Played while standing still. Without one the last animation slows to a stop. |
| `stop_below_kmh` | `0.8` | Below this speed counts as standing still. |
| `trail` | automatic | The trail it leaves, below. |

### A car

A car is a `bike` with `"kind": "car"`. Its wheels spin as you go, but the rider sits up and
steers instead of pedalling. Drop the `.glb` in a `car/` folder and that is usually all:

```
car/
  car.glb
```

Groove spins every node named "wheel", "tyre" or "tire" (a node with "steer" in its name is
left alone, so a steering wheel does not roll); to choose them yourself, use `wheels.nodes`.
The rider sits upright with hands together on a wheel and feet forward — set `rider.seat`,
`rider.hand_left/right` and `rider.foot_left/right` (below) to fit your model. A car takes the
same fields as a bike; it just starts with `lean_degrees` at `0` and no pedalling. To add a
steering wheel you really turn, see **Controls** below — it works on a car too.

### A person

Someone to *be*, rather than something to ride: an alien, a robot, a knight, you. They are
listed beside Man and Woman under **Body** in Groove's Character screen and ride any bike
(or mount). Any `.glb` or `.gltf` with a skeleton (rigged) works, dressed as it comes:

```
person/
  robot.glb
```

That is usually all: nothing has to be written in `settings.json`. The game finds the bones by their names, turns the model to face
forward, sizes it so its legs fit the bikes, and poses it; its own animations are not used.
Bone names from Mixamo, Unreal, Blender's Rigify, VRM and Character Creator are known.

If something needs changing, add a `"person"` part:

| Field | Default | What it is |
|---|---|---|
| `id`, `name`, `model` | `"person"`, the mod's name, the model in `person/` | As for the bike. |
| `size` | `1` | Bigger or smaller than the size that fits the bikes (0.3 to 1.5). Far from 1, feet or hands may not reach. |
| `turn_degrees` | `0` | Turns the model, if it faces the wrong way after all. |
| `bones` | found by name | Only for bones the Mods panel says it could not find: the game's name, then your model's, like `{ "head": "MyHeadBone" }`. |

The bones it needs (`_l` left, `_r` right): `pelvis`, `head`, `upperarm_l`, `lowerarm_l`,
`hand_l`, `thigh_l`, `calf_l`, `foot_l`, and the same with `_r`. Fingers (`index_01_l` to
`pinky_03_r`, `thumb_01_l`…) are optional: with them the hands close around the grips.

- Arms and legs about as long as a real person's work best. Very short legs do not reach the pedals.
- A T-pose or A-pose is right. Free models without a skeleton can get one at mixamo.com.
- Only share models you are allowed to share, and say whose they are in `CREDITS.txt`.
- In multiplayer, riders without your mod see the ordinary rider you made in the Character screen.
- Full example: [examples/robot](../examples/robot).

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
  { "name": "Gallop", "from_kmh": 10, "move_speed": 0.649 }
]
```

Instead of `normal_kmh` you can give the animation's own **`move_speed`**: how many
model units the model travels per second when the animation plays at normal speed, so
its feet do not slide (the Horse uses `"move_speed": 0.1692` for Walk). The loader turns
it into km/h with the model's scale. Without either, it reads `move_speed` from the
model file's glTF extras on that animation, if there is one.

The loader plays the animation with the highest `from_kmh` at or below the current speed,
blending between them (one that is playing is kept until the speed is 15% under its `from_kmh`,
so they do not flip back and forth). Steep climbs are slow, often 5 to 9 km/h: a fast animation
that starts below that plays in slow motion there. At `normal_kmh` the animation plays at its own pace; faster riding
plays it faster, slower riding slower, so hooves keep up with the ground. Animations loop.
The names are the model's animation names (any upper/lower case).

### Trails

A trail is one picture stamped flat on the ground again and again: a hoofprint, a paw, a
tyre tread. **It works by itself:** put one `.svg` (or `.png`) in the mod's
`bike/trails` folder and the loader

- stamps it where each foot comes down (mounts) or every half metre under the rear wheel (bikes),
- finds the feet from the model (its lowest end bones: a horse's four hooves),
- puffs dust (or snow) at each stamp, where and when it appears,
- hides the game's own tyre line and tyre dust.

Draw the picture seen from above, with its **top pointing the way the bike goes**, and
draw it bold: the game shows chunky pixels, and thin lines vanish a few metres away.

Only if you want something different, add a `"trail"` part inside `"bike"` in `settings.json`:

```json
"trail": {
  "image": "bike/trails/hoofprint.svg",
  "size": [0.2, 0.2],
  "placement": "footfall",
  "feet": [ { "bone": "tripo::0_Left_Limb_2", "offset": [0, 0, 0.05] } ],
  "dust": "feet"
}
```

| Field | Default | What it is |
|---|---|---|
| `image` | the first picture in `bike/trails/` | Which picture to stamp. |
| `size` | `[0.2, 0.2]` | Width and length of one stamp, in metres. |
| `placement` | `footfall` for mounts, `distance` for bikes | `footfall`: one stamp each time a foot comes down. `distance`: one every `every_m` metres. |
| `feet` | found from the model | For `footfall`: the bone of each foot, and an `offset` (rider space) from the bone to where the print goes. For `distance`: just `offset`s, the spots under the bike that leave stamps (default: under the rear wheel). |
| `every_m` | `0.5` | For `distance`: metres between stamps. |
| `rotation_degrees` | `0` | Turns the picture, if its top does not point forward. |
| `max_marks` | `80` | How many stamps stay on the ground; the oldest fade out. |
| `opacity` | `0.85` | How solid the stamps are (0 to 1). |
| `dust` | `feet` | `feet`: a puff at each stamp. `game`: the game's own stream behind the rear wheel. `none`. |
| `hide_game_trail` | `true` | Hides the game's own tyre line. |

## Splash screens

Two pictures in the mod's `splashscreens` folder, found by name:

| File | Shown |
|---|---|
| `opening.png` | While the game opens, in place of Groove's own opening picture. |
| `loading.png` | While a level loads (and going back to the menu), with "Loading" and a spinning ring near the bottom. |

- `.png`, `.jpg`, `.jpeg` and `.webp` all work.
- **Both are needed.** A mod with only one of them is not loaded, and the Mods panel says which
  is missing. They may be the same picture saved twice.
- 16:9 is best (1920 x 1080). Each picture is scaled to cover the whole window, so the edges can
  be cut off on other screen shapes; keep the important part in the middle, and keep the bottom
  middle of `loading.png` calm for the ring.
- Nothing to write in `settings.json`. Only if the pictures have other names or places:
  `"splashscreens": { "opening": "pictures/a.png", "loading": "pictures/b.png" }`.

The player picks a mod's splash screens in the Mods panel under **Splash screens** (*The game's own* goes back
to Groove's picture; on an older Groove it says *Plain*, dark blue with no picture). The opening picture is used from the next start of the game, because
the game reads it before any mod is loaded. A mod with only splash screens needs just `id`,
`name` and `author` in its `settings.json`; see [examples/night-ride-splash](../examples/night-ride-splash).

## Controls

Another device that drives the bike: keys, a wheel, a gamepad. The player picks it in the Mods panel
under *Ride with*. The loader comes with one such mod, for any **steering wheel with pedals**:
[examples/steering-wheel](../examples/steering-wheel). It has `"setup": true`, which asks the player
to turn and press things. Or write the inputs yourself:

```json
"controls": {
  "name": "My racing wheel",
  "about": "Pedals and paddles",
  "device": "G29",
  "steer_left": "axis 0 from 0 to -0.5",
  "steer_right": "axis 0 from 0 to 0.5",
  "gas": ["axis 2 from 1 to -1", "key W"],
  "brake": "axis 3 from 1 to -1",
  "pause": "button 9",
  "skip": "button 5",
  "talk": "button 4",
  "max_watts": 200
}
```

| Field | Default | What it is |
|---|---|---|
| `steer_left`, `steer_right`, `gas`, `brake`, `pause`, `skip` | empty | What does it: one input or a `[ ... ]` list. There must be a `gas`, or both steers. |
| `talk` | empty | A button to **hold while talking** to other riders: push to talk, for a Groove that has voice chat (set Voice chat to Push to talk in Groove's Settings). It does the same as holding B. A key works too, but only during a ride. |
| `name`, `about` | the mod's name | Shown in the Mods panel. |
| `device` | `""` | Part of the device's name (any case) when only that one counts; `""` for any. |
| `setup` | `false` | `true`: the player sets it up in the Mods panel, and the actions stay empty. |
| `max_watts` | `200` | Watts with the gas all the way down, 50 to 200. **200 is a hard limit: a mod that asks for more does not load.** |

An input is `"key W"`, `"button 5"`, `"axis 2"` (0 let go, 1 all the way) or
`"axis 2 from 1 to -1"` (the value let go, then all the way). Every make of wheel counts
differently: run **Set up wheel** in the Mods panel once (it comes with the Steering Wheel mod), and
the *Steering wheel* card shows the numbers of yours.

How they behave:

- **Without a smart trainer** the gas gives the watts, and Home's big button starts the ride. The
  gas also starts the clock. It is no exercise, so do not share those rides as workouts.
- **With a smart trainer connected** you pedal; the controls only steer and brake.
- The handlebars, front wheel and hands of the game's own bikes turn with the steering. A mod's bike does not.
- How far the steering is turned is how far over the bike rides: half way right stays half way right, and straight is the middle. It glides there.
- Steering moves the bike across the trail, about 1.2 m to either side (less on a narrow mountain
  path). The trail's own bends are followed by themselves.
- While a mod with `controls` is switched on, the rider cannot take part in competitions
  ([COMPETITIONS.md](COMPETITIONS.md)).
- Keys the controls use do nothing else during a ride (S and D are Skip and Devices in Groove).
- **On a server** everything works the same. Riders who have the mod loader (1.6.0 or newer) see
  each other steer; everyone else sees a normal rider in the lane. The server needs nothing: the
  steering travels in the last digits of the distance, which changes it by 4 mm at most.

## Display devices (you write code)

This part is different from all the others: **you write a script**. It is for showing Groove **on
another device** than the normal screen. Normally the ride is drawn flat on the monitor; your
script gets the ride's picture onto something else, in the way that device needs it:

- a headset you wear, where turning your head looks around
- a 3D TV, 3D monitor or 3D glasses (they want one picture for each eye)
- a second monitor, a projector or a TV next to the first screen
- three screens side by side, or one very wide curved one
- a phone or tablet used as a screen

The game stays the same game. The script is about where it is shown, and what that device needs:
its own picture, two pictures, a picture that follows the player's head. There is no example mod, and this page gives the pieces and some hints, not
finished code: working it out for your device is the job.

### The language

The script is in **GDScript**, the language Groove itself is written in. It comes with
[Godot](https://godotengine.org), the free engine Groove is made with, and it looks a lot like Python.
Script files end in `.gd` and are plain text. Any text editor works; the Godot editor colours the
code and points at mistakes. To learn it: [GDScript basics](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html).
Lines inside a function start with a tab, not spaces.

### The two pieces

**1. The script**, in the mod's `display` folder. The [template](../template) has one to start
from, `display/device.gd`, with these functions, empty:

| Function | When the mod loader calls it |
|---|---|
| `start(view)` | A ride begins with the device plugged in, or it is plugged in during a ride. Get things ready. |
| `frame(view, delta)` | Every frame after that. The game has just set the camera up; keep the device's picture right (for a worn one, this is where the view follows the head). `delta` is the seconds since the last frame. **You must have this one.** |
| `stop(view)` | The ride ends, or the device is pulled out. Remove what you made. The game's own camera comes back by itself. |
| `plugged_in(view) -> bool` | Only if you write it: asked about once a second, "is your device there?". For a device that is not a game controller. |

**2. The settings**, in settings.json:

```json
"display": {
  "name": "My device",
  "about": "What it does, in a few words",
  "device": "part of its name"
}
```

| Setting | What it does |
|---|---|
| `device` | Part of the device's name, as the Mods panel lists it after "Plugged in:" under *Show on*. The script only runs while a device with that in its name is plugged in. Capitals do not matter. |
| `script` | Which script, like `"display/my_screen.gd"`. Without it: the first `.gd` in the `display` folder. |
| `name`, `about` | What the Mods panel shows. Without them: the mod's own name and description. |
| `openxr` | `true` for a VR headset: Godot starts its VR part (OpenXR) with the game, from the next start after the player picks the mod. Godot can only start it then. |

A mod needs `device` or a `plugged_in` function. With neither, the loader takes the `display` folder
as not used (that is how the template starts out).

### What `view` gives you

Every function is handed `view`. What you change in `frame` lasts one frame, because the game sets
the camera up again every frame. So say what you want every frame; do not add to last frame's answer.

| | |
|---|---|
| `view.look(right, up, tilt)` | Turn the view: degrees to the right, up, and tilted. `look(0, 0)` is straight ahead. |
| `view.move(right, up, back)` | Move the eye, in metres. |
| `view.zoom(degrees)` | How wide the view is (the game's own is about 56). |
| `view.axis(n)` | Axis `n` of your device, from -1 to 1. |
| `view.button(n)` | Is button `n` of your device held down? |
| `view.devices()` | The names of everything plugged in that Godot sees as a game controller. |
| `view.find_device("text")` | The number Godot gave that device, or -1 when it is not plugged in. |
| `view.first_person()` | `true` when looking through the rider's eyes. |
| `view.speed()` | How fast the bike goes, in metres a second. |
| `view.say("text")` | Write a line in the mod loader's log. |
| `view.camera` | The game's [Camera3D](https://docs.godotengine.org/en/stable/classes/class_camera3d.html) itself. |
| `view.viewport` | The [SubViewport](https://docs.godotengine.org/en/stable/classes/class_subviewport.html) the ride is drawn into. Its `get_texture()` is the ride's picture, to show anywhere. |
| `view.scene` | The ride: a Control on the screen. What you add to it is drawn over the ride's picture and under the game's buttons and numbers. |
| `view.rider` | The rider and bike. |
| `view.folder` | Your mod's folder, to load your other files from. |

`axis` and `button` read the device named in `"device"`; give a name as a second thing
(`view.axis(0, "pedals")`) to read another one.

The script can start with `extends RefCounted`, or `extends Node` if it wants Godot to call its own
`_process` or `_input`.

### Hints, by kind of device

First work out two things about your device: **how a picture gets onto it**, and **whether it
sends anything back** (a worn one says which way the head is turned).

- **Another screen** (a second monitor, a projector, a TV): to the computer it is one more screen.
  Godot's [DisplayServer](https://docs.godotengine.org/en/stable/classes/class_displayserver.html)
  says how many there are, and a [Window](https://docs.godotengine.org/en/stable/classes/class_window.html)
  can be put on any of them. The ride's picture can be shown in it. `plugged_in` can answer
  whether that screen is there.
- **A 3D screen or 3D glasses**: they want two pictures, one for each eye, usually side by side.
  The game draws into one SubViewport. A script can make a second one that shows the same world
  (`world_3d`), with its own Camera3D that copies the game's camera each frame and sits an eye's
  width to one side, and put both pictures on the screen by adding to `view.scene`.
- **Several screens around you**: the same idea with more cameras, each turned to face its screen.
- **A worn device that knows where the head points**: turn what it sends into degrees and give
  them to `view.look` each frame. To find out what it sends, write every axis to the log with
  `view.say`, move it, and read the log. If the Mods panel lists the device, `view.axis` and
  `view.button` read it. If it talks over the network instead, Godot has
  [PacketPeerUDP](https://docs.godotengine.org/en/stable/classes/class_packetpeerudp.html): open
  it in `start`, read in `frame`, close in `stop`, and let `plugged_in` answer whether anything
  arrived lately.
- **VR headsets**: Godot does these through [OpenXR](https://docs.godotengine.org/en/stable/tutorials/xr/index.html).
  `"openxr": true` in the settings switches it on, and Godot's page says what a script needs from
  there: an XRInterface, an XROrigin3D and an XRCamera3D. Nobody has tried it with a real headset yet.

Drawing the ride more than once costs speed.

### Good to know

- **The player has to say yes.** A display mod runs only once it is picked under *Show on* in the
  Mods panel, which warns that it is code. If the script changes later (a new version of the
  mod), it has to be picked again.
- **A mistake in the script** shows under *Show on* as "Not working". The line it is on is in the
  game's own log (start Groove from a terminal to see it).
- **No competitions.** A ride with a display mod switched on never counts in one, picked or not,
  because it brings code ([COMPETITIONS.md](COMPETITIONS.md)).
- Other riders on a server do not see what your display does.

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

  `report` lists the bones (with where they sit) and animations, to fill in `settings.json`.

## Checking a mod

Open the Mods panel. A broken mod shows its problems in red (it is not loaded) and small
mistakes in yellow (it loads with a default). The full log is `mod_loader.log` in Groove's
user-data folder (`%APPDATA%\Groove` on Windows, `~/Library/Application Support/Groove`
on a Mac, `~/.local/share/Groove` on Linux).

## Several in one mod, and older mods

A mod can also list any number of things to ride and people, instead of (or as well as) the
`"bike"` and `"person"` parts. Here every one needs its own `id`, `name`, `kind` and `model`,
and a person has `"kind": "person"`:

```json
"characters": [
  { "id": "black", "name": "Black horse", "kind": "mount", "model": "bike/black.glb" },
  { "id": "white", "name": "White horse", "kind": "mount", "model": "bike/white.glb" }
]
```

They take the same fields as above. This is how mods were written before 1.5.0, and those still
work as they are, with their files in `characters/models/` and `characters/trails/`, or in
`models/` and `trails/` (1.1 and 1.2, where the list was called `"bikes"`).
