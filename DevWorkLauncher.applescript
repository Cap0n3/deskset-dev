-- DevWorkLauncher
--
-- Usage:
--   osascript DevWorkLauncher.applescript          start the work setup
--   osascript DevWorkLauncher.applescript start    same
--   osascript DevWorkLauncher.applescript stop     quit all the work apps
--
-- Start opens each work app in its own full-screen Space, in this left-to-right order:
--   1. Ghostty   2. Zen   3. VS Code   4. Chrome   5. Docker Desktop
--
-- How it works: macOS has no scripting API for creating Spaces, but every
-- full-screen window gets a Space of its own, appended to the right of the
-- existing ones. Launching the apps one by one and full-screening each
-- therefore produces the Spaces in list order.
--
-- Requirements:
--   * Accessibility permission for whatever runs this script
--     (System Settings > Privacy & Security > Accessibility).
--   * "Automatically rearrange Spaces based on most recent use" turned OFF
--     (System Settings > Desktop & Dock > Mission Control), otherwise macOS
--     reshuffles the order as you use the apps.

-- appName:  what `open -a` launches, and what stop quits
-- bundleID: the process that owns the window (for Docker this is the
--           "Docker Desktop" helper app, not Docker.app itself)
-- restart:  what start does when the app is already running.
--           true  = quit it and open it again (fresh window, right profile)
--           false = keep it running and only take it out of full screen, so
--                   it can be put back in the right position. Used for
--                   Docker: restarting it is slow and stops your containers.
property launchList : {¬
	{appName:"Ghostty", bundleID:"com.mitchellh.ghostty", restart:true}, ¬
	{appName:"Zen", bundleID:"app.zen-browser.zen", restart:true}, ¬
	{appName:"Visual Studio Code", bundleID:"com.microsoft.VSCode", restart:true}, ¬
	{appName:"Google Chrome", bundleID:"com.google.Chrome", restart:true}, ¬
	{appName:"Docker", bundleID:"com.electron.dockerdesktop", restart:false}}

-- Zen profile to start with, by the name shown in Zen's profile picker
-- ("Personal", "Freelancing", …). Use "" to let Zen decide as usual.
property zenProfile : "Freelancing"
property zenBundleID : "app.zen-browser.zen"

-- Chrome profile to start with: either the account name ("Alex Guillin") or
-- the profile's display name. Use "" to let Chrome decide as usual.
property chromeProfile : "Alex Guillin"
property chromeBundleID : "com.google.Chrome"

property windowTimeout : 90 -- seconds to wait for an app's window (Docker is slow to start)
property settleDelay : 2 -- seconds to let the full-screen animation finish
property quitTimeout : 30 -- seconds to wait for a running app to quit before start reopens it

on run argv
	-- argv is only a list when run through osascript; from Script Editor
	-- there are no arguments, which means "start".
	set mode to "start"
	try
		if (count of argv) > 0 then set mode to item 1 of argv as text
	end try
	
	if mode is "start" then
		startWork()
	else if mode is "stop" then
		stopWork()
	else
		error "DevWorkLauncher: unknown argument \"" & mode & "\". Use start or stop." number 4
	end if
end run

-- Quits every app in the list, last one first, so the terminal that may be
-- running this script (Ghostty) goes last. Apps are asked to quit normally,
-- so they can still prompt about unsaved work; the script does not wait for
-- them. Each full-screen Space disappears with its app.
on stopWork()
	repeat with entry in (reverse of launchList)
		set theName to appName of entry
		if application theName is running then quitApp(theName)
	end repeat
end stopWork

-- Asks an app to quit without waiting for it.
on quitApp(theName)
	if theName is "Docker" then
		stopDocker()
	else
		ignoring application responses
			tell application theName to quit
		end ignoring
	end if
end quitApp

-- Gets already-running apps out of the way before start launches anything,
-- so every app ends up in its own Space, in order, with the right profile.
-- Apps marked restart are quit; the others, and the terminal this script is
-- running in (quitting it would kill the script), only leave full screen.
on resetRunningApps()
	-- Paths of the processes this script was started from.
	set ancestry to do shell script "p=$PPID; while [ \"$p\" -gt 1 ]; do ps -o comm= -p \"$p\"; p=$(ps -o ppid= -p \"$p\" | tr -d ' '); done; true"
	
	set quitting to {}
	repeat with entry in launchList
		set theName to appName of entry
		if application theName is running then
			set hostsThisScript to ancestry contains ("/" & theName & ".app/")
			if (restart of entry) and not hostsThisScript then
				quitApp(theName)
				set end of quitting to contents of entry
			else
				exitFullScreen(bundleID of entry)
			end if
		end if
	end repeat
	
	repeat with entry in quitting
		set theName to appName of entry
		set waited to 0
		repeat while (application theName is running) and waited < quitTimeout
			delay 1
			set waited to waited + 1
		end repeat
		-- Still there (probably asking about unsaved work): keep it, but at
		-- least move it out of full screen so the order comes out right.
		if application theName is running then exitFullScreen(bundleID of entry)
	end repeat
	if quitting is not {} then delay 1
end resetRunningApps

-- Takes every full-screen window of the app out of full screen.
on exitFullScreen(theBundleID)
	try
		if not hasFullScreenWindow(theBundleID) then return
		tell application "System Events"
			set theProc to first process whose bundle identifier is theBundleID
			repeat with theWindow in (every window of theProc)
				try
					if value of attribute "AXFullScreen" of theWindow is true then
						set value of attribute "AXFullScreen" of theWindow to false
					end if
				end try
			end repeat
		end tell
		set waited to 0
		repeat while waited < 10 and hasFullScreenWindow(theBundleID)
			delay 1
			set waited to waited + 1
		end repeat
		delay settleDelay
	end try
end exitFullScreen

-- Docker must not be quit like a normal app: that kills its VM mid-flight
-- ("the Docker Desktop VM stopped unexpectedly"). Its own CLI shuts the VM
-- down first. It runs in the background so the other apps don't wait on it.
on stopDocker()
	set dockerCLI to "/Applications/Docker.app/Contents/Resources/bin/docker"
	try
		do shell script "test -x " & dockerCLI
		do shell script "nohup " & dockerCLI & " desktop stop --timeout 120 >/dev/null 2>&1 &"
	on error
		-- No CLI: quit the Docker Desktop window app, which is what its own
		-- "Quit Docker Desktop" menu item does.
		ignoring application responses
			tell application id "com.electron.dockerdesktop" to quit
		end ignoring
	end try
end stopDocker

on startWork()
	-- Without Accessibility permission every window query fails, so stop
	-- right away instead of waiting out the timeout for each app.
	-- ("UI elements enabled" is not a reliable test, so try a real query.)
	try
		tell application "System Events" to count windows of process "Finder"
	on error errMsg
		error "DevWorkLauncher needs Accessibility permission (" & errMsg & ") Add the app named in that message, or the app you run this script from, in System Settings > Privacy & Security > Accessibility, then run it again." number 1
	end try

	resetRunningApps()
	
	set failures to {}
	repeat with entry in launchList
		set theName to appName of entry
		if not launchFullScreen(theName, bundleID of entry) then
			set end of failures to theName
		end if
	end repeat

	if failures is not {} then
		set AppleScript's text item delimiters to ", "
		set failedNames to failures as text
		set AppleScript's text item delimiters to ""
		display notification "Could not full-screen: " & failedNames with title "DevWorkLauncher"
		log "Could not full-screen: " & failedNames
	end if
end startWork

-- Launches the app, waits for a normal window, and puts it in full screen.
-- Returns true on success, false if no window showed up in time.
on launchFullScreen(theName, theBundleID)
	set openCommand to "open -a " & quoted form of theName
	if theBundleID is zenBundleID and zenProfile is not "" then
		if application id zenBundleID is not running then
			set openCommand to openCommand & " --args --profile " & quoted form of zenProfilePath(zenProfile)
		end if
	else if theBundleID is chromeBundleID and chromeProfile is not "" then
		if application id chromeBundleID is not running then
			set openCommand to openCommand & " --args --profile-directory=" & quoted form of chromeProfileDirectory(chromeProfile)
		end if
	end if
	do shell script openCommand

	set waited to 0
	repeat while waited < windowTimeout
		try
			if my hasFullScreenWindow(theBundleID) then
				-- Only count it once it has stayed full screen: an app that is
				-- still starting (Docker) can ignore the request or swap its
				-- window, in which case the loop simply asks again.
				delay settleDelay
				if my hasFullScreenWindow(theBundleID) then return true
			else
				tell application "System Events"
					set theProc to first process whose bundle identifier is theBundleID
					set theWindows to (every window of theProc whose subrole is "AXStandardWindow")
					if (count of theWindows) > 0 then
						set frontmost of theProc to true
						delay 0.5
						set value of attribute "AXFullScreen" of (item 1 of theWindows) to true
						delay settleDelay
					end if
				end tell
			end if
		end try

		delay 1
		set waited to waited + 1
		-- An app that is running without a window (e.g. Docker in the menu
		-- bar only) opens one when it is "opened" again.
		if waited mod 10 is 0 then do shell script "open -a " & quoted form of theName
	end repeat
	return false
end launchFullScreen

-- Full path of the folder behind a Zen profile name, looked up in the
-- database Zen's profile picker uses.
on zenProfilePath(profileName)
	set zenDir to (POSIX path of (path to application support folder from user domain)) & "zen/"
	set sqlName to do shell script "printf %s " & quoted form of profileName & " | sed \"s/'/''/g\""
	set theQuery to "select path from Profiles where name = '" & sqlName & "' limit 1;"
	set relPath to do shell script "for db in " & quoted form of zenDir & "'Profile Groups'/*.sqlite; do sqlite3 -readonly \"$db\" " & quoted form of theQuery & " 2>/dev/null; done | head -n 1"
	if relPath is "" then error "DevWorkLauncher: no Zen profile named \"" & profileName & "\"." number 2
	return zenDir & relPath
end zenProfilePath

-- Folder name ("Default", "Profile 3", …) of the Chrome profile whose account
-- name or display name matches. Account names are checked first because
-- display names can be duplicated.
on chromeProfileDirectory(profileName)
	set localState to (POSIX path of (path to application support folder from user domain)) & "Google/Chrome/Local State"
	set js to "function run(argv) {
	ObjC.import('Foundation');
	var text = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null).js;
	var cache = JSON.parse(text).profile.info_cache;
	var fields = ['gaia_name', 'name'];
	for (var i = 0; i < fields.length; i++) {
		for (var dir in cache) {
			if (cache[dir][fields[i]] === argv[1]) return dir;
		}
	}
	return '';
}"
	set theDir to do shell script "osascript -l JavaScript -e " & quoted form of js & " " & quoted form of localState & " " & quoted form of profileName
	if theDir is "" then error "DevWorkLauncher: no Chrome profile named \"" & profileName & "\"." number 3
	return theDir
end chromeProfileDirectory

-- True if the app has at least one window currently in full screen.
on hasFullScreenWindow(theBundleID)
	tell application "System Events"
		set theProc to first process whose bundle identifier is theBundleID
		repeat with theWindow in (every window of theProc)
			try
				if value of attribute "AXFullScreen" of theWindow is true then return true
			end try
		end repeat
	end tell
	return false
end hasFullScreenWindow
