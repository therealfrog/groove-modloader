# Groove Mod Loader

Adds mods to [Groove](https://github.com/bobbymarko/groove), the indoor-cycling game.
Version 1.0.0 lets mods add **custom bikes**: real bikes with wheels and pedals, or
**mounts** like a horse that walks when you ride slowly and gallops when you ride fast.

It is a separate download and changes no game file. Uninstalling puts Groove back
exactly as it was.

![Riding the Horse mod](docs/horse-gallop.png)

![The Mods panel](docs/mods-panel.png)

## Install

1. Download `GrooveModLoader-1.0.0.zip` from [Releases](../../releases) and unzip it anywhere.
2. Double-click **Install.bat**.
3. Pick the folder Groove is installed in (the one with `Groove.exe`).
   If you unzip the loader into the Groove folder, it finds the game by itself.
4. Start Groove and press **MODS** in the bottom-left corner of the home screen.

The Horse comes with the download as an example mod; the installer asks whether to add it.

## Use

- **MODS** on the home screen opens the panel.
- Under **BIKE**, pick what you ride. *The game's own bike* puts things back to normal.
- Under **INSTALLED MODS**, switch mods on and off and see any problems a mod has.
- **Open mods folder** shows where mods go. Drop a mod's **.zip** in, press **Reload**.

## Uninstall

Double-click **Uninstall.bat**. It removes the loader and asks whether to delete your
mods too (keeping them means a reinstall brings them back).

## Making mods

See [docs/MAKING_MODS.md](docs/MAKING_MODS.md): a mod is a .zip with a `mod.json`
settings file and a `.glb` model. Everything the rider needs (where to sit, how far to lean, where
the hands and feet go) is in `mod.json`. [examples/horse](examples/horse) is a full example.

## How it works

The installer adds a few lines to `override.cfg` next to the game, a file Godot reads
at start-up. Those lines start `modloader/mod_loader.gd` with the game. The loader
reads the `mod.json` in every mod .zip in `mods`, shows the Mods panel on the home screen and, when a
ride starts, hides the game's bike, puts the mod's model in its place and sits the
rider on it every frame. A log goes to `mod_loader.log` in Groove's user-data folder.

## License

The mod loader is MIT licensed (see [LICENSE](LICENSE)). Each mod keeps its own licence;
see the `CREDITS.txt` in its zip.
