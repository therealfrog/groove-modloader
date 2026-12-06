# Changelog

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
