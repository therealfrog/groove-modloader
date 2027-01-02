# Tutorial: a VR mod for the Quest 2

This walks through coding a mod that shows the ride inside a Meta Quest 2, so you sit on the bike
and look around by turning your head.

**Read this first: nobody has tried this with a real headset yet.** Every step below was tested as
far as it can be without one: the mod loads, Groove switches its VR part on, and the script's steps
run without mistakes. Whether the picture in the headset looks right is for you to find out. The
last part of this page lists what to check when it does not.

## What you need

- A **Quest 2**, and a PC that can run Groove well. VR draws the ride twice, once for each eye, so
  it needs a much faster PC than the flat game does.
- The **Meta Quest Link** app on the PC (free, from meta.com/quest/setup), and a Link cable or Air Link.
  The Quest works as a PC headset here; Groove runs on the PC, not inside the Quest.
- In the Meta Quest Link app: **Settings > General > "Set Meta Quest Link as active OpenXR runtime"**.
  OpenXR is the standard way games talk to headsets, and Godot (the engine Groove is made with) uses it.
- **Groove Mod Loader 1.10.1 or newer**, and the mod template (`groovemodtemplate.zip`).

## How it will work

1. Your mod's settings say `"openxr": true`. When the player picks the mod, the mod loader tells
   Godot to start OpenXR **the next time Groove starts**. (Godot can only start it while the game opens.)
2. Your script asks Godot "is a headset there?". While the answer is no, Groove is the normal game.
3. When a ride starts with the headset on, your script puts a VR camera into the ride and sends the
   ride's picture to the headset.
4. Every frame, your script keeps that VR camera where the game's own camera is, so you move along
   the trail with the bike. Turning your head is done by Godot.

## Step 1: the mod's folder

Unzip the template and rename the folder, for example to `quest`. You only need these from it:

```
quest/
  settings.json
  load.txt
  CREDITS.txt
  display/
    device.gd
```

You can delete the `bike`, `person` and `splashscreens` folders: this mod has none of those.
In `load.txt`, change `load = no` to `load = yes`.

## Step 2: settings.json

Replace everything in it with this (put your own name in):

```json
{
  "id": "yourname.quest",
  "name": "Quest 2",
  "version": "1.0.0",
  "author": "Your name",
  "description": "Ride in VR with a Quest 2.",
  "loader_version": ">=1.10.1",

  "display": {
    "name": "Quest 2 headset",
    "about": "Shows the ride in the headset",
    "openxr": true
  }
}
```

There is no `"device"` line. A headset is not a game controller, so the script will answer
"is it there?" itself (step 4).

## Step 3: the top of the script

Open `display/device.gd` in a text editor and delete what is in it. The script is **GDScript**.
Lines inside a function start with a **tab**.

Start with this:

```gdscript
extends Node

var xr_interface: XRInterface
var origin: XROrigin3D
var head: XRCamera3D
var game_camera: Camera3D
```

These are four things the script will remember:

- `xr_interface` is Godot's connection to the headset.
- `origin` is the spot in the world where the player is. Godot calls it an XROrigin3D.
- `head` is the VR camera. It goes inside `origin`, and **Godot moves it by itself** when the
  player's head moves.
- `game_camera` is Groove's own camera, so the script can give it back later.

## Step 4: is the headset there?

```gdscript
func plugged_in(view) -> bool:
	if xr_interface == null:
		xr_interface = XRServer.find_interface("OpenXR")
	return xr_interface != null and xr_interface.is_initialized()
```

The mod loader asks this about once a second. `find_interface("OpenXR")` gets Godot's connection,
and `is_initialized()` is true when OpenXR really started with a headset. That only happens while
Groove opens, so **Link has to be on before you start Groove**.

## Step 5: a ride starts

```gdscript
func start(view) -> void:
	game_camera = view.camera
	origin = XROrigin3D.new()
	head = XRCamera3D.new()
	origin.add_child(head)
	game_camera.get_parent().add_child(origin)
	head.near = game_camera.near
	head.far = game_camera.far
	head.attributes = game_camera.attributes
	head.environment = game_camera.environment
	head.current = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	view.viewport.use_xr = true
	view.say("the ride is in the headset")
```

Line by line:

- It makes the `origin` and the `head` camera, puts the head inside the origin, and puts the origin
  into the ride's world, next to the game's camera.
- The four `head.… = game_camera.…` lines copy how far the game's camera sees and how it draws, so
  the headset sees the same world.
- `head.current = true` makes it the camera that is used.
- The vsync line stops the PC's monitor from slowing the headset down. Headsets keep their own time.
- `view.viewport.use_xr = true` is the big one: it sends the ride's picture to the headset.
- `view.say` writes a line in the mod loader's log, so you can see that `start` ran.

## Step 6: every frame

```gdscript
func frame(view, delta: float) -> void:
	var eye: Vector3 = game_camera.global_position
	var ahead: Vector3 = -game_camera.global_transform.basis.z
	ahead.y = 0.0
	origin.global_transform = Transform3D(Basis.looking_at(ahead.normalized(), Vector3.UP), eye)
	origin.global_position = eye - origin.global_transform.basis * head.position
```

The game has just put its own camera where the rider's eyes are. This moves the player there too:

- `eye` is where the game's camera is. `ahead` is the way it points, made flat (`ahead.y = 0.0`)
  so the world never tips over when the trail climbs. A tipping world makes people feel sick in VR.
- The `origin.global_transform` line puts the origin at the eye, facing along the trail.
- The last line shifts the origin so that the player's real head ends up exactly at the game's eye,
  however tall they are and wherever they sit in the room.

## Step 7: the ride ends

```gdscript
func stop(view) -> void:
	if view.viewport != null:
		view.viewport.use_xr = false
	if is_instance_valid(game_camera):
		game_camera.current = true
	if is_instance_valid(origin):
		origin.queue_free()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
```

Everything from `start`, undone: the picture goes back to the monitor, the game's camera is used
again, the VR camera is removed, and vsync is back on.

## Step 8: try it

1. Zip the mod: select `settings.json`, `load.txt`, `CREDITS.txt` and the `display` folder, and zip
   them (or run `make-zip-windows.bat` from the template).
2. Put the zip in Groove's `mods` folder. In Groove, open **Mods** and press **Reload**.
3. Under **Show on**, pick **Quest 2 headset**. It says "Close Groove and start it again to switch VR on".
4. Close Groove. Put the headset on and start **Link**, so you see the Link home room.
5. Start Groove. Under **Show on** it should now say "Device plugged in; starts on the next ride".
6. Start a ride, in first person.

## When it does not work

- **It keeps saying "Waiting for its device"**: OpenXR did not start. Was Link on before Groove
  started? Is Meta Quest Link the active OpenXR runtime (see "What you need")? Start Groove from a
  terminal and read what it prints about OpenXR.
- **"Not working" under Show on**: a mistake in the script. The terminal says which line. The most
  common one is spaces where a tab should be.
- **Black in the headset, or the monitor goes black**: Groove draws the ride into a small picture of
  its own (`view.viewport`) and then shows that on the monitor. Nobody knows yet how that gets along
  with `use_xr`. Things to try: set `view.viewport.size` to what the headset wants
  (`xr_interface.get_render_target_size()`), or the Pixel look against the realistic one.
- **The world is the wrong size, or you sit too high or low**: change the last line of `frame`.
  Leaving out `- origin.global_transform.basis * head.position` puts the floor of your room at the
  rider's eyes instead.
- **It stutters**: VR wants 72 pictures a second or more, for two eyes. Try a simpler scene and
  lower settings in Groove.
- **The buttons and numbers are not in the headset**: right, they are drawn flat on the monitor,
  not in the 3D world. Showing them in VR would be the next thing to code: Godot can put a flat
  picture on a board that floats in the world.

## Rules that apply

- A ride with this mod switched on never counts in a competition, like every mod that brings code.
- Unpicking the mod switches OpenXR off again, from the next start of Groove.
