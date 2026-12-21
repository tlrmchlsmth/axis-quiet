# Axis Quiet

Use Axis for selected SSH connections and CLI tools on Apple silicon. The
Linux client runs in a dedicated Podman machine. The Mac menu and viewer
need no Accessibility permission.

## Install

Install Homebrew Podman, Node.js with npm, and Apple's Command Line Tools.
This experimental setup runs a tenant-provided x86-64 Fedora RPM under
Rosetta in an ARM Fedora CoreOS VM. Verify the RPM source and keep the
resulting image private. The VM uses 3 CPUs, 4 GiB RAM and a 14 GiB virtual
disk. Stop other Podman machines first if required by AppleHV.

For a fresh installation, substitute the path to your RPM and run as your
logged-in user without sudo.

```sh
./install.sh "$HOME/Downloads/tenant.atmos-agent-version.x86_64.rpm"
```

Run `./install.sh` without an RPM to update the Mac menu, viewer and CLI
for an already provisioned guest. This keeps the existing image, enrollment
and browser profile. New guests render at 2560 × 1600 with 2× scaling for
Retina displays. The viewer also supports older 1280 × 800 guests. To upgrade
an existing guest display, run the following while the machine is running
and SSH and SOCKS are idle. Restarting briefly disconnects the VPN.

```sh
podman --connection axis-pod-root cp Container/axis-session axis-tunnel:/usr/local/bin/axis-session
podman --connection axis-pod-root restart --time 15 axis-tunnel
```

Add `~/.local/bin` to your PATH to use `axis`.

### SSH setup

Add these blocks before any matching defaults in `~/.ssh/config`. Replace
the example aliases, address, username and identity with your existing SSH
settings. Upgrades refresh the stock jump config. If you customized it,
use `ProxyCommand ~/.local/bin/axis transport` in the `Host axis-pod` block
to count short connections between idle checks.

```sshconfig
Include ~/.ssh/axis_pod.conf

Host work-host
    ProxyCommand ~/.local/bin/axis bridge %h %p
    ForwardAgent no

Host work-host-pod
    ProxyJump axis-pod
    ForwardAgent no

Host work-host work-host-pod work-host-direct
    HostName 192.0.2.1
    User your-user
    IdentityFile ~/.ssh/your-key

Host *
```

To use the automatic route by default with `axis ssh`, run
`echo work-host > "$HOME/Library/Application Support/AxisVM/ssh-host"`.

## Daily use

The **☭** menu starts at login. The viewer stays out of the Dock and Command-Tab switcher. Choose **Open Axis** or **Start and Open
Axis** to sign in. The viewer fits the Axis client and shows the full guest
desktop when a browser or another application window appears. Press
Command-D to force the full desktop and again to resume automatic sizing.
A window opened from the menu stays open. An SSH sign-in window closes
when the requested route becomes available. Press Command-V in the focused field to paste from the
Mac. Command-W closes the viewer and leaves the session running. When the
last viewer closes, the guest minimizes the Axis window to reduce idle CPU.
Opening the viewer restores windows it minimized. Choose
**Shut Down Axis** to release the guest memory.

The arrow on the menu bar icon shows the latest guest status. Hover over
the icon for the status text or choose **Refresh Status** for a new reading.

| Arrow | Meaning |
| --- | --- |
| Gray ↓ | The VPN is off. **Standby** keeps the VM running. **Stopped** means the VM is off. |
| Amber → | Axis is checking, starting or stopping. |
| Amber → | The agent is running without a tunnel. Open Axis to check sign-in. |
| Blue-green ↑ | The guest reports a VPN tunnel. Service access can still depend on routing and authorization. |
| Red ↓ | The agent is offline or the status check failed. |

The menu checks every 15 seconds with a tunnel, every 5 seconds while
waiting for one or recovering from an error, and once a minute in standby
or when stopped. It checks for idle shutdown about once a minute.

### Idle shutdown

By default, the menu uses two deadlines measured from the same idle check.

- After **15 idle minutes**, Axis stops the VPN container. The VM stays in
  standby so the next automatic SSH connection can skip the VM boot.
- After **60 idle minutes total**, Axis shuts down the VM to release memory.
  Choose **Shut Down Axis** or run `axis stop` to do this immediately.

An open SSH connection (even a quiet shell), SOCKS proxy or viewer keeps
both running. Other workloads inside this dedicated machine are outside
the idle check. Keep them on a separate machine.

Use `axis idle` to view or change the limits. The first value controls
the VPN container and the second controls the entire VM. Both are **total
idle minutes**, so `20 90` gives 70 minutes of standby. Use positive whole
minutes (up to nine digits, no leading zeros) or `off`. When both are
enabled, the VM limit must be at least the VPN limit.

| Command | Effect |
| --- | --- |
| `axis idle` | Show the current limits without starting Axis. |
| `axis idle 20 90` | Stop the VPN at 20 minutes and the VM at 90. |
| `axis idle 15 15` | Shut down both at 15 minutes, skipping standby. |
| `axis idle 15 off` | Stop the VPN at 15 minutes and keep the VM warm indefinitely. |
| `axis idle off 60` | Keep the VPN running until the VM shuts down at 60 minutes. |
| `axis idle off off` | Disable automatic shutdown. Manual shutdown still works. |
| `axis idle reset` | Restore the 15 and 60 minute defaults. |

Settings persist in `~/Library/Application Support/AxisVM/idle-minutes`
across restarts and upgrades. The menu applies changes at its next idle
check, normally within a minute. It counts time already idle, so shortening
a limit can trigger shutdown at that check. Changing limits does not
restart a stopped container or VM. Invalid commands leave settings intact.
If the file is malformed, automatic shutdown pauses until you repair it
with `axis idle reset` or set new limits.

### Automatic SSH wake-up

Run `ssh work-host` to wake the VM automatically. The menu starts the guest
independently of the terminal, gives the saved session time to reconnect
and opens the viewer if sign-in is needed. Allow time for startup when
configuring SSH timeouts. Your organization controls session expiry and MFA.

The automatic bridge checks that Linux routes the destination IPv4 address
through `atmos` before connecting. For hostnames it uses the first IPv4
address resolved inside the guest. If the tunnel exists but the route
doesn't appear, the connection fails. This check applies at connection
time only. The manual jump and SOCKS paths follow normal guest routing.

The viewer uses a bundled noVNC client and a private socket pair over
Podman's authenticated exec channel. It opens no VNC listening port, needs
no viewer password and does not use Accessibility. Only Command-V reads
the Mac clipboard. Plain text travels to GTK on stdin and the guest clears
the temporary clipboard after about one second. A guest app can read the
text during that time. No guest clipboard changes are sent to the Mac.

**Agent running** means both client processes are alive. **Tunnel present**
means Linux reports a TUN device. Neither proves that Axis authorized the
session or that a particular service is reachable.

The agent runs without a systemd resolver and uses `/sbin/resolvconf` from
`openresolv` to install its DNS settings. If the tunnel repeatedly appears
and disappears after login, verify this executable is present. Check the
destination with `ip route get` inside the container. A working host VPN can
make an SSH check succeed through `eth0` even if the guest tunnel failed.

## Connecting

Use `ssh work-host-pod` for the manual jump route or `ssh work-host-direct`
for the original direct route. Run `axis help` for optional CLI controls. The jump connection uses the separate host key pin and SSH identity
under `~/.ssh/axis_pod_known_hosts` and `~/.ssh/axis_vm`. The cluster key stays
on the Mac. The guest SSH server only listens on guest loopback. Podman
executes socat inside the container to carry the SSH connection.

Choose **Start SOCKS** for tools that accept a proxy, then use a command such
as `curl --proxy socks5h://127.0.0.1:1080 https://your-service.example`.
The proxy is available to local processes without authentication until stopped.
Use proxy-side DNS. The VPN's own routing policy applies. Traffic can use the
guest's normal route when the VPN disconnects. This is not a kill switch.

The image requires NET_ADMIN and /dev/net/tun in the isolated network namespace.
No ports are published. Only an empty host directory is specified as a VM
mount. The guest browser handles sign-in. Host network and DNS
settings are unchanged. The previous host VPN installation is independent.

## Uninstall

- **Previous Mac window helper** — run `./uninstall.sh --legacy` to unload
  its login agent and remove its executable, CLI and installed source files.
  Revoke the old helper's permission in System Settings → Privacy & Security
  → Accessibility. Logs, Keychain items, the vendor VPN and the Podman setup
  stay in place.
- **Podman menu and CLI** — close the viewer and choose **Shut Down Axis**
  first, then run `./uninstall.sh`. Remove the SSH blocks you added above.
  The uninstaller preserves the VM, enrollment, SSH keys, configuration
  and logs. Removing the VM separately discards the guest's saved state.

## Checks

Run `Container/control status`, `ssh axis-pod`
and `podman machine ssh axis-pod 'cat /proc/sys/fs/binfmt_misc/rosetta'`.
The SSH command is restricted to displaying guest link state. Check the
cluster separately after login. If the agent cannot start, inspect
`~/Library/Application Support/AxisVM/menu-error.log` and the local container
logs. Treat any logs collected during authentication as private.

Run `make check` to build both Mac executables and test shell syntax, SSH
bridging, idle shutdown and both uninstall modes in isolation. With the guest running, use `Container/test-display.sh` for automatic sizing and overlapping
viewer sessions with simulated windows and `Container/test-paste.sh` for
Command-V into an isolated GTK password field after building the viewer.
