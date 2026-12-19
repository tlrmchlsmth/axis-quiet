# Axis Quiet

For SSH and CLI access on Apple silicon, see the optional [Podman setup](Container/README.md). It runs Axis inside a dedicated Linux VM and provides a menu bar viewer without macOS Accessibility permission. The installation below is for the native Mac client.

A small macOS helper that closes the Axis/Atmos Agent window when it opens
or activates while the Axis VPN is connected. It only targets a single standard,
nonmodal main window and presses the same red close button you would click in the top-left corner.

The helper reacts to macOS notifications after the window appears, so a brief
flash is still possible. You can open Axis normally while the VPN is
disconnected, connecting, or its status is unavailable. To inspect the client while connected,
choose **Open Axis for 5 Minutes** from the Axis Quiet menu bar icon. This
pauses auto-close before opening Axis and resumes it automatically. If the
VPN is still connected, an eligible main window will close when the pause ends.

## Install

Requires macOS, the Swift compiler from Apple's Command Line Tools or Xcode,
and macOS Accessibility permission for the helper.

```sh
./install.sh
```

Installation is per user and needs no sudo. The script installs the executable
and source under `~/Library/Application Support/AxisQuiet`, the control command
under `~/.local/bin`, and a login agent at
`~/Library/LaunchAgents/local.axis-quiet.plist`. It enables the helper immediately
and at subsequent graphical logins. Add `~/.local/bin` to PATH if needed.

Click the circle with an exclamation mark in the menu bar and choose
**Open Accessibility Settings…**. Enable `axis-quietd`. If it isn't listed,
choose **Show Helper in Finder** and drag the highlighted file into the
Accessibility list. Axis Quiet checks for permission every few seconds.
If you upgraded from an ad-hoc build and the switch is already on, remove
the old entry with the minus button and add the installed helper again.
This one-time step associates Accessibility access with the signed helper.

### Signing and updates

On first install, the installer creates a self-signed **Axis Quiet Local
Signing** identity in your default user keychain. It imports the private key
as non-exportable through an in-memory pipe and leaves system trust settings alone.
The installer enables Hardened Runtime and rejects unexpected entitlements. When Keychain asks
whether `codesign` can use the key, choose **Allow** for the install you
started. Only install source you trust.

Rerun `./install.sh` to update. The installer signs the staged binary with
the same certificate and identifier and checks it against the previous
signature before stopping the agent. This lets macOS recognize updates even
when the executable changes. Keep the original key in your keychain.
If it is unavailable, the installer stops before replacing the signed helper.
The signing identity can preserve Accessibility permission across updates.
Review changes before upgrading and avoid granting permanent Keychain approval.
Development builds from `make check` do not use this identity.

## Control

Click the Axis Quiet menu bar icon to see the current status. A crossed-out
hammer and sickle means auto-close is active. A plain window means the helper
is waiting for the VPN. A pause icon shows when auto-close is suspended.

- **Open Axis for 5 Minutes** starts a fresh five-minute pause and opens the client.
- **Pause for 5 Minutes** leaves the client as it is.
- **Resume Auto-Close** ends the pause early.

For a longer pause, use Terminal. These commands control the entire login
agent, so the menu bar icon disappears while it is stopped. The command-line
status reports whether the agent is loaded, including during a timed pause.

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
and login agent. It leaves logs, previous-version backups, and the signing
identity in place for reinstalling. To retire the identity permanently,
remove **Axis Quiet Local Signing** and its key in Keychain Access. Also remove
`axis-quietd` in System Settings → Privacy & Security → Accessibility. Review
and delete retained backups and logs under `~/Library/Application Support/AxisQuiet`
if no longer needed. Pausing the agent does not revoke permission.

## How it works

`Sources/main.swift` uses workspace and Accessibility notifications to detect
when the Axis UI starts, activates, unhides, or creates a window. It presses
the window's Accessibility close button for bundle ID `com.axissecurity.client.ui`.
It retries after 10, 40, and 120 milliseconds to handle delayed window creation.
Each attempt checks the pause, Accessibility permission, and whether macOS
reports exactly one enabled VPN named `axis`, with provider
`com.axissecurity.client`, as connected. A three-second
timer also checks for connection changes so the sign-in window can close
after connecting even if Axis never reactivates. The helper verifies the UI process against Axis Developer ID team
`H8P3P53Q9W`. It skips multiple windows, nonstandard windows, modal dialogs,
direct child sheets and missing required Accessibility metadata. An alert drawn
inside a normal web view may still look like the main window. Pause before
signing in or troubleshooting. Accessibility itself grants broad control over
other apps. These checks are implemented by the helper.

The menu activates a verified running UI or checks the signature of the
launcher in `/Applications/Axis Security` before opening it. If verification
fails, it pauses so you can open Axis manually. Activating a running app may
not recreate a closed window.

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

This compiles the helper and key importer, tests the pause, window, identity
and VPN checks, type-checks the plist generator, and checks shell syntax without changing the running installation.

For an optional signing integration test, run `sh Tests/signing.sh`. It
creates a temporary keychain, signs two different binaries, checks that
their signing requirements match, and removes the test keychain. Approve
the test key requests when prompted.
