# Mods and competitions

Groove has no competitions yet. These are the rules for when it does, and the mod loader keeps to them now.

- **Mods that only change how things look are fine**: characters, things to ride, splash screens.
- **A mod with `"controls"` keeps you out while it is switched on**, even when you are not using it. Switch
  it off in the Mods panel to take part.
- **A mod with a `display` script keeps you out while it is switched on**, picked or not: it brings
  code of its own, and nobody can check what that code does.
- **A changed mod loader keeps you out**, whichever file was changed, added or removed, the one that
  does this check included. Installing the released one again fixes it.
- **What cannot be checked does not count.**

Apart from competitions: a mod's gas makes **200 watts at most**. A mod that asks for more does not load.

The Mods panel shows where you stand, under *Competitions*.

## For the game

The loader's own answer (`competition_reasons()`) is not enough, because someone who changes the loader
can change its answer. So the game does the checking:

1. Copy [for-the-game/competition_check.gd](../for-the-game/competition_check.gd) into the game.
2. Give it the fingerprints of the released loaders, [fingerprints.json](../fingerprints.json), from the
   game's own files or from the competition's server.
3. Before the start **and** at the finish:

```gdscript
var why := CompetitionCheck.problems(get_tree(), official)
if not why.is_empty():
    pass    # not valid: show why
```

(with `const CompetitionCheck = preload("...")`). Without the mod loader it finds nothing and passes.

## What this cannot do

It stops changed mod loaders and extra scripts. It cannot stop someone who changes Groove itself: the
game's code is open, so they could take the check out. A trainer can also be faked from outside the
game. Real competitions need the server to look at the results too, and people to look at odd ones.

## Making a release

Run `python tools/fingerprint.py` after the last change to `modloader/`, and commit
`modloader/fingerprint.txt` and `fingerprints.json` with it.
