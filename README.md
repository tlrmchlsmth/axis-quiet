# Axis Quiet

A small macOS helper that hides the Axis/Atmos Agent window when it becomes
visible or activates while the Axis VPN is connected. It uses the macOS
Hide App action, the same action as Command-H.

The helper reacts to macOS notifications after the window appears, so a brief
flash is still possible. You can open Axis normally while the VPN is
disconnected, connecting, or its status is unavailable. Pause the helper to
inspect the client while the VPN is connected.

## Install

Requires macOS and the Swift compiler from Apple's Command Line Tools or Xcode.
No additional packages or Accessibility permission are required.

```sh
make build
./install.sh
```

Installation is per user and needs no sudo. The script installs the executable
and source under `~/Library/Application Support/AxisQuiet`, the control command
under `~/.local/bin`, and a login agent at
`~/Library/LaunchAgents/local.axis-quiet.plist`. It enables the helper immediately
and at subsequent graphical logins. Add `~/.local/bin` to PATH if needed.

## Control

```sh
axis-quiet status
axis-quiet pause
axis-quiet resume
```

If the command is not on PATH, use `~/.local/bin/axis-quiet`.
Pause unloads the login agent for this session; it loads again at the next login.
Uninstall to stop it starting at future logins.

Logs are in `~/Library/Application Support/AxisQuiet/helper.log` and
`helper-error.log`. The helper logs its startup, not VPN traffic or credentials.

```sh
./uninstall.sh
```

Uninstall removes the helper's executable, installed source, control command,
and login agent. It leaves logs and any previous-version backups in place.

## How it works

`Sources/main.swift` uses `NSWorkspace` visibility and activation notifications
and `NSRunningApplication.hide()` for bundle ID `com.axissecurity.client.ui`.
It retries after 10, 40, and 120 milliseconds to handle delayed focus requests.
Each attempt checks whether macOS reports the enabled VPN service named `axis`
as connected.

Updates to Axis could change its bundle ID or behavior. No zero-flash guarantee
is possible with this external notification-based approach.

For a manual check, pause the installed helper and run `.build/axis-quietd --test`.
The test briefly activates the running Axis UI and checks its hidden and focus
state at 50 and 500 milliseconds. It expects a hidden window when the VPN is
connected and a visible window otherwise.

## Development

```sh
make check
```

This compiles the helper, type-checks the plist generator, and checks shell
syntax without changing the running installation.
