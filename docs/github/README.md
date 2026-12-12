# GitHub

`github.com/shaneplunkett/caboodle` is `origin`. Changes land through pull
requests filed with `gh`, and the [mirror](../pve/mirror.md) keeps a bare
clone of every repo on the account at home in case GitHub goes.

## The check

`.github/workflows/check.yml` runs `scripts/check.sh` in the flake's dev
shell through `shaneplunkett/workflows`' shared check. `main`'s ruleset
requires `check / check` and nothing else: no review, and no rule that a
branch be up to date with `main`, so a pull request that went green stays
mergeable after something else lands.

The required check is what makes auto-merge wait. GitHub merges an
auto-merge pull request as soon as nothing required is pending, so without
it Renovate's pull requests would merge before the check had run.

The check pulls the dev shell from cache.nixos.org and keeps what it had to
compile (the colmena fork, unfree terraform, agenix) in GitHub's Actions
cache through `nix-community/cache-nix-action`, keyed on the lock file and
the Nix files. A run with nothing changed takes about half a minute; a lock
bump restores the previous cache and compiles only what moved, so a nixpkgs
that moves terraform still costs a few minutes once. The purge that keeps
the cache inside GitHub's 10 GB needs `actions: write`, which is why the
caller grants it. The shared workflow's README has the rest.

## Updates

Renovate opens two pull requests on Saturday night, nobody is asked to
review them, and both merge themselves once the check passes. One holds every
dependency update. The other is lock file maintenance, which runs
`nix flake update` and so moves every input that isn't pinned in
`flake.nix`; Renovate never groups it with anything else. The check builds
nothing, so a bump that breaks a host merges anyway and turns
[the deploy job](../pve/runner.md#the-deploy-job) red on the merge commit.
Revert it then. The `flake-update` skill still triages a lock file change
when asked, usually after it has landed.

`ai-skills` doesn't wait for Saturday. Each push to its `main` dispatches
`.github/workflows/ai-skills.yml` here as the App, which bumps only that
input on `update/ai-skills`, opens the pull request as the App and turns on
auto-merge. Auto-merge only goes on the pull request that run opened or
refreshed, at the commit it pushed: the update hands both to the merge job,
so nothing is looked up by branch name. A fork can name its branch
`update/ai-skills` too, and `main` asks for no review. The review happened in
`ai-skills`, so a bad skill is fixed by reverting it there, and the next
push carries the revert over. The dispatching workflow lives in the
`ai-skills` repo and needs the App's `APP_CLIENT_ID` and `APP_PRIVATE_KEY`
in that repo's Actions secrets too.

## Renovate

`.github/workflows/renovate.yml` runs Renovate as the App from a hosted
runner, every day from 10:47 UTC: 21:47 in Melbourne's summer, 20:47 in
winter. GitHub starts a scheduled run hours after its cron, up to eleven and
a half in the first month, which put one start at 9:16 the next morning. So
the window Renovate opens pull requests in is Saturday from 8pm through to
Sunday noon, Melbourne time: wide enough that a Saturday run that late still
lands inside it, while Friday's lands on Saturday morning and Sunday's can't
start before Sunday night. Only Saturday's run opens pull requests, in
practice early on Sunday morning; the other days refresh one that's still
open. A Saturday run that starts after noon opens nothing, and the workflow
stays green even though that week's two pull requests never appear.
Run workflow on its Actions page runs it now, and ticking `now` there opens
the pull requests whatever the time, which is how to prove the whole chain
by hand. The repo's rules are in `renovate.json`; the global ones are the
`RENOVATE_CONFIG` in the workflow, and the two schedules have to agree.

- It only runs on caboodle (`autodiscoverFilter`), and onboards nothing.
- `renovate.json` extends `github>shaneplunkett/workflows` for the shared
  workflow pins.
- Commits go through GitHub's API (`platformCommit`), so GitHub signs them
  and authors them as `caboodle-agent[bot]`. The App's token also covers
  github.com's tags and releases, so the inputs token isn't needed.
- Its token only reaches caboodle and the private flake inputs, because lock
  file maintenance hands that same token to `nix flake update`. A new private
  input has to join `repositories` in the workflow too, or the lock file pull
  request fails on the input's 404. The run stays green when it does: the
  signs are a `WARN: Error updating flake.lock` line in its log, an "Artifact
  update problem" comment on the pull request, and a lock file that didn't
  move. A weekday run never gets that far, so only Saturday's run, or one
  dispatched with `now`, would show it. A `"dryRun": "full"` run with
  `"force": { "schedule": ["at any time"] }` tests it without writing anything.
- Its token leaves out two things Renovate's docs list. Administration read
  only lets it see classic branch protection, it treats the 403 as none, and
  `main` uses a ruleset, which metadata can read. Checks write isn't held by
  the App at all, and Renovate only reads check runs.
- Renovate's container installs `nix`, `uv`, `pnpm`, Go and Node when a
  lock file needs them.
- Renovate reads a branch's Actions results as check runs, which needs the
  App's Checks permission on private repos. Without it a private branch
  looks pending forever and never automerges.
- Renovate skips any update whose pull request was closed unmerged, and it
  matches them by branch name. The previews it opened while GitHub was the
  forge's mirror all closed unmerged, under `renovate-github/`, which is
  why that prefix went at cutover rather than staying.

### Flake inputs

Lock file maintenance moves every input that's only in `flake.lock`. An
input whose commit is written into `flake.nix` is pinned, and Renovate bumps
it in the dependency pull request instead. To pin one, write it as one of
these, then run `nix flake lock`:

- `github:owner/repo/<commit>`
- `git+https://github.com/owner/repo?ref=<branch>&rev=<commit>` to follow a
  branch, since `github:` won't take a branch and a commit together.

`minimumReleaseAge` is off for pinned inputs, because `git-refs` has no
release dates and the wait would hold every input forever.

Container images need the same kind of rule: only
Docker Hub gives Renovate a release date, so images on `ghcr.io` skip the
wait (`minimumReleaseAgeBehaviour`), and Docker Hub's keep it. Without that
rule a `ghcr.io` image never moves and nothing says so: Home Assistant sat on
2026.10.1 for six weekly runs.

Only the fast movers are pinned: `llm-agents` and the Homebrew taps.
Everything else moves with the lock file, and nixpkgs can't be pinned
anyway, because another input locks its own `nixpkgs` node.

Moving an input between the two without moving its lock means editing its
`original` in `flake.lock` to match the new URL, adding or dropping the
`rev`. Change only `flake.nix` and `nix flake lock` relocks it at the
latest commit.

## GitHub App and inputs token

Both are in Bitwarden and in caboodle's Actions secrets.

- **The App** is `github-app-client-id` and `github-app-private-key`
  (`APP_CLIENT_ID` and `APP_PRIVATE_KEY` in Actions, and agenix for the
  mirror and the runners). It's installed on every repo on Shane's account, with read and
  write on contents, pull requests, issues, actions, workflows and commit
  statuses, and read on checks and Dependabot alerts. Write on administration
  is there for the [runner](../pve/runner.md#registration) alone, to register.
  Renovate, the `ai-skills` bump, `workflows`' `flake-update.yml`,
  `ai-skills`' `ring-caboodle.yml`, the mirror and the two runners mint an
  hour-long installation token from it, and each asks only for what it uses,
  because a token minted without `permissions` inherits all of that and can
  change repo settings or delete a repo. Those are the mints of this App;
  `vex-code`'s release workflows mint from another App's secrets. A new mint
  has to narrow too. Narrowing limits the
  token and not the key: whoever holds the private key can still mint a token
  with everything, on every repo. Pull requests it opens run the check, which
  ones opened with `GITHUB_TOKEN` don't.
  Bitwarden holds the key base64'd, since `rbw` keeps one line:
  `rbw get github-app-private-key | base64 -d`.
- **The inputs token** is `github-inputs-token` (`INPUTS_TOKEN` in Actions),
  a fine-grained token with contents read on vex-brain, nix-config-private,
  ai-skills, noctalia-plugins and wallpapers, for fetching those inputs. A
  new private input has to be added to its repositories, or its fetch fails
  with a 404. It never expires, since it can only read.

To replace the token, regenerate it on GitHub's fine-grained tokens page,
then from `modules/agenix`:

```sh
rbw edit github-inputs-token
printf '%s' "$(rbw get github-inputs-token)" | agenix -e github-inputs-token.age
printf '%s' "$(rbw get github-inputs-token)" | gh secret set INPUTS_TOKEN --repo shaneplunkett/caboodle
```

The workstations read it from `~/.config/nix/access-tokens.conf`
([workstation](../workstation/README.md#the-inputs-token)), so rewrite that
too. The runner takes the new token from agenix at its next
`scripts/deploy.sh runner`, and the mini's within a minute of its next
`scripts/deploy.sh mini`.
