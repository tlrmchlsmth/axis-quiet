# Axis in Podman on Apple silicon

The **☭** menu starts at login. The viewer stays out of the Dock and Command-Tab switcher. Choose **Open Axis** or **Start and Open
Axis** to sign in. Press Command-V in the focused field to paste from the
Mac. Command-W closes the viewer and leaves the session running. When the
last viewer closes, the guest minimizes the Axis window to reduce idle CPU.
Opening the viewer restores windows it minimized. Choose
**Shut Down Axis** to release the guest memory.

For routine use, run `ssh work-host`. The SSH proxy starts the guest when
needed. For a numeric destination routed through the guest Atmos interface,
it connects immediately without a second SSH banner probe. Otherwise it
checks for the destination SSH banner from inside the container.
If the destination is unavailable and no tunnel is present, it opens the
existing private desktop for sign-in. It retries until the destination
responds or you cancel. A network outage can also trigger this prompt.
Your organization controls authentication, MFA and session expiry.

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

## Local installation

This setup uses Homebrew Podman on Apple silicon, an ARM Fedora CoreOS
machine with Apple Intel translation enabled, and the tenant-provided
x86-64 Fedora RPM. It is an experimental compatibility configuration.
Check the RPM source before installing. The image contains the RPM and is
for local use only. No tenant credentials are built into it.

1. Run `Container/prepare.sh` once. It creates the dedicated machine. Keep
   other Podman machines stopped while using it if required by AppleHV.
2. Run `Container/build.sh "$HOME/Downloads/tenant.atmos-agent-version.x86_64.rpm"`
   then `Container/create.sh`. The persistent container holds the Axis enrollment
   and Firefox profile. Removing it discards that state.
3. Run `(cd Container && npm ci --ignore-scripts)`, then
   `Container/build-viewer.sh` and `Container/build-menu.sh`. The viewer uses
   the pinned noVNC package. Keep its bundled license files with the build.
4. Include `~/.ssh/axis_pod.conf` at the top of your SSH config. To retain the
   direct alias, add an earlier `Host work-host-pod` block with
   `ProxyJump axis-pod` and `ForwardAgent no`, then add a `Host work-host` block
   containing `ProxyCommand ~/.local/bin/axis bridge %h %p` and `ForwardAgent no`.
   Put the existing target, username and identity settings in a following
   `Host work-host work-host-pod work-host-direct` block. Substitute your own
   aliases. To make `axis ssh` use this alias by default, run
   `echo work-host > "$HOME/Library/Application Support/AxisVM/ssh-host"`.
5. Run `Container/install-menu.sh`, then
   `launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.axis-menu.plist"`.
   Unload the old Axis Quiet login agent and revoke its Accessibility grant
   if replacing the host helper.

The image requires NET_ADMIN and /dev/net/tun in the isolated network namespace.
No ports are published. Only an empty host directory is specified as a VM
mount. The guest browser handles sign-in. Host network and DNS
settings are unchanged. The previous host VPN installation is independent.

## Checks

Run `Container/control status`, `ssh axis-pod`
and `podman machine ssh axis-pod 'cat /proc/sys/fs/binfmt_misc/rosetta'`.
The SSH command is restricted to displaying guest link state. Check the
cluster separately after login. If the agent cannot start, inspect
`~/Library/Application Support/AxisVM/menu-error.log` and the local container
logs. Treat any logs collected during authentication as private.

Run `make check` for native policy tests, shell syntax and offline bridge
checks. With the guest running, use `Container/test-display.sh` for overlapping
viewer sessions with simulated windows and `Container/test-paste.sh` for
Command-V into an isolated GTK password field after building the viewer.
