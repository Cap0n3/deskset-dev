# DevWorkLauncher

An AppleScript that sets up a work session on macOS: it opens each work app in its own full-screen Space, in a fixed order, and can close them all again.

Spaces, left to right:

1. Ghostty
2. Zen (profile "Freelancing")
3. VS Code
4. Chrome (profile "Alex Guillin")
5. Docker Desktop

## Usage

Start the work setup:

```bash
osascript DevWorkLauncher.applescript
```

Close all the work apps:

```bash
osascript DevWorkLauncher.applescript stop
```

`start` is also accepted and does the same as no argument.

## Requirements

- **Accessibility permission** for the app you run the script from (Ghostty, Terminal, Claude…), in System Settings > Privacy & Security > Accessibility. Restart that app after granting it. Only `start` needs this.
- **"Automatically rearrange Spaces based on most recent use" turned off**, in System Settings > Desktop & Dock > Mission Control. Otherwise macOS reshuffles the Spaces as you use them.

## Keyboard shortcuts

The built-in Shortcuts app can bind a key combination to each command, with nothing to install. Create two shortcuts, one for start and one for stop:

1. Open Shortcuts and create a new shortcut named "Dev Work Start".
2. Add the **Run Shell Script** action with this command:

   ```bash
   osascript ~/Documents/1_DEV/1_PROJECTS/7_Automations/AppleScripts/DevWorkLauncher/DevWorkLauncher.applescript
   ```

3. Open the shortcut's details (the ⓘ button), click **Add Keyboard Shortcut**, and press your combination.
4. Duplicate it as "Dev Work Stop", add ` stop` to the end of the command, and give it a second combination.

Things to expect:

- **Script permission:** the first time, Shortcuts asks you to allow running scripts (Shortcuts > Settings > Advanced > Allow Running Scripts).
- **Accessibility again:** the start shortcut runs under a different process than your terminal, so the script stops with its Accessibility message naming that process. Add whatever it names to the Accessibility list. Which process macOS names here has not been verified.

If the Accessibility grant does not stick for Shortcuts, or its hotkeys prove unreliable, Raycast (free) is the fallback: add the same two commands as Script Commands with hotkeys, and only Raycast itself needs the Accessibility permission.

## How it works

macOS has no scripting API for creating Spaces, but every full-screen window gets its own Space, added to the right of the existing ones. The script launches the apps one by one and full-screens each, which produces the Spaces in list order.

Before launching, `start` clears the way so the result is the same every time: apps from the list that are already running are quit and reopened. Two exceptions only leave full screen instead of being quit: Docker (restarting it is slow and stops your containers) and the terminal the script is running in (quitting it would kill the script).

For each app, it waits up to 90 seconds for a window, checks that the window really stays full screen, and retries if not. Apps that never make it are named in a notification.

`stop` asks each running app to quit normally, last one first, so apps can still prompt about unsaved work. Docker is shut down with `docker desktop stop`, because quitting it like a normal app kills its VM.

## Configuration

Everything is set in the properties at the top of `DevWorkLauncher.applescript`.

| Property | What it controls |
| --- | --- |
| `launchList` | The apps and their order. `appName` is what gets opened and quit; `bundleID` is the process that owns the window; `restart` says whether `start` quits and reopens the app when it is already running (`true`) or only takes it out of full screen (`false`). |
| `zenProfile` | Zen profile name, as shown in Zen's profile picker. `""` lets Zen start as usual. |
| `chromeProfile` | Chrome profile, by Google account name or display name. `""` lets Chrome start as usual. |
| `windowTimeout` | Seconds to wait for each app to go full screen. |
| `settleDelay` | Seconds allowed for the full-screen animation. |
| `quitTimeout` | Seconds `start` waits for a running app to quit before reopening it. |

## Limitations

- `start` quits the listed apps that are already running. They can still prompt about unsaved work; an app that has not quit after 30 seconds is kept as it is (current profile included) and only repositioned.
- The terminal you run the script from is never restarted, only repositioned.
- `stop` quits every app in the list that is running, whether or not the script started it.
