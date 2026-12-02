# Axis Quiet

A small macOS helper that closes the Axis/Atmos Agent window when it opens
or activates while the Axis VPN is connected. It presses the same red close
button you would click in the top-left corner.

The helper reacts to macOS notifications after the window appears, so a brief
flash is still possible. You can open Axis normally while the VPN is
disconnected, connecting, or its status is unavailable. Pause the helper to
inspect the client while the VPN is connected.

## Install

Requires macOS, the Swift compiler from Apple's Command Line Tools or Xcode,
and macOS Accessibility permission for the helper.

```sh
make build
./install.sh
```

Installation is per user and needs no sudo. The script installs the executable
and source under `~/Library/Application Support/AxisQuiet`, the control command
under `~/.local/bin`, and a login agent at
`~/Library/LaunchAgents/local.axis-quiet.plist`. It enables the helper immediately
and at subsequent graphical logins. Add `~/.local/bin` to PATH if needed.

Enable `axis-quietd` in **System Settings → Privacy & Security → Accessibility**.
If it is missing from the list, use the add button and select
`~/Library/Application Support/AxisQuiet/axis-quietd`. After granting access,
run `axis-quiet pause` and `axis-quiet resume` to restart the helper.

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

`Sources/main.swift` uses workspace and Accessibility notifications to detect
when the Axis UI starts, activates, unhides, or creates a window. It presses
the window's Accessibility close button for bundle ID `com.axissecurity.client.ui`.
It retries after 10, 40, and 120 milliseconds to handle delayed window creation.
Each attempt checks whether macOS reports the enabled VPN service named `axis`
as connected.

Updates to Axis could change its bundle ID or behavior. No zero-flash guarantee
is possible with this external notification-based approach.

To check the installed helper, open the Axis window while connected and confirm
that it closes, then open it while disconnected and confirm that it stays open.
For a command-line check, pause the helper, open the main Axis window, and run
`.build/axis-quietd --test` from a terminal with Accessibility access. The test
checks whether the original windows are still present after 500 milliseconds.

## Development

```sh
make check
```

This compiles the helper, type-checks the plist generator, and checks shell
syntax without changing the running installation.
