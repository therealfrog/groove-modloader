extends RefCounted
# A DISPLAY DEVICE SCRIPT
#
# This file is written in GDScript, the language Groove itself is written in
# (it comes with Godot, the engine Groove is made with, and looks a lot like Python).
# READ_ME_FIRST.txt, next to this file, explains what this is for.
#
# This is only the starting shape. The mod loader calls these functions; what
# goes inside them is yours to work out for your device.
#
# Until you write "device" in settings.json (or a plugged_in function here),
# the mod loader leaves this file alone.


# A ride begins and your device is there (or it is plugged in during a ride).
# Get things ready here: whatever it takes to put the ride's picture on your device.
func start(view) -> void:
	pass


# Every frame of the ride, while your device is there. The game has just set
# the camera up for this frame. Keep your device's picture right: if it is worn,
# this is where the view follows it.
# "delta" is how many seconds went by since the last frame.
func frame(view, delta: float) -> void:
	pass


# The ride is over, or your device was pulled out.
# Put back or remove anything you made in start().
func stop(view) -> void:
	pass


# Only for a device Godot does not see as a game controller: take the # away and
# answer true while your device is there. (Asked about once a second.)
#func plugged_in(view) -> bool:
#	return false
