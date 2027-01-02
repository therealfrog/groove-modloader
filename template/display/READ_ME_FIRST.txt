DISPLAY DEVICES (the hard part of a mod: you write code)
--------------------------------------------------------

Leave this folder alone if your mod does not need it. It does nothing until
you fill in "device" in settings.json.

WHAT IT IS FOR

Making Groove work with a device that changes HOW THE RIDE IS SHOWN. What
that means is up to you and your device. Some ideas:

  - a head tracker: the view turns when the player's head turns
  - a 3D screen or 3D glasses: the ride drawn twice, once for each eye
  - a second screen, or a very wide one: another camera looking sideways
  - a knob, slider or pedal that zooms, or lifts the camera up high
  - a phone strapped to the handlebars that tilts the view when you lean

It does not have to be about looking left and right. Anything the camera or
the picture can do, your script can make a device do.

WHAT LANGUAGE

GDScript. It is the language Groove is written in, and it comes with Godot,
the free engine Groove is made with. It looks a lot like Python. Script files
end in .gd and are plain text: Notepad works, and the free Godot editor
(godotengine.org) colours the code and points at mistakes. To learn it,
search for "GDScript basics" on docs.godotengine.org.
Lines inside a function start with a TAB, not spaces.

HOW IT WORKS

1. device.gd in this folder is your script. It has three empty functions.
   The mod loader calls them:
       start(view)          a ride begins and your device is plugged in
       frame(view, delta)   every frame after that (about 60 times a second)
       stop(view)           the ride ends, or the device is pulled out
2. In settings.json, under "display", write part of your device's name as
   "device". The Mods panel lists the names of what is plugged in, under
   "Show on". Your script only runs while that device is plugged in.
3. Zip the mod, put it in the mods folder, press Reload, and pick it under
   "Show on". Then start a ride.

WHAT YOUR SCRIPT GETS

Every function is handed "view". It has the game's camera (view.camera) and
short ways to use it, like view.look(), view.move() and view.zoom(), and ways
to read your device, like view.axis() and view.button(). What you change in
frame() lasts one frame, so say what you want every frame.

The whole list, what each one does, and hints for each kind of device are in
docs/MAKING_MODS.md on the mod loader's GitHub page, under "Display devices".
There is no finished example: working it out for your device is the job.

GOOD TO KNOW

- view.say("text") writes a line in the mod loader's log. Use it to see what
  your device is sending.
- A mistake in the script shows in the Mods panel as "Not working".
- A ride with a display mod switched on never counts in a competition.
