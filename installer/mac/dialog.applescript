-- The Mac windows of the Groove Mod Loader installer (run by unix_common.sh):
--   osascript dialog.applescript confirm <title> <text> <icon file or ""> <yes label> <no label>   -> yes | no
--   osascript dialog.applescript message <title> <text> <icon file or ""> <button label>
--   osascript dialog.applescript choose  <title> <text> <icon file or ""> <item> [<item> ...]      -> the item, or nothing
--   osascript dialog.applescript pick    <title> <text> <icon file or "">                          -> the app's path
on run argv
	set kind to item 1 of argv
	set ttl to item 2 of argv
	set msg to item 3 of argv
	set ico to item 4 of argv
	if kind is "confirm" then
		try
			if ico is "" then
				display dialog msg with title ttl buttons {item 6 of argv, item 5 of argv} default button 2 cancel button 1 with icon note
			else
				display dialog msg with title ttl buttons {item 6 of argv, item 5 of argv} default button 2 cancel button 1 with icon POSIX file ico
			end if
		on error number -128
			return "no"
		end try
		return "yes"
	else if kind is "message" then
		if ico is "" then
			display dialog msg with title ttl buttons {item 5 of argv} default button 1 with icon note
		else
			display dialog msg with title ttl buttons {item 5 of argv} default button 1 with icon POSIX file ico
		end if
		return ""
	else if kind is "choose" then
		set opts to items 5 thru -1 of argv
		set picked to choose from list opts with title ttl with prompt msg default items {item 1 of opts}
		if picked is false then return ""
		return item 1 of picked
	else if kind is "pick" then
		return POSIX path of (choose file of type {"com.apple.application-bundle"} with prompt msg default location (path to applications folder))
	end if
end run
