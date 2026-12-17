# Deskset

An AppleScript that sets up a macOS work session: it opens each work app in its own full-screen Space, in a fixed order, and can quit them all again.

Spaces, left to right: Ghostty, Zen, VS Code, Chrome, Docker Desktop.

## Usage

```bash
osascript Deskset.applescript        # start
osascript Deskset.applescript stop   # quit all the work apps
```

To run it from a hotkey, wrap each command in a Shortcuts "Run Shell Script" action (or a Raycast Script Command) and assign a key combination.

## Requirements

- **Accessibility permission** for the app that runs the script, in System Settings > Privacy & Security > Accessibility.
- **"Automatically rearrange Spaces based on most recent use" turned off**, in System Settings > Desktop & Dock > Mission Control.

## Configuration

Set in the properties at the top of `Deskset.applescript`.

| Property | What it controls |
| --- | --- |
| `launchList` | The apps, their order, and whether `start` restarts one that is already running. |
| `zenProfile` | Zen profile name. `""` lets Zen start as usual. |
| `chromeProfile` | Chrome profile, by account or display name. `""` lets Chrome start as usual. |
| `windowTimeout` | Seconds to wait for each app to go full screen. |
| `settleDelay` | Seconds allowed for the full-screen animation. |
| `quitTimeout` | Seconds `start` waits for a running app to quit before reopening it. |

## Good to know

- `start` quits and reopens listed apps that are already running, so the order and profiles come out the same every time. Docker and the terminal running the script are only moved out of full screen.
- `stop` quits every listed app that is running, whether or not the script started it. Apps can still prompt about unsaved work.
- Apps that fail to go full screen are named in a notification.
