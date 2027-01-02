DISPLAY DEVICES (the hard part of a mod: you write code)
--------------------------------------------------------

Leave this folder alone if your mod does not need it. It does nothing until
you fill in "device" in settings.json.

WHAT IT IS FOR

Showing Groove ON ANOTHER DEVICE than the normal screen. Normally the ride is
drawn flat on the monitor. Your script gets the ride's picture onto
something else, in the way that device needs it. Some devices:

  - a headset you wear, where turning your head looks around
  - a 3D TV, 3D monitor or 3D glasses (they want one picture for each eye)
  - a second monitor, a projector or a TV next to the first screen
  - three screens side by side, or one very wide curved one
  - a phone or tablet used as a screen

The game stays the same game. Your script is about WHERE it is shown, and
what that device needs: its own picture, two pictures, a picture that
follows the player's head.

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

Every function is handed "view". It has the ride's picture (view.viewport)
and the game's camera (view.camera), short ways to point the camera for a
device that is worn, like view.look(), and ways to read what a device sends,
like view.axis() and view.button(). What you change on the camera in frame()
lasts one frame, so say what you want every frame.

The whole list, what each one does, and hints for each kind of device are in
docs/MAKING_MODS.md on the mod loader's GitHub page, under "Display devices".
There is no finished example: working it out for your device is the job.

GOOD TO KNOW

- view.say("text") writes a line in the mod loader's log. Use it to see what
  your device is sending.
- A mistake in the script shows in the Mods panel as "Not working".
- A ride with a display mod switched on never counts in a competition.
