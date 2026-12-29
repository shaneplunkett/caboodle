# Receiving webhooks without running a relay service

- **Question:** How can Coolify, T3 and other private services receive webhooks without opening inbound ports, building a relay or trusting a vendor with the LAN?
- **Researched:** 2026-12-29, deep, by Tavily Web Agents, two follow-up researchers and an independent checker.

## What fits

| Option | What we'd run | Main trade-off |
| --- | --- | --- |
| Webhook Relay | Outbound agent | Cloud account can edit destinations |
| AS2Expert Relays | Agent with local URL | Sends response excerpts to the vendor |
| ngrok | Agent and policy | Don't count on offline delivery |
| Gosmee | Server, client, optional Redis | We run the public relay |
| SolidHooks Connect | Connector | Renames source headers |
| Svix Ingest + Bridge | Polling agent | Changes JSON and headers |

I'd try Webhook Relay with a disposable repo first, **only if we can restrict
the agent locally**. If the main requirement is that the destination be set
on our side, AS2Expert is the alternative to test. Neither needs a custom
queue consumer. Neither removes the need to update and isolate a local agent.

## What a trial would have to prove

- Start with a harmless receiver, not T3. The relay URL is public. The
  dashboard, apps and LAN stay private. Don't give the agent access to the
  Docker socket, the deployment runner or general LAN routes.
- Give the agent just one internal destination: a dedicated nginx listener
  accepting one exact POST path, with a fixed upstream. Enforce that limit
  outside the agent, not just in the vendor dashboard. Keep the existing
  [Pocket ID gate](../../modules/services/nginx-ingress/apps.nix) intact.
  [The VM firewall](../../terraform/coolify.tf) only admits the dashboard
  port from ingress. A relay aimed at the normal dashboard URL gets a login.
- For [Coolify](../pve/coolify.md), test GitHub's signed push event for one
  protected branch, not a generic deploy token. Keep the signing secret
  between GitHub and Coolify if the relay must not be able to sign new
  requests. That means unverified requests reach the local verifier.
  Enabling the vendor's GitHub check rejects bad signatures earlier but
  shares the same secret. Verifying twice with that secret does not protect
  against a compromised verifier.
- Check a valid delivery, an invalid signature, a duplicate, agent downtime
  and a failed receiver separately. Check the deployment history, not just
  the relay's acceptance status. Confirm disabling the agent cuts delivery
  and deal with queued events before reconnecting it.
- A valid event can still contain hostile user text. For [T3](2026-12-21-self-hosting-t3-connect.md),
  keep secret paths out of relay settings and logs. Don't let event text
  become instructions to a privileged agent. Use a separate trust boundary
  and reassess what the automation can do before connecting it.

## Searched

1. List, okayed by Shane: "Existing managed and self-hosted webhook gateways and relays that deliver third-party webhooks to private networks without opening inbound ports. Prioritise production-ready products with outbound-only agents, webhook signature verification, restricted destinations, buffering and retries. Exclude solutions requiring custom application code."
2. Table, rows announced after discovery: Webhook Relay, SolidHooks Connect, AS2Expert Relays, ngrok Webhook Gateway, Svix Ingest and Bridge, Gosmee. Compared local destination control, GitHub signature fidelity, offline delivery versus receiver errors, retention and personal pricing. Gosmee came from a separate search for self-hosted webhook relays on GitHub.
3. Second round: check both finalists' destination controls, free tiers, prices, payload handling and retries against the vendors' pages and agent source. Check the other four for original GitHub headers and body bytes, infrastructure requirements and paid tiers. A Webhook Relay site map timed out, so we read the individual pages directly.

## Asked

- Which products can deliver privately without custom code, and who chooses the target? Answered for the shortlist. No local URL allowlist confirmed for Webhook Relay.
- Can the existing receiver verify the original request? Documented for the finalists, not tested here.
- What does a small deployment cost and who keeps the data? Partial. See the plan limits and gaps below.

## Claims

- **Agent and scopes.** Webhook Relay offers an outbound Docker agent. A token can limit subscriptions. The API cannot switch forwarding mode to a tunnel.
  [Agent](https://webhookrelay.com/docs/installation/docker/), [security](https://webhookrelay.com/docs/security/), [tokens](https://webhookrelay.com/docs/account/access-tokens/) (undated). Confirmed.
- **Output controls.** A cloud configuration change can retarget an output. Bucket scope doesn't fix the destination.
  [Output controls](https://webhookrelay.com/docs/mcp/), [internal forwarding](https://webhookrelay.com/docs/webhooks/internal/localhost/) (undated). Confirmed.
- **Path locking.** Lock the output path explicitly. CLI and API defaults can append sender-supplied paths. This setting is separate from who can edit the output.
  [Vendor guidance](https://webhookrelay.com/blog/kestra-security/) (undated). Read.
- **Verification.** GitHub verification requires the signing secret at the vendor. Re-signing is optional. Without transformations the agent forwards raw body and headers.
  [Verification](https://webhookrelay.com/docs/webhooks/auth/signature-verification/), [agent](https://webhookrelay.com/docs/webhooks/internal/localhost/) (undated). Verification confirmed, forwarding read.
- **Offline delivery.** Enable replay on connect for a disconnected agent and durable retries for a failed attempt.
  [Replay](https://webhookrelay.com/docs/webhooks/replay-on-agent-connect/), [retries](https://webhookrelay.com/docs/webhooks/durable-webhooks/) (undated). Confirmed as separate controls. Don't assume automatic catch-up.
- **Retention.** Webhook Relay stores bodies, headers and destinations in Belgium. Ephemeral buckets give up retries and replay to avoid retaining bodies and headers.
  [Data handling](https://webhookrelay.com/security-review/), [ephemeral buckets](https://webhookrelay.com/docs/webhooks/zero-retention-buckets/) (undated). Confirmed.
- **Pricing.** Webhook Relay lists 150 webhooks/month, one input and two destinations on Free. Basic lists 5,000 for $9.99 monthly.
  [Pricing](https://webhookrelay.com/pricing/) (undated). Confirmed. Monthly price from page metadata, not the annual discount.
- **AS2Expert plans.** AS2Expert offers an outbound agent with offline queuing. Free includes 100 events/month, 256 KiB per payload and seven days' EU retention. Starter is €3/month for 1,000 events.
  [Plans](https://relays.as2expert.com/), [agent](https://github.com/as2expert/relay-agent) (undated). Confirmed.
- **AS2Expert verification.** AS2Expert can validate GitHub before storage and forward the original body and signature without rewrites.
  [Delivery and verification](https://relays.as2expert.com/docs) (undated). Confirmed.
- **Agent source.** The local agent chooses the initial URL, logs it on startup and sends up to 8 KiB of response text back to the gateway. A fixed first hop is not network isolation.
  [Agent source](https://github.com/as2expert/relay-agent/blob/1a7e4cd86aeb13534ca78842dab72579f8dd2a5b/src/main.rs), [protocol](https://github.com/as2expert/relay-agent/blob/main/docs/PROTOCOL.md) (2026-09-13). Confirmed.
- **ngrok.** ngrok verifies GitHub signatures. Agent endpoints depend on a connected agent. GitHub does not automatically redeliver failures.
  [Gateway](https://ngrok.com/use-cases/webhook-gateway), [agent endpoints](https://ngrok.com/docs/gateway/endpoints/agent-endpoints), [GitHub](https://docs.github.com/en/webhooks/using-webhooks/handling-failed-webhook-deliveries) (undated). Agent behaviour confirmed, GitHub read.
- **Gosmee.** Self-hosted Gosmee supports Redis Streams. Its separate GitHub API replay mode is beta and excludes GitHub App hooks.
  [Gosmee](https://github.com/chmouel/gosmee) (2026-10-09). Confirmed.
- **SolidHooks.** SolidHooks renames source headers when forwarding them.
  [Destinations](https://solidhooks.com/docs/destinations) (undated). Confirmed.
- **Svix.** Svix supports polling, but Bridge's HTTP output uses configured headers and serialises JSON again.
  [Polling](https://docs.svix.com/advanced-destinations/polling-endpoints), [HTTP output](https://github.com/svix/svix-webhooks/blob/main/bridge/svix-bridge/src/http_output.rs) (undated). Polling confirmed. Source contradicts transparent forwarding.
- **Coolify.** Coolify's manual GitHub hook requires the shared webhook secret. GitHub signs the body, not the sender's intent.
  [Coolify](https://coolify.io/docs/applications/deployments/manual-webhooks), [GitHub](https://docs.github.com/en/webhooks/using-webhooks/validating-webhook-deliveries) (undated). Coolify confirmed, GitHub read.

## Gaps

- Webhook Relay's security overview and replay guide differ on automatic recovery. Test with the agent offline. Pricing and privacy pages didn't establish the exact inbound retention period or all Free plan entitlements for private replay.
- AS2Expert's docs don't explicitly promise GitHub verification on Free. A published agent and a status page don't establish a production track record.
- This was a documentation and source review. No trial accounts, webhook deliveries, private routes or changes to either receiver.
