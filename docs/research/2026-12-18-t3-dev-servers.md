# Dev servers in T3 Code

- **Question:** Can you have a look upstream on t3 and see if this is how they expect it to work? or like generally what other people do cause like yeah I dunno. Seems like a thing that maybe already has an opinionated way to handle it
- **Researched:** 2026-12-18, normal

## Sub-questions

1. How does upstream expect a dev server to start and stop? Answered.
2. Can an agent ask T3 to run a saved Dev script on demand? Answered for
   the CLI and agent tools on upstream main at `379b2c99`.
3. What do other projects use? Answered with examples, not a survey.

## Claims

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| Worktree setup | [1](#source-1) | 2026-11-27 | Confirmed |
| Dev on demand | [2](#source-2) | 2026-11-27 | Confirmed |
| Dedicated terminal | [3](#source-3) | 2026-12-14 | Confirmed |
| Stop on settle | [4](#source-4) | 2026-12-16 | Confirmed |
| Automatic settlement | [5](#source-5) | 2026-12-17 | Confirmed |
| Remote previews | [6](#source-6) | 2026-12-15 | Confirmed |
| Remote auto-open | [7](#source-7) | 2026-12-15 | Unconfirmed |
| Provider fixes | [8](#source-8) | 2026-12-12 | Confirmed |
| Agent controls | [9](#source-9) | 2026-12-18 | Confirmed |
| Setup and cleanup | [10](#source-10) | 2026-12-18 | Confirmed |
| Port discovery | [11](#source-11) | 2026-12-18 | Confirmed |
| Idle protection | [12](#source-12) | 2026-12-06 | Confirmed |
| Child server survival | [13](#source-13) | 2026-12-16 | Contradicted |
| Unmerged proposals | [14](#source-14) | 2026-12-18 | Confirmed |
| T3's own Dev script | [15](#source-15) | 2026-12-18 | Confirmed |
| Public examples | [16](#source-16) | 2026-12-14 to 18 | Confirmed |
| Idle-stop request | [17](#source-17) | 2026-11-12 | Confirmed |
| Old guide wording | [17](#source-17) | 2026-12-17 | Superseded |
| Terminal fixes | [18](#source-18) | 2026-12-18 | Confirmed |
| Claude timeout | [19](#source-19) | undated | Confirmed |

### Source 1

The example separates setup on worktree creation, a Dev script with a preview URL and `stopOnSettle`, and cleanup on settlement. Setup defaults to asynchronous. Agent-created worktrees below Full access skip automatic setup.

[Project file](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/t3-json.md#L23-L78) (2026-11-27).

### Source 2

Dev in the example runs on demand from the thread panel, command palette or a keybinding. A local project script works without committing a file.

[Project scripts](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/t3-json.md#L66-L78) (2026-11-27).

### Source 3

T3 gives a script marked `stopOnSettle` its own terminal. It can open a preview after sending the command, which does not guarantee the server is ready.

[Launch code](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/web/src/components/chat/useChatTerminalActions.ts) (2026-12-14).

### Source 4

Settlement closes those terminals and idle shells. Unlike other busy terminals, opted-in scripts do not block automatic settlement.

[Terminal manager](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/terminal/Manager.ts) (2026-12-16).

### Source 5

By default the server can settle a thread after seven inactive days or when its PR merges or closes, even with the app closed. Active work and pending approvals can block it.

[Thread lifecycle](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/thread-sidebar.md#L80-L90) (2026-12-17).

### Source 6

The Servers list opens an existing server. Remote tabs can stream from headless Chromium.

[Browser guide](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/browser.md#L7-L8) (2026-12-15).

### Source 7

The project file guide labels preview URLs desktop only. The remote browser guide and runtime support non-desktop previews, but that does not establish automatic opening on every client.

[Project file](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/t3-json.md#L77-L78), [browser runtime](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/web/src/browser/previewRuntime.ts), [browser guide](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/browser.md#L7-L8) (2026-11-27, 2026-11-19, 2026-12-15).

### Source 8

Upstream fixed dev server loss on Windows and during ACP message reverts. Neither fix documents a way around a provider's background timeout.

[Windows](https://github.com/pingdotgg/t3code/pull/51186), [ACP](https://github.com/pingdotgg/t3code/pull/51292), [release](https://github.com/pingdotgg/t3code/releases/tag/v0.1.16) (2026-12-08, 2026-12-12).

### Source 9

Agents can edit project settings and open an existing port in a preview.
Neither the MCP tools nor the CLI exposed a command to run a saved script
in the current thread. The background wait tool tracks pending work. It
explicitly excludes dev servers.

[Project tools](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/mcp/toolkits/project/tools.ts),
[preview tools](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/mcp/toolkits/preview/tools.ts),
[orchestrator tools](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/mcp/toolkits/orchestrator/tools.ts),
[CLI](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/docs/user/cli.md) (2026-12-18 snapshot).

### Source 10

The server runs scripts on worktree setup and thread settlement. A setup
script can opt into stopping on settlement. The ordinary Dev button takes
a separate path through the client (source 3).

[Setup runner](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/project/ProjectSetupScriptRunner.ts#L532-L594)
(2026-12-18 snapshot).

### Source 11

The port scanner polls roughly every three seconds while retained.
The Servers panel can ask the server to stop a process. Detecting a
listener does not transfer ownership of the process to T3.

[Scanner](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/preview/PortScanner.ts),
[Servers panel](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/web/src/components/chat/ThreadServersPanel.tsx)
(2026-12-18 snapshot).

### Source 12

T3 normally checks for idle session release after two minutes. It keeps
an agent session when it detects a listening server for an attached
thread. This protects against T3 releasing the session, not against a
timeout inside the agent.

[Idle release fix](https://github.com/pingdotgg/t3code/pull/50037) (2026-12-06),
[session manager](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/orchestration-v2/ProviderSessionManager.ts#L1996-L2022)
(2026-12-18 snapshot).

### Source 13

Do not assume a delegated child's server survives the child finishing.
A user reported losing the server, and the proposed fix was still open.

[Issue](https://github.com/pingdotgg/t3code/issues/57276), [proposed fix](https://github.com/pingdotgg/t3code/pull/57803)
(2026-12-16, checked 2026-12-18).

### Source 14

Mobile server controls and agent access to environment settings were
open proposals. The proposal to reserve preview ports per action closed
without merging. None establishes an agent command to launch Dev.

[Mobile](https://github.com/pingdotgg/t3code/pull/45121) (2026-11-28),
[settings](https://github.com/pingdotgg/t3code/pull/41091) (2026-11-22),
[ports](https://github.com/pingdotgg/t3code/pull/21222) (2026-10-18, closed 2026-10-31).

### Source 15

T3's own repository runs setup on worktree creation. Dev runs `vp run dev`
on demand with `stopOnSettle: true`. The server handles settlement even
when no desktop client is open.

[Upstream project](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/t3.json),
[settlement service](https://github.com/pingdotgg/t3code/blob/379b2c99e457084c4ebec8c16f6019bd4f523009/apps/server/src/orchestration-v2/ThreadSettlementService.ts#L1010)
(2026-12-18 snapshot).

### Source 16

These public projects opt their dev scripts into stopping on settlement.
Dates identify the snapshots, not when each feature was introduced.

- [Flowm/satvis](https://github.com/Flowm/satvis/blob/efa8280485522898b9a0c78730db54ef781d06fa/t3.json) (2026-12-16): Dev server with a preview URL.
- [lklynet/aurral](https://github.com/lklynet/aurral/blob/36d1c7b4c81944bd66f534cff089e02b00b084ac/t3.json) (2026-12-18): Dev with a preview URL, plus Eden.
- [orka-agents/orka](https://github.com/orka-agents/orka/blob/7d90a26f79707b425d487fa7a4df439642ca3116/t3.json) (2026-12-18): UI Dev with a strict port.
- [pangramlabs/t3code-project-hub](https://github.com/pangramlabs/t3code-project-hub/blob/a78f7cc9efe0562580e94a209308cd39d8850a60/t3.json) (2026-12-18): Dev separate from setup.
- [dosu-ai/decant](https://github.com/dosu-ai/decant/blob/f7f8cc2cb8d20a64fa26655f2fbe7e2034e8e9e6/t3.json) (2026-12-15): UI served from a scratch copy.
- [abinnovision/stillmap](https://github.com/abinnovision/stillmap/blob/e737dd80e3508e31f558b533f7dc1f5844e0b2db/t3.json) (2026-12-17): Dev separate from teardown.

These examples set a preview URL but omit `stopOnSettle`:

- [whk-sjtu/fineleaf](https://github.com/whk-sjtu/fineleaf/blob/2fa8d83a0cc530b7317fbc831ace7a9f197f2b04/integrations/t3code/t3.json.example) (2026-12-14): Fineleaf example with a preview URL, not a root config.
- [jasonbhart/t3-board](https://github.com/jasonbhart/t3-board/blob/24875f68be3830ca17d68586bcecc09e40cd3243/t3.json) (2026-12-15): T3 Board with a preview URL.
- [gabimoncha/oh-my-t3](https://github.com/gabimoncha/oh-my-t3/blob/ca2243f183504a8071ad937f31f20a5a7e3946cf/t3.json) (2026-12-16): Site dev server with a preview URL.

### Source 17

A user reported agent-started servers lingering for days. A maintainer
closed the feature request in the bug tracker and directed it to
Discussions. This was not a decision against the idea. The older wording
the user quoted about provider ownership is no longer in the sidebar
guide. The current guide promises cleanup for opted-in scripts (source 5).

[Idle-stop request](https://github.com/pingdotgg/t3code/issues/35223)
(2026-11-12), [related discussion](https://github.com/pingdotgg/t3code/discussions/34598)
(2026-11-11).

### Source 18

Merged fixes cover [terminal hangup](https://github.com/pingdotgg/t3code/pull/34444)
(2026-11-19), [automatic settlement with a running script](https://github.com/pingdotgg/t3code/pull/40489)
(2026-11-21) and [Claude idle cleanup](https://github.com/pingdotgg/t3code/pull/49438)
(2026-12-05). The [foreground waits proposal](https://github.com/pingdotgg/t3code/pull/49790)
closed unmerged on 2026-12-15. The [dev location proposal](https://github.com/pingdotgg/t3code/pull/43869)
opened 2026-11-27 was still open on 2026-12-18.

### Source 19

Claude Code's unattended background shell limit is separate from T3's
idle cleanup. Anthropic documents a default two-hour maximum that can
be raised. A script launched in T3's terminal does not run through that
tool.

[Claude Code background limits](https://code.claude.com/docs/en/tools-reference#time-limit-for-background-commands)
(undated, checked 2026-12-18 against the installed Claude Code 2.1.346).

## Gaps

- The public examples came from searches for preview and settlement
  settings. They show real configurations, not how common each choice is.
- No upstream guidance specific to Claude's timeout turned up. The
  search cannot rule out other proposals.
- This was a source review. It did not test remote preview auto-open or
  leave a server running for two hours.
