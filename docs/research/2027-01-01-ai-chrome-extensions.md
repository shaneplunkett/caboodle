# Claude and ChatGPT in Chrome

- **Question:** Are the ChatGPT and Claude Chrome plugins as bad for telemetry as the desktop apps?
- **Researched:** 2027-01-01, quick, by Web Agents, with a package inspection and an independent source check.

Both browser-control extensions have telemetry code and broad access to sites.
Neither a permission nor an event name proves that a particular request went
out. The [desktop incidents](2027-01-01-ai-client-telemetry.md) aren't evidence
that the extensions sent the same data.

For occasional use, keep the extensions disabled in the everyday profile and
enable them only in a separate profile with the sites needed for the task.
Keep sensitive logins and synced history out of that profile. The CLI opt-outs
don't manage extensions installed in Chrome.

## Searched

1. Question, shown before sending: "Do the official ChatGPT and Claude Chrome extensions collect browsing data or telemetry while idle? Compare permissions, documented active-task data, evidence of background uploads, and controls to limit access. Distinguish ChatGPT Search from browser control. Cite vendor docs and reproducible findings."
2. Second pass: check the store disclosures, history prompts, screenshot
   behaviour and Chrome permission model against the publishers. Look for
   contrary evidence of unattended history uploads. Inspect the manifests
   and background workers for what can run without a browser task.

## Asked

1. What can run in the background? The ChatGPT worker can report whether
   its toolbar icon is pinned. With side-panel support enabled, it registers
   a change listener and schedules a six-hour check. Startup and scheduled
   checks skip a repeat snapshot in the same UTC day. This isn't a report
   of page contents. The Claude worker includes experiment reporting with
   timestamp and variant identifiers.
2. What can leave during normal use? History entries approved for a ChatGPT
   task can enter its context. Opening Claude's side panel can capture the
   active tab before the user asks a question.
3. Do they upload every page while idle? Not established.

## Claims

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| Both disclose handling web history, user activity and website content. | [ChatGPT](https://chromewebstore.google.com/detail/chatgpt/hehggadaopoacecdllhhajmbjkdcmajg), [Claude](https://chromewebstore.google.com/detail/claude/fcoeoabgfenejglbffodgkkbkcdhcgfn) | undated | Confirmed as disclosures, not frequency or volume |
| The separate search extension changes the default search engine. | [ChatGPT search](https://chromewebstore.google.com/detail/chatgpt-search/ejcfepkfckglbgocfkanmcdngdijcgld) | undated | Read |
| ChatGPT asks for history access per request. Chrome grants the extension API permissions separately. | [OpenAI](https://learn.chatgpt.com/docs/chrome-extension), [Chrome](https://developer.chrome.com/docs/extensions/develop/concepts/declare-permissions) | undated | Confirmed |
| Claude can screenshot the active tab when the panel opens. Anthropic recommends a separate profile. | [Anthropic](https://support.claude.com/en/articles/12902428-use-claude-in-chrome-safely) | undated | Confirmed |
| Both request all-site and debugger access. ChatGPT also requests history and bookmarks. | The two browser-control manifests, ChatGPT 1.26.1217.11231 and Claude 1.0.126 | 2027-01-01 | Read from packages |
| The workers contain toolbar reporting and experiment reporting respectively. | ChatGPT background.js, codex_chrome_extension_toolbar_state; Claude service worker, GrowthbookExperimentEvent | 2027-01-01 | Read from packages, not observed traffic |

## Gaps

No reproducible idle capture surfaced in the vendor docs or independent search.
A useful test would compare fresh profiles with one extension at a time,
using synthetic page titles and URLs. Separate startup, ordinary browsing,
idle, side-panel opening and explicit tasks. Attribute traffic to the
extension before treating a request to a shared service host as evidence.
