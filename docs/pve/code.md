# Code

NixOS Incus container on PVE running vex-code's server, so the agents work
here and every other machine is a window onto it. Its size is
`homelab.guest` in `flake.nix`, `terraform/incus.tf` makes it, and the
service is `modules/services/vex-code`.

It's a guest and a workstation at once. It imports `modules/workstation` and
carries Shane's home (`home/shane/homecode.nix`), because the agents need the
same Claude, Codex, skills and hooks the desktop has. The user
is `shane` at `/home/shane`, the desktop's own path, because T3's settings
and threads hold absolute paths.

## How it runs

The server is `t3code.service`, a systemd user unit from Home Manager's
`programs.t3code.server`. `shane` lingers, so it starts at boot with nobody
logged in. It listens on `127.0.0.1` only, and `vex-code-serve.service` has
Tailscale Serve publish it to the tailnet over HTTPS as `code`.

```sh
ssh code systemctl --user status t3code
ssh code journalctl --user -u t3code -f
```

## Signing in

Ingress has no route to it, so it has no `shaneplunkett.com` name and sits
behind no Pocket ID gate. Only the tailnet reaches it, and T3's own pairing
decides who gets in. The desktop and phone apps bring that pairing with them
and couldn't get through oauth2-proxy. `ssh code t3 pair` mints a link for a
new device.

## Reviewing a web change later

The agent tests the change, then stops its own server. **Dev** in the thread's
Project Scripts starts a fresh one in that worktree. T3 owns the terminal,
so a provider's background command timeout doesn't cut the review short.
Settling the thread stops the script. Finishing an agent turn doesn't.

The launcher uses the package manager named in `package.json`, then a
lockfile, then npm. It runs `dev` without installing dependencies. It opens
the loopback URL the app labels **Local** in the thread's browser, so two
worktrees can pick different ports. For apps that print no such URL,
the thread's **Servers** list opens the running server.

The environment default lives in `home/shane/dev-server`. A project's own
script list replaces the defaults. For a custom setup, keep a Dev entry
in that list, choose **Stop this action when the thread settles** and leave
automatic startup off. A preview that needs demo data should seed it on
launch rather than rely on a previous server's memory.

## After a reboot

rbw's agent comes back locked. The hooks that read from it fail until it's
unlocked, from `ssh code` or a T3 terminal:

```sh
rbw unlock
```

The MCP servers keep working, since their tokens are in T3 and not in rbw.

A deploy leaves it unlocked. rbw normally starts its agent as a child of
whatever asked first, which here was T3 or one of its threads, so restarting
T3 killed the agent and locked the vault. `home/shane/rbw-agent.nix` puts a
`rbw-agent` ahead of the real one on the `PATH` that starts a user service
instead. A deploy that changes the service leaves the running agent alone,
so a new rbw is picked up after `rbw stop-agent` or a reboot, and either one
means unlocking again.

## MCP servers

T3 hands the agents their MCP servers, from its own list in Settings, and
Nix declares none. With the gateway on (Settings, Labs), a server that signs
in through a browser is signed in once, in T3, and Claude and Codex reach
it through that. Before, each of them signed in separately.

The list has three layers. A server is added once for the whole machine,
switched on or off. A project can flip that switch for itself, and so can a
single thread. So a server that only one repo wants sits in the list
switched off, with that project turning it on.

A token goes in through a card that an agent pops up with `request_secret`,
and T3 keeps it in `~/.t3/userdata/secrets`. The backup takes that folder
and `settings.json`, so a restore brings the list and its tokens back.

- A card's token can only be used by a thread on the server that asked for
  it. A thread on the mini can't attach a token to a server on `code`.
- A server that runs as a command, like Grafana's, needs its program on the
  `t3code` unit's `PATH`, which is Shane's profile.
  `modules/services/vex-code` installs `mcp-grafana` for that reason, and
  the mini's `vex-code.nix` does the same for its server.
- Home Manager's merge into `settings.json` only wins on the keys Nix
  declares, so a rebuild leaves the list alone.
- The list isn't in Nix yet. It moves there once it has settled.

## Building and deploying from here

The threads run here, so this is where a change gets built to check it, where
the `Plan:` line for a pull request comes from, and where
`scripts/deploy.sh` runs when the runner is down. The other docs were written
when that was the desktop. Where one says a build, a deploy or a plan comes
from the desktop, it comes from here now. The desktop holds the same key and
can still do any of it by hand.

Colmena lives in the flake's `full` dev shell, which direnv loads in the
checkout. Over plain SSH nothing loads it, and `scripts/in-dev-shell.sh`
gives the default shell, which has the gate's tools and no colmena:

```sh
nix develop .#full --command scripts/quietly.sh colmena build --on <host>
nix develop .#full --command scripts/terraform.sh
```

## Backups and restores

The backup takes `~/.t3` and the Claude and Codex folders, which hold the
history and the session files that let an old thread carry on. `~/Projects`
and `~/.t3/worktrees` stay out, because that work lives in git.

T3's databases are never copied live. There are two: `statev2.sqlite` holds
the threads, and `todos.sqlite` holds the todo list. Before each backup,
`VACUUM INTO` writes a consistent copy of each to `/var/backup/vex-code` from
a single read, and those copies are what's kept. `.backup` would start over
every time an agent wrote to the database, and here something always is.

To restore, stop the server, put the folders back, and put each dump where
its database lives:

```sh
systemctl --user -M shane@ stop t3code
restic-homelab restore latest --target /
for name in statev2 todos; do
  install -o shane -g users -m 0644 /var/backup/vex-code/$name.sqlite \
    /home/shane/.t3/userdata/$name.sqlite
  rm -f /home/shane/.t3/userdata/$name.sqlite-wal /home/shane/.t3/userdata/$name.sqlite-shm
done
systemctl --user -M shane@ start t3code
```

[docs/hetzner](../hetzner/README.md) has the rest.

## Gotchas

- **One identity, one server.** `~/.t3/userdata` holds the machine's
  identity and its keys. Two servers started from copies of that folder
  fight over it, so a copy never runs anywhere else while this one is up.
- **The unit copies three settings from the one `t3 service install`
  writes.** The agents share the server's cgroup, and systemd's default
  stops the whole unit when the kernel kills one of them for memory, so
  `OOMPolicy` is `continue`. `KillMode` is `mixed`, so a stop signals the
  server first and only kills what's left once the timeout runs out.
  `Restart` is `always`, so the server comes back after a clean exit too.
- **`shane` has no sudo here, but `~/.ssh` holds Shane's own key.** It's the
  key the desktop and the mini hold, because this is a workstation with no
  screen and its threads do what the desktop's did. That makes a thread here
  root on every guest, this one included, and on PVE and Cube, and it
  decrypts every agenix secret, so `scripts/deploy.sh` and
  `scripts/terraform.sh` run from here. Nothing in Nix carries the key. A
  rebuilt guest gets it copied in by hand, to `~/.ssh/id_ed25519`.
- **Repos under `~/Projects/work` run as Shane's work identity.** The Air's
  `work` module from `nix-config-private` covers a whole machine, and this
  one holds personal repos too, so `hosts/code.nix` imports `workScoped`
  instead. In those repos git uses the work email, signing key and SSH key
  and hides her Nix files, and `gh` reads its login from `~/.config/gh-work`.
  A worktree of one counts wherever it sits. A work repo cloned anywhere else
  gets the personal key, and GitHub answers "Repository not found". Neither
  Nix nor the backup carries the work key or that login. A rebuilt guest gets
  the key copied in by hand, to `~/.ssh/id_ed25519_work`, and
  `GH_CONFIG_DIR=~/.config/gh-work gh auth login` run again.
- **SSH from here goes over the LAN.** The guests run Tailscale with
  `--accept-dns=false`, so a deploy never waits on Tailscale or on the DNS
  guests it's switching. `hosts/code.nix` points each SSH alias at the host's
  LAN address, which is also how colmena finds them from here.
- **Tailnet names still resolve, and only those.** T3 reaches its linked
  machines, the mini and the laptops, by their MagicDNS names. A resolved
  delegate in `hosts/code.nix` sends lookups under the tailnet's suffix to
  Tailscale's own resolver at `100.100.100.100`, which answers whatever
  `--accept-dns` says. Every other name still goes to Blocky over the LAN.
  Without it T3 shows every linked machine as unreachable.
- **Builds can fill the disk between cleans.** The Nix daemon collects
  unused store paths when space runs low during a build. It respects the
  roots that keep each worktree's dev shell alive. The weekly and post-deploy
  runs of `nh clean` leave those roots alone too. Once a worktree is gone,
  the next collection can reclaim what only that worktree needed.
- **nix-ld is on**, from `modules/workstation/nixos/nix-ld.nix`, which the
  desktop shares. T3 downloads Google's prebuilt `chrome-headless-shell` for
  its browser tabs and HTML renders and has no setting for a Nix-built one,
  and the libraries listed there are what it links against. The same switch
  runs prebuilt wheels like ruff's.
