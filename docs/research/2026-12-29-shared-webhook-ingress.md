# Shared webhook ingress in homelabs

- **Question:** How do people with private homelabs handle arbitrary inbound webhooks as shared infrastructure, without writing a relay or changing the network for every new integration?
- **Researched:** 2026-12-29, quick, by Tavily Web Agents, direct reads, a follow-up researcher and a checker.

## What people actually shared

| Example | What gets reused | What still changes |
| --- | --- | --- |
| Stellwerk | One notification receiver | Credential, rule and test per source |
| Public n8n hooks | One public route to the workflow app | Each workflow and its authentication |
| Hookdeck into n8n | Hosted intake and a private listener | Source checks and forwarding |
| Synology Action Rules | An existing automation tool | A rule for the next action |

These aren't four examples of the same thing. The best documented
multi-source system sends notifications to Matrix. The automation examples
let one application decide what happens next. Neither proves a general
gateway can safely deliver arbitrary webhooks to unrelated private apps
with no further work.

## What I'd take from it

Separate **adding a sender** from **granting access to a receiver**.

A new source of alerts for an existing inbox should usually be configuration:
give it its own credential, select a permitted action, send a test event and
check the result. No new public hostname or firewall rule should be needed
if the receiver already supports that sender's authentication.

Giving a service permission to start a privileged workflow is a different
decision. It shouldn't inherit the reach of the alert inbox. Restrict the
private destinations outside the relay and keep its admin interface private.
Don't let an incoming message choose a URL, command or agent prompt.

I wouldn't install an automation suite just to forward HTTP requests.
For a trial, add a second unrelated sender to the same harmless receiver,
revoke one sender without breaking the other and check what happens during
a restart. A change to a hosted relay's routing rules should never grant
access to an unapproved LAN service.

See [the relay comparison](2026-12-29-private-webhook-relays.md) for the
managed options and [the single-app examples](2026-12-29-homelab-webhooks.md)
for how people separate their dashboards from webhook routes.

## Claims and limits

The checker confirmed the operator accounts below as reports, not as
independent audits. I read the original Reddit comments directly. The
checker could match the excerpts but couldn't independently open Reddit,
so those verdicts remain unconfirmed.

- [Stellwerk operator notes](https://docs.kueber.eu/apps/stellwerk/).
  The operator wrote a receiver for this lab. Alertmanager and Flux are
  listed as wired. Each source has its own credential, and a new sender
  needs a routing rule and test. Separate ports serve public intake and
  the private UI. This installation delivers to Matrix only. The longer
  source list includes work still to do. Undated.
- [Borecraft's n8n setup](https://create.borecraft.com/n8n-self-hosted/index.html).
  A shared production webhook path is public while the editor stays
  private. The edge rule expects a shared secret header. The author
  recommends per-workflow authentication but doesn't claim to have
  verified it on every workflow. 2026-08-20.
- [n8n operator follow-up](https://community.n8n.io/t/performance-comparison-multiple-webhooks-in-one-workflow-vs-one-workflow-for-each-webhook/17951/7).
  A team combined independent triggers for convenience, then split them
  so the execution list showed which one had fired. The proposed workload
  is not a benchmark. 2023-01-11.
- [r/n8n](https://www.reddit.com/r/n8n/comments/1hjtvb9/comment/m39htf8/).
  One commenter described using Hookdeck to forward to n8n and pointed
  out that different hooks can have different authentication. Another
  [kept a separate public route for webhook URLs](https://www.reddit.com/r/n8n/comments/1hjtvb9/zero_trust_n8n_webhooks_bypassing/).
  One receiver in both cases. 2024-12-22 thread.
- [r/selfhosted](https://www.reddit.com/r/selfhosted/comments/1m857gl/comment/nvpqcig/).
  A commenter used Synology Surveillance Station Action Rules to receive
  one webhook and call another. No evidence of multiple external providers
  or how they authenticated requests. Undated comment.
- [r/HomeServer](https://www.reddit.com/r/HomeServer/comments/1825w24/).
  The author described a hosted queue with an outbound home agent and
  catch-up after disconnection. At the time the author was its only user.
  That is a build report, not evidence for adopting it. 2023-11-23.
- [A migration incident](https://woitzik.dev/blog/infra-migration-silently-removed-auth-atlantis/).
  Moving an app removed the proxy's UI authentication. Its webhook still
  checked signatures. A working hook didn't tell the operator whether the
  rest of the app was private. Single application, updated 2026-11-25.

## Product checks, not operator reports

The checker confirmed these capabilities. They don't establish how often
people use them in homelabs.

- Hookdeck documents [source verification](https://hookdeck.com/docs/use-cases/ai-agents/how-to-verify-incoming-webhooks)
  and [forwarding to a local service](https://hookdeck.com/docs/use-cases/test-debug-localhost).
  [CLI delivery](https://hookdeck.com/docs/cli#events-received-while-you-are-not-listening)
  distinguishes a dropped connection during its grace period from no listener
  after a clean shutdown. In the latter case it stores the request, but
  reconnecting alone doesn't deliver it. Retry or replay is needed. Undated.
- Webhook Relay can change an [output URL](https://webhookrelay.com/docs/mcp/)
  in the cloud. Its [agent](https://webhookrelay.com/docs/webhooks/internal/localhost/)
  makes the private request. The network still determines which internal
  destinations the agent can reach. Undated.

## Searched

1. Question shown to Shane: "How do self-hosters and homelab operators handle incoming webhooks as shared infrastructure for multiple private services? 1. Find firsthand Reddit, forum, blog or video accounts of setups people actually run, distinguishing proposals from deployments. 2. What does adding the next unrelated sender or receiver involve, and who maintains the routing and authentication? 3. What trade-offs, failures or reasons for abandoning a setup do operators report? Link the original accounts and flag when a source only demonstrates one integration."
2. Followed the topic through r/selfhosted, r/homelab, r/HomeServer, r/HomeNetworking, r/n8n, home automation forums and personal infrastructure blogs. Opened original comments rather than counting search hits.
3. Second round: look for a working installation with two unrelated external providers and two different private receivers. Check personal automation accounts and video material for how the next integration was added, including non-English searches.

## Asked and gaps

- Shared infrastructure in use: answered for many sources feeding one app. No verified many-to-many example meeting all of the constraints, including in video results.
- Work to add the next source: answered for the documented setups. No evidence of one authentication method that every sender can use.
- Operational trouble: found debugging and migration failures. No firsthand account of abandoning a general gateway with enough detail to say why.
- These are self-reports, not a survey or an audit. Nothing was installed or tested against a live homelab.
