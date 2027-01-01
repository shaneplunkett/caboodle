# Workstations

The desktop, the Deck, the mini and the MacBook all import
`modules/workstation`. The desktop and the Deck add
`modules/workstation/nixos`, and the Macs add `modules/workstation/darwin`.
The [code guest](../pve/code.md) imports it too, with only the locale and
nix-ld from `modules/workstation/nixos`.
This is what holds for all of them. Each has its own doc too:
[desktop](../desktop/README.md), [Deck](../deck/README.md),
[mini](../mini/README.md) and [MacBook](../macbook/README.md).

## Switching by hand

`nrs` switches whichever machine it runs on to GitHub's `main`, then
refreshes every open fish shell. It passes `--refresh`, because nix
otherwise reuses a fetch for up to an hour and switches to a stale `main`.
On a Mac it finds the host by matching the hostname against each darwin
host's `networking.hostName`.

`nrs --local` switches from the checkout at `~/Projects/personal/caboodle`
instead, which Home Manager sets as `NH_FLAKE`. Flakes only see tracked
files, so `git add` new ones first.

`nrs`'s list of Macs is generated from the hive, so adding a Mac changes
every workstation's home-manager generation.

### The inputs token

The private flake inputs come from GitHub, and Nix reads the token for them
from `~/.config/nix/access-tokens.conf`, which Home Manager's `nix.conf`
includes. The file is plain text that only you can read, the way `gh` keeps
its login. Without it, a switch fails with a 404 on the first private input.
On a new machine, or the Deck:

```sh
(umask 077; mkdir -p ~/.config/nix
 printf 'access-tokens = github.com=%s\n' "$(rbw get github-inputs-token)" > ~/.config/nix/access-tokens.conf)
```

## Switching a Mac

The MacBook's switches, and a new Mac's first one, happen on the Mac. Build
as `shane` and only elevate for the switch. Root has no inputs token, so
`sudo darwin-rebuild switch` fails with a 404 on the first private input.

```sh
nh darwin switch github:shaneplunkett/caboodle -H <host>
```

or, without nh:

```sh
nix build --out-link /tmp/system github:shaneplunkett/caboodle#darwinConfigurations.<host>.system
sudo nix build --no-link --profile /nix/var/nix/profiles/system /tmp/system
sudo /tmp/system/sw/bin/darwin-rebuild activate
```

A local checkout works the same way with `.` in place of the GitHub URL. A
new Mac's first switch asks for a password, since the passwordless sudo
rule arrives with it.

Once a merge's `darwin` run is green, the [mini's
runner](../mini/README.md#the-runner) has pushed that commit's closure, so
switching to it only downloads. Switch before that and the Mac builds what's
missing, then won't look on the cache for those paths for an hour
([the gotcha](../pve/cache.md#gotchas)).

`-H` names the node because a Mac's hostname isn't its node name. That's
also why `colmena apply-local` doesn't work on a Mac: it matches the node
name against the hostname.

## The default browser on a Mac

macOS asks before it changes the default browser, and only a click on the
screen answers it. A login agent asks for Ardia on every Mac, so the first
switch pops that box up: click "Use Ardia". On the mini that means over
Screen Sharing. Once Ardia is the default the agent does nothing, and if
you turn it down it asks again at the next login.

## Asking a host what it runs

Every host in the hive knows the commit it was built from:

```sh
ssh plex nixos-version --configuration-revision    # any NixOS host
ssh mini darwin-version --configuration-revision   # the mini or the MacBook
```

A switch from a checkout with uncommitted changes prints `<commit>-dirty`,
which means that commit plus edits that were never committed. "Unknown" and
an exit code of 1 mean the host last switched before this was set, or from a
source with no revision, like a plain directory or a tarball.

The revision is part of the closure, so building a different commit changes
every host's system, even when nothing else did, and switching to it is a
new generation. On NixOS that reloads dbus-broker, and on the desktop and
the Deck it also restarts polkit and accounts-daemon, which read the system
path.

## The store as the cache

A merge builds the desktop and the Deck on the runner and pushes both closures
to the [cache](../pve/cache.md), so neither compiles what the runner already
built. `nrs` on the desktop still evaluates locally, and the result is the same
derivation the runner built, whether it's evaluated from GitHub or a checkout,
as long as the commit matches. The Deck doesn't evaluate at all:
[its recipe](../deck/README.md#switching) reads the closure's name off the
cache. The Macs pull from the same cache: the mini builds every darwin closure
on a merge and pushes them, so the laptops fetch instead of building.

Three things make `nrs` compile anyway, and only the first costs real time:

- **The run hasn't pushed yet.** Wait for the push step before `nrs`. Nix
  remembers a miss for an hour, so one that runs too early keeps compiling for
  that hour even after the push lands. The weekly bump is the expensive case.
- **`main` moved on a docs-only merge.** That has no run, and the revision is
  part of every closure, so `nrs` builds the handful of small derivations that
  hold it. Everything else comes from the cache.
- **The cache is down.** `fallback` builds what no other cache has, as
  [the cache's doc](../pve/cache.md#when-its-down) says.


## AI privacy and rollback

Training follows the account, not the machine. On a personal account,
[ChatGPT Data controls](https://chatgpt.com/#settings/DataControls) has
"Improve the model for everyone" for chat and Codex.
[Claude privacy](https://claude.ai/settings/privacy) has "Help improve
our AI models" for chat and Claude Code. Neither switch stops operational
telemetry. See [the audit](../research/2027-01-01-ai-client-telemetry.md)
for what the CLI settings cover.

After switching, start a fresh process. Check a harmless turn in each CLI,
both Claude profiles in T3, and chat, sign-in and a connector in each
desktop app. Use disposable files. Both Claude Code profiles explicitly
disable [Remote Control](https://code.claude.com/docs/en/remote-control).
T3 starts the CLI directly and doesn't need the phone or web relay.

Blocky has two independent groups. If sign-in starts looping, try pausing
`claude-sift`. For problems with the two Datadog intakes, try
`claude-diagnostics`. The latter only applies to the LAN addresses of
the desktop, code and mini, but covers **every** app at those addresses.
The Sift rule applies to every client using Blocky.

To test one group for five minutes on both resolvers without pausing ad
blocking, run this from code. If the problem clears, revert the offending
rule by PR. Allow for cached DNS answers before retesting.

```sh
group=claude-sift
for host in dns1 dns2; do
  ssh "root@$host" "curl -fsS 'http://127.0.0.1:4000/api/blocking/disable?groups=$group&duration=5m'"
done
```

For a CLI regression, revert the relevant setting and switch again.
The work Claude and Codex configs are merged into writable files. Removing
a managed key doesn't undo the last write. Restore its previous value in
the relevant profile too. Don't roll back the desktop app to change a CLI
setting.

## The work Claude

`ccw` and vex-code's Work provider both run Claude Code with `~/.claude-work`
as its config directory, so work has its own login, `CLAUDE.md` and history.
None of the personal context or hooks live there. On a Mac the login sits in
a keychain entry named after that path, so the alias and the provider have to
keep the same one. Home Manager creates `CLAUDE.md` empty and then leaves it
alone, because this repo is public and work instructions don't belong in it.

Its skills are the `princess` folder of `ai-skills`. A skill added there
reaches the work Claude with the next bump, and one in `personal` or from
upstream doesn't.

## Claude Code plugins

A plugin is a flake input linked into `skills/` in the config directory:
`programs.claude-code.plugins` in `ai/cc` for the personal Claude, and a
`home.file` in `claude-work.nix` for the work one. Paper's comes in that way,
and Saturday night's lock file update moves it.

Don't declare a new one with `extraKnownMarketplaces` and `enabledPlugins`.
A vex-code session clones the marketplace and records the plugin as
installed, but never copies its files into `plugins/cache`, so the plugin
looks enabled and nothing loads. `claude plugin install` does the copy. The
Codex plugin is still declared that way.

## Homebrew on the Macs

nix-homebrew owns `/opt/homebrew`, and `onActivation.cleanup = "uninstall"`
removes any cask or formula that isn't declared. Anything that should stay
has to be declared.

Renovate updates the Homebrew taps. A switch uses those taps to upgrade
installed apps, including ones with their own updater. It doesn't turn
those updaters off or roll apps back on a Nix rollback.

Tailscale is one of those apps, not the hive's daemon. Switch the mini
over the LAN so a Tailscale upgrade can't drop the SSH connection.

## Wallpapers

The wallpapers are the `shaneplunkett/wallpapers` repo on GitHub, a flake input read
from the store. The desktop's Noctalia rotates through it, and the MacBook
links it to `~/Pictures/Wallpapers` for System Settings. The Deck and the
mini don't get it, since neither imports a desktop shell. Adding one is a push to that repo, then
`nix flake update wallpapers` here, or Saturday night's lock file update. The input is
shallow, so the history of culled images never lands in the store. Anything
under 3840 wide is stretched on the desktop's 4K screen, so look at those
at full size before adding them.

## Emulation

The desktop and the Deck share `modules/workstation/nixos/emulation.nix`, so
they run the same emulators against the same folder layout. Each host sets
`homelab.emulation.root`, and `~/Emulation` links to it: the NAS's `games`
share on the desktop, the SD card's `Emulation` folder on the Deck, so the
Deck plays offline. Each of `roms`, `saves` and `bios` has a folder per
system: `gb`, `gbc`, `gba`, `nds`, `psp`, `switch`, `n3ds`, `psvita` and
`wii`.

Emulators rewrite their own settings files, so Nix doesn't own those.
Home Manager links each emulator's save folder and keys into `~/Emulation`
instead, and the rest stays settable in the emulator's menus.

- RetroArch plays Game Boy, GBC and GBA through Gambatte and mGBA, and DS
  through melonDS DS. It has one saves setting, so a content-directory
  override per core and system (`config/<core>/<system>.cfg`) sends a game
  from `roms/gba` to `saves/gba`. It names saves `.srm`, which is the same
  bytes as a cart dump's `.sav`, so a dump needs renaming to load.
  RetroArch's shared autoconfig has no profile for Steam's virtual pad
  (`28de:11ff`, what a game launched from Steam sees), so the module adds
  one alongside the shared profiles.
- PPSSPP plays PSP. Its default map expects the shoulders on button codes
  its SDL driver never sends (it sends 192 for R and 193 for L), so every
  switch sets `L` and `R` in `controls.ini`, through `emulator-controls.py`.
  PPSSPP saves that file when it quits, so it has to be closed during the
  switch.
- Eden and Ryubing both play Switch, since a game that breaks on one often
  runs on the other. Their saves have different layouts, so `saves/switch`
  has a folder for each. Both read `prod.keys` and `title.keys` from
  `bios/switch`. Firmware installs from `bios/switch/firmware-*` through
  each emulator's menu, and updates and DLC live in `roms/switch/updates`.
  Eden files each save under a user profile's ID, and a fresh install
  makes a new profile, so it calls the copied saves orphaned. Copying
  `nand/system/save/8000000000000010/su/avators/profiles.dat` from a machine
  that already has the saves gives it the same profile.
  The keys and firmware come from Shane's own Switch: Lockpick_RCM writes
  the keys to its SD card, and nxdumptool's "dump system update" sends the
  firmware over USB.
- Azahar plays 3DS and reads `bios/n3ds/boot9.bin`. Its saves, and Vita3K's,
  aren't linked yet, since neither has been tried with these games.
- Dolphin plays Wii. The games come off the Wii's USB Loader drive as it
  lays them out, a folder per game named `Title [ID]`, so the Wii parser
  takes the title from the folder, not the file. A game over 4 GB is split
  into `.wbfs` and `.wbf1`, and Dolphin joins them as long as they share a
  folder. Its saves stay in its own NAND for now, since it hasn't been
  tried with these games.
- Steam ROM Manager puts the games in Steam, with a parser per system.
  Home Manager rewrites its `userConfigurations.json` on every switch, so a
  parser change goes in the Nix, not the app. Run it after adding games,
  with Steam closed. It fetches its presets from GitHub's API without
  signing in, which allows 60 calls an hour per home connection, and it
  shows "fatal error" when that runs out. `curl api.github.com/rate_limit`
  shows when it resets.
- The saves on the NAS and on the Deck are separate copies, so copy them
  across by hand until something syncs them.
- The rule in `emulation.nix` gives the logged-in user the Switch in
  nxdumptool's USB mode (`057e:3000`), so `nxdt_host.py` runs without sudo.
- It ships as a udev package named `70-…` instead of `extraRules`, which
  lands in `99-local.rules`. systemd's `73-seat-late.rules` applies
  `uaccess` before that, so a tag added there does nothing.

## Gotchas

- `nixvim` keeps its own nixpkgs pin. Upstream tests against one revision,
  and following ours breaks `vimPlugins`.
- codex and claude-code come straight from `llm-agents`' outputs, as do the
  ChatGPT and Claude desktop apps on Linux, so they match Numtide's cache.
- The project-packages overlay reads the system from `prev`, since going
  through `final.stdenv` recurses.
- `sesh` builds with Go 1.26. Its build runs mockery, and mockery 3.8.0
  can't read Go 1.27's export data.
- `rbw` is held at doy's 1.15.0, the last release from its author. On 1 Dec
  2026 nixpkgs moved the package to `TimotheFCN/rbw-ng`, a fork then nine
  days old with one maintainer, because doy's had gone a year without a
  release (`doy/rbw#338`, nixpkgs `#594969`). It holds the vault's keys, so
  it stays on the code it was until the fork has a track record or doy names
  a successor. Dropping the override in `pkgs/overlays.nix` takes nixpkgs'
  again.
- The download tuning in `nix-settings.nix` keeps a full flake update from
  turning into a machine-wide resource spike.
- The login shell stays bash on Linux and zsh on macOS, so agents and
  scripts get a POSIX shell, and an interactive one hands over to fish.
  `-c` commands, `nix develop`, `nix-shell` and a shell started from fish
  stay put. `nix develop` applies its environment after the rc file, so
  handing over would lose it. A direnv environment is already exported
  (`DIRENV_DIR`) and survives the exec, so that one does hand over.
- Home Manager merges vex-code's settings into `~/.t3/userdata/settings.json`
  instead of replacing the file, so a provider taken out of the Nix stays
  there until it's deleted by hand.
- The SSH aliases reach each machine by its MagicDNS name and set
  `HostKeyAlias` to the short name, so `known_hosts` keeps one key per
  machine however `HostName` is spelt.
