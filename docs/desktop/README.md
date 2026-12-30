# The desktop

The NixOS desktop is a host in the hive like the servers and the mini, but
nothing deploys it. Shane switches it herself, when she's ready. [docs/workstation](../workstation/README.md) covers what it shares
with the Macs.

Monitoring is off, so a powered-off desktop doesn't page anyone. Its logs
still reach Loki.

The hive's Tailscale is off too, because it joins with an agenix OAuth
secret and the desktop's host key isn't one of its recipients. The desktop
enables Tailscale itself, with MagicDNS through resolved. Without resolved,
tailscaled overwrites `/etc/resolv.conf` and fights NetworkManager.
`FallbackDNS` is empty so resolved never goes round Blocky to a public
resolver, and its mDNS is off because Avahi already has port 5353.

## Building here

A merge builds every Linux host on the runner. The desktop builds to check a
change or when the runner is down, and it's also where Shane plays games, so a
build never gets to win against what she's doing. Everything goes through
`scripts/quietly.sh`, which holds one lock per machine
(`$XDG_RUNTIME_DIR/caboodle-build.lock`) so a second build waits rather
than racing the first, runs the command under `SCHED_IDLE` and idle disk
I/O in a scope with `CPUWeight=idle`, and caps that scope at 20 GB so a
runaway evaluation dies before the machine does. The daemon's own builds
run at idle CPU and I/O too, from `nix.daemon*` in
`modules/workstation/nixos`. A hook blocks agents from the bare commands.

```sh
scripts/quietly.sh colmena build --on plex
scripts/quietly.sh colmena apply --on plex
```

A whole-hive evaluation peaks around 15 GB and takes a few minutes, so
build the host that changed. Two at once is what used to take the box down.
`nrs` isn't wrapped: it's Shane's own switch, and the daemon's idle
priority already covers the build half of it.

The desktop's store serves nothing. Every host pulls from the cache; see
[the store as the cache](../workstation/README.md#the-store-as-the-cache).

## Switching

Run `nrs`, which evaluates here, pulls the closure the merge's run built from
the cache, and switches to GitHub's `main`. To switch to unmerged work, `git add`
any new files in the caboodle checkout and run either of:

```sh
colmena apply-local --sudo
nrs --local
```

- Colmena can't deploy the desktop over SSH. Root has no keys there and
  sshd refuses root logins.
- Home Manager is part of the system switch. `home-manager switch` or
  running a generation's `activate` by hand fires its activation hooks
  outside a switch, so only do that when Shane asks for exactly that.
- Switching is passwordless. If it prompts for a password, the sudo command
  it ran didn't match a rule in `modules/workstation/nixos/user.nix`, so
  look at that rather than assuming Shane has to type it.
- A switch doesn't restart PipeWire, WirePlumber or pipewire-pulse, which
  run as Shane's user services, so audio config changes wait for
  `systemctl --user restart pipewire pipewire-pulse wireplumber`. Audio
  drops for a second while they restart.

## Game streaming

Sunshine streams the desktop to Moonlight on the Macs and the Deck, over
the LAN or Tailscale. Its admin UI only answers on the desktop itself, at
`https://localhost:47990`. Give it a unique username and password, since
whoever controls it can pair new clients. Moonlight shows a PIN, which goes
on the UI's PIN page.

Moonlight lists three apps. Desktop streams one physical monitor as it is. Steam
runs `sunshine-stream steam-start`, which makes a headless Hyprland output called
`STREAM` at the client's resolution and frame rate, moves Steam's workspace
onto it, turns the physical monitors off and opens Big Picture fullscreen.
Games then render at the client's size rather than 4K. Quitting the app in
Moonlight runs `sunshine-stream stop`, which puts it all back; only
disconnecting leaves the game running to come back to. If the monitors stay
dark anyway, Super + Shift + M runs the stop from the desk.

GTA VI starts [the game](#gta-vi) directly, without Steam. A 30 fps stream
used to cap the game and its virtual monitor at 30 too, slowing input and
menus. The GTA launcher now sets both to at least 60. Moonlight still gets
the frame rate it asked for. Save and quit the game before changing the
stream rate or resolution. Resume skips the launcher.

At Deck size the game uses its saved upscaling and input settings. Larger
outputs above 1920×1200 by pixel count still use Balanced and enable
keyboard and mouse for that run.

On `STREAM` the game's window opens tiled, though it asks for fullscreen and
a window rule sets it, so the script puts it fullscreen again for the first
few seconds.

Frame generation follows the game's saved setting. The cap counts real
frames, not generated ones.

- Set Moonlight's resolution to Native on each client. Check the bitrate
  too. Moving the slider turns off automatic adjustment until Use Default.
- A game that saved exclusive fullscreen at 4K draws a 4K frame into the
  smaller output and shows its top-left corner. Borderless fills whatever
  output it's on, so use that. Cap the frame rate too: the headless output
  has no vsync, so an uncapped game burns CPU on frames the stream drops.
- Hyprland allows one fullscreen window per workspace, so a game knocks Big
  Picture out of fullscreen and it stays tiled after the game quits.
  `exit_window_retains_fullscreen` hands fullscreen back to the next focused
  window. The stream turns it on and `stop` restores the config's value,
  since at the desk it would fullscreen whatever sits behind a closed video.
- `output_name` matches Hyprland's output names. When none matches, Sunshine
  quietly streams the first output, which is how Desktop gets a monitor. That
  order changes, so Desktop has opened on both DP-2 and HDMI-A-1. If the cursor
  or a window seems to be missing, it's probably on the other monitor.
- Hyprland's config is Lua, so runtime changes go through `hyprctl eval`.
  `hyprctl keyword`, which most shared Sunshine scripts use, does nothing.
- If encoding breaks after a Mesa or kernel update,
  `, vainfo --display drm --device /dev/dri/renderD128` should list
  `VAEntrypointEncSlice` for H.264, HEVC and AV1. `renderD128` has to stay
  the discrete GPU; the iGPU is `renderD129`.
- Away from home, Tailscale needs a direct path or the stream goes through
  a DERP relay, which is too slow for it: Moonlight goes blocky and warns
  about a slow connection, and `tailscale status` shows `relay`. A phone
  hotspot's carrier NAT can't hole-punch, so the gateway forwards
  tailscaled's UDP port to the desktop. Only the desktop gets one; other
  hosts that need a direct path get their own port.
- HDR needs KMS capture and `cap_sys_admin`, which this setup avoids, so
  it's unproven here.

## GPU crash dumps

The desktop saves AMDGPU crash dumps by itself. Each one gets a directory
under `/var/lib/amdgpu-crash-dumps/`, and a `.partial` dump means the
capture didn't finish. Nothing is uploaded, but review them before sharing.

Proton logs aren't collected. Set the game's Steam launch option to
`PROTON_LOG=1 %command%` to get one.

The collector only runs when a dump appears, so an inactive template is
normal. To check on it:

```sh
systemctl cat amdgpu-dump@.service
journalctl -b -u 'amdgpu-dump@*' --no-pager
ls -l /var/lib/amdgpu-crash-dumps/
```

The kernel's dump expires after about five minutes and doesn't survive a
reboot, and a hard lockup can stop the capture altogether. The tests use
fixtures, so the first real crash is the only end-to-end test.

## Lighting

The OpenRGB server holds the RAM, motherboard, GPU and monitor lights, and
Home Assistant drives them through its OpenRGB integration, so they can join
the desk scenes. Only the Home Assistant host can reach the server's port,
because the SDK has no authentication. The integration lives in Home
Assistant's UI: add OpenRGB with the desktop's LAN address and port 6742.

Home Assistant owns when the lights are on. A reboot or suspend puts the
RAM back on its rainbow, and Home Assistant only guesses the lights' state,
so an automation that sets them when they come back from unavailable is
what catches it.

- The Kingston RAM has no Off mode, so off is Direct and black.
- The ASRock board ignores colours but obeys off.
- The monitor's logo is dim, so check it with the room dark. It only
  listens with Aura Sync on in its own menu. Powering the monitor off, or
  the KVM switching away, re-enumerates its USB hub and gives the logo a
  new hidraw node, so a udev rule restarts the server when it comes back.
  Detection only reads the RAM, GPU and board, so the restart leaves them
  as they were.
- The cooler's white light isn't on any controller, so nothing here
  switches it.
- The OpenRGB GUI runs as Shane and talks to the same server, so changes
  there don't fight Home Assistant's.

## Stream Deck

OpenDeck drives the Stream Deck +, and its dials turn the volume of
PipeWire channels: Game, Music, Browser and Chat are virtual outputs that
play into the default device. There's no System channel, because System is
the default device itself, so anything not sent to a channel lands there.
Shane moves an app onto a channel from Noctalia's mixer, and WirePlumber
remembers that app's channel from then on.

- Never make a channel the default output. Each channel plays into the
  default, so a channel there would play into itself.
- Chrome plays every tab and PWA through one stream, so a YouTube PWA and
  a tab can't go to different channels.
- OpenDeck owns `~/.config/opendeck`: profiles, plugins and their
  layouts. Its backup button zips all of it. The touch strip's background
  and dividers are edits to the PipeWire plugin's `layouts/volume.json`,
  so a plugin update resets them.
- systemd's `70-uaccess.rules` gives the deck to the logged-in user, so it
  needs no access rule of its own.
- OpenDeck lists USB devices once, at launch, so it never finds a deck that
  was unplugged at the time. The deck hangs off the monitor's hub, so that
  happens whenever the hub is off. A udev rule restarts OpenDeck when the
  deck appears. Once a release includes
  https://github.com/nekename/OpenDeck/pull/567, the rule and
  `opendeck-reconnect` can go.

## GTA VI

`pkgs/pengvin` builds PengVIn, which runs the game natively on Linux, and
the patched RADV it needs. The game itself isn't in the repo. Its path is in
`~/.config/PengVIn/config.toml`, which PengVIn's menus write to, so Nix
leaves that file alone. Saves are in `~/.local/share/PengVIn/saves`.

- The commit is pinned in the package rather than a flake input, so the
  weekly lock update can't change the version under a playthrough. To
  bump it, change `rev`, `version` and the two hashes in `default.nix`, then
  match `tag` and `rev` in `radv.nix` to `TAG` and `COMMIT` in
  `crates/pengvin-core/src/mesa.rs`. The build fails if they don't match.
- PengVIn normally compiles its driver into `~/.local/share/PengVIn/deps`.
  Here Nix owns RADV, so `pengvin setup mesa` checks the driver instead of
  rebuilding it. The package runs that check with `--dry-run` at build time.
- PengVIn shares a Mesa patch between AMD and NVIDIA. The build uses
  PengVIn's own Rust code to pick the RADV flags and the AMD part of the
  patch for the stamp. The shader cache keys off a separate build ID,
  which also excludes the paths in `WITHOUT_SHADERS` in
  `apps/pengvin/src/setup/mesa.rs`. A different ID means compiling every
  shader again.
- The save picker and the other pop-ups are separate windows. Tiled, one takes
  the game out of fullscreen and the game doesn't go back, so Hyprland floats
  them. They have no app ID, so the rule matches their titles, and a new
  pop-up after a bump may need adding.
- AMD's FSR libraries aren't packaged. PengVIn downloads them into `deps`
  the first time.
- `pengvin run --dry-run` prints the settings and any problem without
  starting the game.

## Emulation

The emulators, and where their games and saves live, are shared with the
Deck; see [docs/workstation](../workstation/README.md#emulation). Here,
`~/Emulation` is the NAS's `games` share.

## Gotchas

- nh's weekly clean deletes old generations, so the boot menu can only roll
  back as far as the last clean.
- NixOS modules get `palette` and `typography` from
  `modules/workstation/nixos`, and `shell` from the host file, as module
  arguments. A module can take them as function arguments but can't use
  them in `imports`, since module arguments aren't known yet when imports
  are resolved.
- Noctalia keeps its own nixpkgs pin, so it matches its Cachix cache
  instead of building here, and tracks upstream's `cachix` branch, which
  trails main to the newest commit their CI has cached. Hyprland comes from
  our nixpkgs, so the NixOS cache has it.
- `noctalia-plugins` is only a source tree. Noctalia reads its `plugins/`
  directory as a path source, so shipping a plugin change is
  `nix flake update noctalia-plugins`.
- A newly installed app's icon shows as a magenta checkerboard in Noctalia
  until the shell restarts: `kill` the quickshell process, then
  `hyprctl eval 'hl.exec_cmd("noctalia-shell")'`.
- Paper runs on the Electron its deb bundles, patched for NixOS, not on
  nixpkgs' Electron the way Linear does. Paper picks its servers by whether
  it's a packaged app, and run unpackaged it signs in to their staging
  servers. Agents reach Paper through its remote MCP server in T3's list,
  not through the app, so it doesn't need to be open for them.
  Bump it with `nix run .#nixosConfigurations.desktop.pkgs.paper-desktop.updateScript`.
- Wispr Flow is Wispr's own AppImage, wrapped rather than installed by
  their script. Its updater only replaces
  `~/.local/share/wispr-flow/WisprFlow.AppImage`, so the wrapped copy stays
  on the pinned version. Bump it with
  `nix run .#nixosConfigurations.desktop.pkgs.wispr-flow.updateScript`, which
  refuses a release feed that Wispr's release key didn't sign. Flow's
  shortcut picker can't see mouse buttons on Hyprland, so holding the back
  button (`mouse:275`) calls its D-Bus `Start` and `Stop` instead. Its status
  window is transparent, and Hyprland's border, blur and shadow would turn
  it into a blank panel, so the module turns those off for it. Flow runs on
  XWayland, and `force_zero_scaling` may draw it at 1x on the 1.5x screen.
- `gvfs` uses the plain package. COSMIC Files mounts drives and network
  shares through GIO, and the module's default is GNOME's build with
  online accounts, which it doesn't need.
- gnome-keyring is the Secret Service for apps and for Noctalia's own
  credentials. greetd's PAM stack includes `login`, which unlocks the
  keyring with the login password, so gcr's prompt only appears if that
  unlock fails.
- `at-spi2-core` is on for T3 SnapShots' "Include app text". Without it
  NixOS sets `NO_AT_BRIDGE=1` and apps publish no text.
- After a boot or replug, the Wave:3's first mute press reaches the
  computer and PipeWire mutes `Elgato Wave 3 Mono`, but the unmute press
  doesn't, so the mic stays muted while its light shows live. Unmuting
  that source in the mixer fixes it, and from then on the button mutes and
  unmutes inside the mic until the next replug. Unmuting from the computer
  before the first press doesn't help, since the mic only hands the button
  over once the computer answers its mute. Replugging resets the mic, but
  OBS doesn't reconnect a capture source whose device went away, so OBS
  needs a restart after it.
