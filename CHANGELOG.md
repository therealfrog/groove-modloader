# Changelog

## 1.2.1 (2026-12-05)
- The game opens on its own dark blue instead of the Godot logo (set in the `override.cfg`
  the installer writes; uninstalling brings the logo back).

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
