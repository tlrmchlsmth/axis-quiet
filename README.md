# Axis Quiet

A small macOS helper that hides the Axis/Atmos Agent window when it becomes
visible or activates. It leaves the VPN client, connection, and signed
application files alone.

The helper reacts to macOS notifications after the window appears, so a brief
flash is still possible. It also hides the window when you deliberately open
Axis. Pause the helper when you need to sign in or inspect the client.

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
It does not terminate Axis or suppress other applications.

Updates to Axis could change its bundle ID or behavior. No zero-flash guarantee
is possible with this external notification-based approach.

For a manual check, `.build/axis-quietd --test` briefly activates the running Axis
UI, checks its hidden/focus state at 50 and 500 milliseconds, and exits. This is
an interactive test and can cause a visible flash. It is not part of installation.

## Development

```sh
make check
```

This compiles the helper, type-checks the plist generator, and checks shell
syntax without changing the running installation.
