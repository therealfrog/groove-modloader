# Groove Mod Loader

Adds mods to [Groove](https://github.com/bobbymarko/groove), the indoor-cycling game.
Mods add **custom bikes**: real bikes with wheels and pedals, or **mounts** like a horse
that walks when you ride slowly and gallops when you ride fast. They can leave their own
**trail**: a picture stamped on the ground where each hoof lands, with dust from the hooves.

It is a separate download and changes no game file. Uninstalling puts Groove back
exactly as it was.

![Riding the Horse mod](docs/horse-gallop.png)

![Hoofprints behind the horse](docs/hoofprints.png)

![The Mods panel](docs/mods-panel.png)

## Install

1. Download `GrooveModLoader-1.2.0.zip` from [Releases](../../releases) and unzip it anywhere.
2. Install:
   - **Windows:** double-click **Install.bat** and pick the folder Groove is in (the one
     with `Groove.exe`). Unzipped inside the Groove folder, it finds the game by itself.
   - **Mac:** double-click **Install.command**. It finds `Groove.app` in Applications (or
     asks you to pick it). The first time, macOS may say it is from an unidentified
     developer: right-click **Install.command**, choose **Open**, then **Open** again.
   - **Linux:** run **Install-Linux.sh** (double-click and choose *Run*, or `bash Install-Linux.sh`
     in a terminal) and pick the folder with `Groove.x86_64`. Unzipped inside that folder,
     it finds the game by itself.
3. Start Groove and press **MODS** in the bottom-left corner of the home screen.

The Horse comes with the download as an example mod; the installer asks whether to add it.

### On a Mac

- The loader and your mods live in `~/Library/Application Support/GrooveModLoader`
  (the **Open mods folder** button goes there). Only a small `override.cfg` goes inside
  `Groove.app`, beside the game program, because that is where Godot looks for it.
- Changing the app breaks its signature, so the installer signs it again the same way
  Groove's own builds are signed (ad hoc). macOS may ask once more for Bluetooth.
- Groove's own updates replace the whole app, which removes the hook. After an update,
  run **Install.command** again: your mods are still there.

### On Linux

Groove has no official Linux download yet, so this is for a Linux build you export
yourself from Groove's source (Godot makes `Groove.x86_64` with `Groove.pck` beside it),
or for Groove run from its source folder. The loader, the mods and `override.cfg` all go
in that folder, as on Windows.

## Use

- **MODS** on the home screen opens the panel.
- Under **BIKE**, pick what you ride. *The game's own bike* puts things back to normal.
- Under **INSTALLED MODS**, switch mods on and off and see any problems a mod has.
- **Open mods folder** shows where mods go. Drop a mod's **.zip** in, press **Reload**.

## Uninstall

Double-click **Uninstall.bat** (Windows), **Uninstall.command** (Mac) or run
**Uninstall-Linux.sh** (Linux). It removes the
loader and its settings, and asks whether to delete your mods too (keeping them means a
reinstall brings them back).

## Making mods

See [docs/MAKING_MODS.md](docs/MAKING_MODS.md): a mod is a .zip with a `settings.json`
file and folders for its models and trails. Everything the rider needs (where to sit, how far to lean, where
the hands and feet go) is in `settings.json`. [examples/horse](examples/horse) is a full example.

The quick way: download **GrooveModTemplate** from [Releases](../../releases). It is a mod with
most things filled in and a plain how-to text file; change a few lines, add your model, zip it.
It is its own download (the installer does not touch it); in this repository it is the
[template](template) folder.

## How it works

The installer adds a few lines to `override.cfg` next to the game program, a file Godot
reads at start-up. Those lines start `modloader/mod_loader.gd` with the game. The loader
reads the `settings.json` in every mod .zip in `mods`, shows the Mods panel on the home screen and, when a
ride starts, hides the game's bike, puts the mod's model in its place and sits the
rider on it every frame. A log goes to `mod_loader.log` in Groove's user-data folder.

## License

The mod loader is MIT licensed (see [LICENSE](LICENSE)). Each mod keeps its own licence;
see the `CREDITS.txt` in its zip.
