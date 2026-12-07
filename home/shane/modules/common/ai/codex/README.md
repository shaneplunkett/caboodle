# Codex

There's one Codex home, `~/.codex`: the managed context, the skills and
the shared hooks. It's the "Codex" provider in T3 and what a plain `codex`
in a terminal uses, and so does the Codex plugin for Claude Code.

It took over from three. `~/.codex` was Vex's, with `vex boot` on
`SessionStart`. `~/.codex-code` was Code Girly's, whose setup the one home
has now. `~/.codex-bare` was stock Codex. The two spare homes are still on
disk with their session history, and nothing manages them.

`vex.ai.codex.configDir` publishes the directory name for other modules,
such as vex-code.

## Gotchas

- T3 ties a thread to its provider's id, not its name. The one Codex kept
  Vex's id, `codex`, so Vex's old threads carry on with it. Code Girly's and
  Codex Bare's threads still open with their history, and carrying one on
  means switching it to another provider.
- Home Manager merges into T3's `settings.json`, so dropping a provider from
  Nix leaves its entry behind. `retiredProviders` in `../vex-code.nix`
  deletes the listed ids on every switch.
- `config.toml` is merged on every switch rather than linked, so Codex can
  still write its runtime fields into it.
- Codex runs a hook only once it's been approved, and the approval hash covers
  the hook's declaration, its command included. A `/nix/store` command would
  lose its approval on every rebuild that moved it. The app server that T3
  and the Codex app talk to skips an unapproved hook without saying so. So
  each hook's command is a stable link under `~/.local/share/codex-hooks`.
  Editing a script keeps its approval. Adding a hook, changing a timeout or
  matcher, or inserting one ahead of others in the same event needs approving
  again, so open `codex` in a terminal after a switch like that.
- `features.multi_agent_v2` uses the `agents` tool namespace and shows the
  spawn metadata, because GPT-5.6 Sol's reserved `collaboration.spawn_agent`
  schema hides custom agent and model routing. Drop it once
  openai/codex#31814 and #32031 are fixed.
