# Groove Mod Loader

Adds mods to [Groove](https://github.com/bobbymarko/groove), the indoor-cycling game.
Mods add **people** (any rigged `.glb`, like a robot) and **characters** to ride: real bikes with wheels and pedals,
**cars** you sit in and steer, or **mounts** like a horse
that walks when you ride slowly and gallops when you ride fast. They can leave their own
**trail**: a picture stamped on the ground where each hoof lands, with dust from the hooves.
Mods can also add **splash screens**: the picture the game opens with and the picture shown
while a level loads. A mod can bring characters, splash screens, or both.

Mods can also let you **drive with something else than a trainer**, alone or on a server. The
**Steering Wheel** mod comes with the loader: a steering wheel, with gas and brake pedals.

Newer versions of Groove have their own opening picture and loading screen. The loader leaves
those alone and only swaps the pictures when you pick a mod's splash screens. On an older
Groove without them, the loader adds a loading screen itself and hides the Godot logo.

It is a separate download and changes no game file. Uninstalling puts Groove back
exactly as it was.

![Riding the Horse mod](docs/horse-gallop.png)

![Hoofprints behind the horse](docs/hoofprints.png)

![The Mods panel](docs/mods-panel.png)

## Install

**Windows:** download **groovemodwindows.exe** from [Releases](../../releases) and
double-click it. It finds Groove on your computer by itself (or press Browse), installs or
updates the loader, and can remove it again. Windows may say it does not know the program
(it is not signed): press **More info**, then **Run anyway**.

![The setup program](docs/setup.png)

Mac and Linux:

1. Download **groovemodmacos.zip** (Mac) or **groovemodlinux.zip** (Linux) from
   [Releases](../../releases) and unzip it anywhere.
2. Install:
   - **Mac:** double-click **Install.command**. It looks for `Groove.app` (Applications,
     Downloads, Desktop, Spotlight) and asks in windows: which Groove, whether to add the
     example mods, and whether to open Groove at the end. The first time, macOS may say it is from an unidentified
     developer: right-click **Install.command**, choose **Open**, then **Open** again.
   - **Linux:** run **Install-Linux.sh** (double-click and choose *Run*, or `bash Install-Linux.sh`
     in a terminal). It looks for `Groove.x86_64` in the usual folders (Games, Downloads,
     Desktop, Documents, /opt) and asks in windows when `zenity` or `kdialog` is installed,
     otherwise in the terminal. It needs `zip`.
3. Start Groove and press **MODS** in the bottom-left corner of the home screen.

Four example mods come with it: the Horse, the Red Racer car, the Night Ride splash screens and the Robot (the Robot, like all mods' people, needs a Groove with a Character screen). The installer asks whether to add them. Run a newer installer at any time: it replaces older versions of the loader and of these mods by itself.

**Updating:** from 1.8.0 on, the mod loader looks for a newer version when Groove starts. When there is one, open **Mods** and press **Update now**, then **Restart Groove**. You can switch the looking off in the same place.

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
- Under **CHARACTER**, pick what you ride. *The game's own bike* puts things back to normal.
- Under **SPLASH SCREENS**, pick a mod's pictures, or *The game's own* to go back to Groove's
  picture (on an older Groove it says *Plain*: dark blue). The opening picture changes from
  the next time the game starts.
- Under **RIDE WITH** (there when the Steering Wheel mod or another controls mod is installed),
  pick your trainer or the steering wheel. A wheel has to be set up once: plug it in, press
  **Set up wheel** and do what it says. With a trainer connected you still pedal, and it only
  steers and brakes.
- Under **INSTALLED MODS**, switch mods on and off and see any problems a mod has.
- **Open mods folder** shows where mods go. Drop a mod's **.zip** in, press **Reload**.

### Competitions

A mod's gas makes 200 watts at most; a mod that asks for more does not load. Groove has no competitions yet,
but the Mods panel already shows if you could enter one: not with a controls mod or a display mod switched on, and not with a
changed mod loader. The rules, and the check for the game: [docs/COMPETITIONS.md](docs/COMPETITIONS.md).

## Uninstall

On Windows, open **Settings > Apps**, find **Groove Mod Loader** and choose Uninstall (or run the
setup program again and press *Remove the mod loader from this game*). Without the setup program:
double-click **Uninstall.bat** (Windows), **Uninstall.command** (Mac) or run
**Uninstall-Linux.sh** (Linux). It removes the
loader and its settings, and asks whether to delete your mods too (keeping them means a
reinstall brings them back).

## Making mods

See [docs/MAKING_MODS.md](docs/MAKING_MODS.md): a mod is a .zip with a `settings.json`
file and a folder for each part it has: `bike` (something to ride, with its `trails` inside),
`person` (someone to be) and `splashscreens` (two pictures).
Everything the rider needs (where to sit, how far to lean, where the hands and feet go) is in
`settings.json`. Full examples: [examples/horse](examples/horse) (something to ride), [examples/car](examples/car) (a car), [examples/robot](examples/robot) (a person),
[examples/night-ride-splash](examples/night-ride-splash) (just splash screens) and
[examples/steering-wheel](examples/steering-wheel) (just controls). All are installed
with the loader.

The quick way: download **groovemodtemplate.zip** from [Releases](../../releases). It is a mod with
most things filled in and a plain how-to text file: put your model in its folder, fill in a few lines, zip it.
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
