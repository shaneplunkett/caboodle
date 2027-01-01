# Limiting telemetry in Claude and OpenAI clients

- **Question:** How can we audit Codex, Claude Code, Claude Desktop and ChatGPT Desktop and block future telemetry?
- **Researched:** 2027-01-01, quick, by Web Agents, with a second researcher and an independent source check.

## What to change first

The two desktop incidents need different controls. A DNS rule can stop a request
to a separate tracker. It can't distinguish a Git diff sent as analytics from a
model request to the same host. A firewall can't stop a client inspecting the
machine before it sends anything, either.

1. Update Claude Desktop past the affected build. Check the installed version,
   not just the package pin. On NixOS this takes a package update and a desktop
   switch. An automatic server rollout ending isn't a local update.
2. Set CLI opt-outs in the settings the processes actually read. Test a
   terminal launch and a T3 turn separately. T3's own telemetry switch applies
   to T3, not to the providers it launches.
3. Restrict desktop access to files and other apps. For chat without local
   tools, a separate browser profile with no extensions or local bridges avoids
   installing a native helper. It still runs the site's analytics. For coding
   with sensitive files nearby, use an isolated guest with a clean checkout,
   no home mount, no forwarded agent and only the credentials the task needs.
   A fresh worktree alone doesn't stop a process reading neighbouring files.

### Claude Code

Set `DISABLE_TELEMETRY=1` and `DISABLE_ERROR_REPORTING=1` in the environment
of the CLI, or as strings under `env` in each profile. Cover both
[personal](../../home/shane/modules/common/ai/cc/default.nix) and
[work](../../home/shane/modules/common/claude-work.nix). The survey rate
only controls prompts. `DISABLE_FEEDBACK_COMMAND=1` separately prevents
manual feedback uploads.

The broader alternative is `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`.
Both this and the metrics opt-out disable feature flag evaluation and can
cost Remote Control. The broad switch still permits WebFetch's hostname
safety check. Keep that check. Test logins, plugins, connectors and updates
before adopting the broader setting.

### Codex and ChatGPT Desktop

In the [managed Codex settings](../../home/shane/modules/common/ai/codex/default.nix),
merge these keys into the active user config, not a repo config:

```toml
[analytics]
enabled = false

[feedback]
enabled = false

[otel]
metrics_exporter = "none"
```

The feedback switch also stops deliberate feedback uploads. Check for separately
configured log and trace exporters. The bare app-server defaults analytics off,
but a launcher can change that default. Check the launch arguments and active
profile rather than inferring anything from the terminal default.

These settings cover Codex, not every component of ChatGPT Desktop. Treat the
account's training preference separately. The December diff bug is a reason
to keep unrelated changes out of the guest even with all three settings.

### Claude Desktop

The published managed keys `disableEssentialTelemetry` and
`disableNonessentialTelemetry` cover third-party deployments. Don't count
them as enforcement for a normal Claude login. If the app offers privacy
choices, opt out in the app and test again. Don't infer the result from the
browser's cookie settings or the Claude Code environment.

## What to block and how to check the next release

| Destination | Decision to test |
| --- | --- |
| `s-cdn.anthropic.com` | Trial an exact-host deny for the Sift beacon. A rule for the vendor's own domain can miss it. Check sign-in and account challenges. |
| `http-intake.logs.us5.datadoghq.com`, `browser-intake-us5-datadoghq.com` | Claude Code documents these as optional. Restrict them per app where possible. Other software uses Datadog too. |
| `ab.chatgpt.com` | Test separately. It handles feature initialisation as well as metrics. |
| `chatgpt.com`, `claude.ai`, `api.anthropic.com` | Don't block whole service hosts to suppress one path. Don't grant wildcard access to their subdomains either. |

[Blocky](../../modules/services/blocky/default.nix) can backstop known names
for clients using it. Check both resolvers, IPv4 and IPv6, and an off-LAN
launch. DNS logs show lookups, not the app, request path or body. A different
resolver, cached address or direct connection can bypass the rule.

For unknown destinations, start with a per-app outbound firewall in log mode
on macOS, or a Linux guest with outbound traffic forced through a logging
proxy. Include helpers. Record just the app, version, destination and decision.
Exercise cold launch, idle, sign-in, one synthetic task, connectors, updates
and quit. Compare with the previous release, then deny unapproved destinations
in the test environment. Check that direct DNS, IPv6 and UDP can't bypass it.
Keep a rollback per rule. A login, tool or update failure makes the rule a
candidate for review, not a reason to allow an entire domain.

Repeat after updates and periodically between them. Remote flags can change
behaviour without a new binary. To test a shared host, use a disposable
account and synthetic repository in a lab where the client supports request
inspection. Check for unexpected attempts, even if the server discards them.
If the contents can't be observed, record that gap. Don't install a TLS
inspection root on a daily driver or keep request bodies in shared logs.

## Searched

1. Question, shown before sending: "How can users limit and independently block optional telemetry in Codex, Claude Code, Claude Desktop and ChatGPT Desktop on Linux and macOS? 1. What did the Claude Desktop controversy actually establish? 2. What does each client collect and which opt-outs work? 3. Which destinations are dedicated to telemetry versus shared with core functions? 4. What controls can catch new destinations after updates without breaking normal use? Cite primary sources or reproducible observations for each, with versions and dates where known."
2. Second pass: look for consumer desktop opt-outs and an Anthropic response
   about Sift titles. Check the incident reports against vendor responses,
   the CLI switches against the manuals, and the app-server and Statsig
   defaults against the tagged Codex source.

## Asked

1. What happened? Two separate Claude findings below. The fraud test and the Sift beacon have different evidence.
2. Which switches work? The CLI controls are documented. A global consumer desktop switch remains a gap.
3. Which destinations can be separated? See the test list above. No claim that every client uses every host.
4. What catches changes? Compare each version's connections and restrict the files it can reach. The test plan is a proposal, not a completed enforcement test.

## Claims

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| The device test ran December 15 to 27 on under 10% of Free, Pro, Max and Ultra accounts, not terminal Claude Code. Anthropic says it ended. Stable removal starts at 20.3155.2, latest at 20.9373.0 and staggered at 19.39161.8. File presence doesn't establish participation. | [Anthropic notice](https://support.claude.com/en/articles/19289096-removing-a-fraud-prevention-test-from-claude) | 2026-12-29 | Confirmed as vendor account |
| A Mac cache example shows a Sift request with a chat title and account identifier, not message text. | [Bellamy's evidence](https://github.com/DavidBellamy/claude-sift-beacon-evidence) | 2026-12-31 | Confirmed as a report about one cache, not current prevalence |
| Managed telemetry controls apply to third-party setups. | [Claude Desktop](https://claude.com/docs/third-party/claude-desktop/telemetry) | undated | Confirmed for that scope |
| One Mac test found that declining cookies in the app reduced some tracking but didn't stop Sift. | [Kaamel](https://www.kaamel.com/blog/en-claude-desktop-privacy-audit) | 2026-10-30 | Read by researcher, not reproduced |
| CLI metrics, errors and feedback have separate controls. Remote Control can be affected. The two Datadog hosts are optional. | [Data usage](https://code.claude.com/docs/en/data-usage), [network configuration](https://code.claude.com/docs/en/network-config) | undated | Confirmed |
| Disabling Codex analytics stops built-in Statsig metrics, not an explicit OTLP exporter. Feedback is separate. | [Reference](https://developers.openai.com/codex/config-reference/), [metrics](https://developers.openai.com/codex/config-advanced/#metrics), [schema](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/config.schema.json) | undated | Confirmed |
| Codex 0.180.0 app-server defaults analytics off. The metrics host also handles flag evaluation. | [CLI](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/cli/src/main.rs), [metrics](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/otel/src/config.rs), [flags](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/statsig/src/evaluations.rs) | 2026-12-23 | Confirmed |
| Desktop sent local diffs despite the opt-out. The live reproduction used Linux ARM64 26.1218.102019, not macOS. OpenAI's Codex lead says the feature is off and servers now discard these events. | [Report](https://github.com/openai/codex/issues/71902), [response](https://x.com/thsottiaux/status/2138705110570336332) | 2026-12-31 | Corrected platform, mitigation reported, not independently tested |
| Improve the model for everyone controls training. | [OpenAI data controls](https://help.openai.com/en/articles/7730893-data-controls-in-chatgpt) | undated | Confirmed, not a network control |

## Gaps

Neither vendor's consumer help pages established a desktop-wide operational
telemetry opt-out. No vendor statement on current Sift title handling surfaced.
The diff response doesn't establish what happened to earlier uploads. Neither
package strings nor DNS records establish what a particular user sent.
