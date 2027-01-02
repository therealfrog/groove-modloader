# Changelog

## 1.11.0 (2027-01-02)
- **Push to talk on a wheel.** Groove is getting voice chat (hold B to talk). A "controls" mod can
  now name a `talk` button that does the same, so your hands stay on the wheel. The Steering
  Wheel's setup asks for it as a fifth step; skip it if you don't use voice chat. On a Groove
  without voice chat it does nothing.

## 1.10.2 (2027-01-01)
- **Hoofprints on steep real-map climbs.** On a route from a map the game lays the trail a few
  centimetres over the ground, and stamps were laid under it. They are now laid over it, as high as
  the game's own tyre track.
- **The Horse walks up steep hills** (Horse 1.3.1). It galloped from 6 km/h, so on a long climb it
  did a slow-motion gallop with its front hooves in the air and left a print only now and then. It
  now walks up to 10 km/h.
- A gait that is playing is kept until the speed is well under where it starts, so a speed that
  hovers there does not flip between walk and gallop.
- Ready for the game's first person that shows your own body: a mod's ride and a mod's person show
  there too, seen from the rider's eyes (needs a Groove with that view).

## 1.10.1 (2027-01-01)
- **VR headsets can be tried.** A display mod can say `"openxr": true`: when the player picks it,
  the mod loader has Godot start its VR part (OpenXR) from the next start of the game, and switches
  it off again when the mod is unpicked. Without a headset the game is the normal game.
- Not tried with a real headset yet.

## 1.10.0 (2027-01-01)
- **Display devices, for mod makers who code.** A mod can bring a script (in GDScript) in a `display`
  folder that shows Groove on another device than the normal screen: a headset, a 3D TV, a second
  screen, a projector. The mod loader calls it every frame of a ride while the
  device is plugged in, and hands it the camera, the picture and the device's axes and buttons
  (docs/MAKING_MODS.md, "Display devices"). The template has a script to start from; no example mod.
- The player picks it under **Show on** in the Mods panel, which warns that it is code. A script
  that changes later has to be picked again. Pull the device out and the game's own view is back.
- A display mod that is switched on keeps a ride out of competitions, like a controls mod does.

## 1.9.0 (2027-01-01)
- **Cars.** A mod can now add a car to drive, with `"kind": "car"` (or a `car/` folder). Its
  wheels spin as you ride, but the rider sits up and steers instead of pedalling. Groove finds
  the wheels by name (any node with "wheel", "tyre" or "tire", but not a steering wheel) when
  they are not listed, and the rider starts upright with no lean. A steering-wheel controls
  mod drives a car just as it drives a bike, and on a server others see a car the same way they
  see any mod ride.
- New example mod: **Red Racer**, a little open-top car.

## 1.8.0 (2026-12-27)
- **Updates from inside the game.** When Groove starts, the mod loader asks GitHub whether a newer
  version is out. If one is, the Mods button says so and the Mods panel has an **Update now** button:
  it gets the new version, puts it in, and offers to restart Groove. Example mods you have installed
  are renewed too; no mod is added, and other people's mods are never touched.
- The update is taken from this project's releases page only, and is refused unless it matches the
  sum GitHub lists for it and its own fingerprint. The files in use are put back if a copy fails.
- Looking can be switched off in the Mods panel ("Check when Groove starts"). The only thing sent is
  the question itself: no name, no id, nothing about your mods.
- Versions before 1.8.0 cannot update themselves: run the 1.8.0 installer once.

## 1.7.1 (2026-12-27)
- **Calmer steering.** How far you turn the wheel is now how far over you ride: hold it still and you
  stay there, let it go straight and you glide back to the middle. Before, a turned wheel kept
  pushing you to the edge until you steered back.
- Ready for a Groove that shows other riders' steering by itself, also to players without this mod
  loader: there the mod loader only turns their handlebars.

## 1.7.0 (2026-12-27)
- **The handlebars turn when you steer**, with the fork, the front wheel and the rider's hands. On a
  server, riders with this mod loader see it on each other's bikes too. For the game's own bikes;
  a mod's bike or animal stays as it is.
- Your own bike is seen in a Groove whose ride can be watched from outside (second or third person).

## 1.6.0 (2026-12-27)
Takes the place of the first 1.6.0 and of 1.6.1, which let a mod's gas make up to 1500 watts.
- Drive the bike with a **steering wheel with gas and brake pedals**. It is a mod, **Steering Wheel**,
  in the mods folder like any other: switch it off or delete it as you like. Pick it in the Mods panel
  under *Ride with*; setting it up works out any make of wheel by asking you to turn and press.
- Mods can add other devices (a keyboard, a gamepad...) with `"controls"` in settings.json. With a
  smart trainer connected you pedal, and the device steers and brakes.
- **200 watts is the most a mod's gas can make.** A mod with a higher `"max_watts"` does not load, and
  the Mods panel says why.
- **Ready for competitions.** The Mods panel shows whether you could enter one: not while a mod with
  `"controls"` is on, and not when the loader's files have been changed. For the game there is a check
  that does not trust the loader: [docs/COMPETITIONS.md](docs/COMPETITIONS.md).
- Let go of the gas and the bike coasts a little; pause and it rolls to a stop.
- Works on servers. Riders with the mod loader see each other steer; others see a normal rider, and
  the server needs no change.

## 1.5.0 (2026-12-23)
- Simpler mod folders: `settings.json` at the top, and a folder for each part: `bike` (with its
  `trails` inside), `person` and `splashscreens`. Older mods still work as they are.
- Less to write: the model is found by itself, and `"bike": { }` and `"person": { }` in
  settings.json take the place of the `"characters"` list (still there for mods with several).
  A part with no model in its folder is skipped.
- The template is now the mod folder itself, with one settings.json for everything. The
  `extras` and `my-mod` folders are gone.

## 1.4.0 (2026-12-23)
- In a Groove with a Character screen, the mods' characters are listed there with the game's
  bikes, and the Mods panel no longer has its own Character list. Riders in multiplayer who
  do not have the mod see the game's bike instead. Older Groove works as before.
- Mods can add **people**: `"kind": "person"` in settings.json with any rigged `.glb`. The game
  finds the bones, the size and the direction itself, and lists them under Body in the Character
  screen, for any bike. New example mod: Robot. (Needs a Groove that can show them.)
- The installers replace older versions by themselves: the loader, and the example mods you have,
  whatever their file is called. A newer version of a mod is left alone.
- Reload forgets the characters of mods that were taken out.
- Fixed: from the second ride on, a rider no longer followed the horse's back (`follow_bone`).
- Fixed: the game no longer crashes as it closes when a mod's character is installed.

## 1.3.2 (2026-12-05)
- A Groove that has its own splash picture and loading screen keeps them: the loader adds its
  own only when a mod's splash screens are picked (no doubled loading screen, and the game's
  opening picture is no longer hidden).

## 1.3.1 (2026-12-05)
- Night Ride: the dark bar with a hard edge along the bottom of the pictures is gone.

## 1.3.0 (2026-12-05)
- Mods can add splash screens: `splashscreens/opening.png` (while the game opens) and
  `splashscreens/loading.png` (while a level loads). Both are needed. Pick them in the Mods
  panel under Splash screens; the opening picture is used from the next start.
- A mod can have characters, splash screens, or both. `"characters"` is the new name for
  `"bikes"` in settings.json (the old name still works).
- New folder layout: `characters/models/`, `characters/trails/` and `splashscreens/`. Mods with
  the 1.1 layout (`models/`, `trails/`) still work.
- No Godot logo: the game opens on dark blue, or on a mod's opening picture. Uninstalling brings
  the Godot logo back.
- Loading screen: while a ride loads, and going back to the menu, a picture is shown with
  "Loading" and a ring chasing its tail, instead of a frozen screen.
- New example mod: Night Ride (splash screens only). The Horse uses the new layout.
- Template: new layout, a splashscreens folder, and settings for a mod with only splash screens.
- Windows setup program (GrooveModLoader-Setup.exe): a dark window that finds Groove by itself
  (the game's installer, shortcuts, the usual folders), installs, updates and removes the loader,
  and lists it in Windows' Apps settings. An update keeps the chosen opening picture.
- Install.bat finds a Groove installed by the game's own installer.
- Mac and Linux installers: they look for Groove by themselves (several places; a list to pick
  from when there is more than one) and ask in windows (the Mac's own dialogs with the loader's
  icon; zenity or kdialog on Linux) with a terminal fallback. An update keeps the chosen opening
  picture and brings the new example mods.

## 1.2.0 (2026-12-05)
- Mod template, a separate download (GrooveModTemplate): a mod with the standard settings filled
  in and the modder's own parts left empty, a how-to text file, a bike version of the settings
  and a zip helper.
- `load.txt` in a mod (`load = yes` / `load = no`): the mod's own switch. With `no` it waits;
  with `yes` it loads if it is good.
- A mod that should load but cannot: the Mods panel opens by itself on the home screen and lists
  what to fix, with plain messages for settings left empty. Such mods are listed first.
- Mods panel restyled to match the game's menus: bike cards with a round marker, the game's
  On / Off switch, larger text, a taller panel. It follows the game's look, pixel or glass.

## 1.1.0 (2026-12-05)
- Mods have a folder layout inside the zip: `settings.json`, `models/`, `trails/` (`mod.json` still works).
- Custom trails: a picture (SVG or PNG) stamped where each foot lands, or every so many metres.
  Automatic: a picture in `trails/` is enough; the feet are found from the model.
- Dust puffs from each stamp instead of from the rear tyre; the game's tyre line and tyre dust are hidden.
- The Horse leaves hoofprints.
- Mac and Linux installers.

## 1.0.0 (2026-12-05)
- First release: custom bikes (wheels and pedals) and mounts (animations by speed).
- Mods panel on the home screen: pick the bike, switch mods on and off, see problems.
- Mac: Install.command and Uninstall.command (loader and mods in ~/Library/Application Support/GrooveModLoader, the app re-signed ad hoc).
- Linux: Install-Linux.sh and Uninstall-Linux.sh (for a self-exported Groove.x86_64 or the source folder).
- Windows: Install.bat and Uninstall.bat; nothing in the game is changed, and uninstalling clears every loader file.
- Every mod is one .zip file with a mod.json settings file inside.
- Animation speeds from mod.json (`move_speed`, so feet do not slide), or from the model's glTF extras.
- Example mod: Horse (walks and gallops), installed as horse.zip.
- tools/slim_mount.py: makes a rigged model light enough for the game (keeps its glTF extras).
