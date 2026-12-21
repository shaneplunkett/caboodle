# Self-hosting T3 Connect for inbound webhooks

- **Question** Can we run our own Connect relay without overhauling vex-code? How have other forks done it?
- **Researched** 2026-12-21, normal

## Sub-questions

1. What does upstream ship and what does it depend on? Answered at `22ef9e6b`.
2. What can vex-code change through configuration? Answered at `8c7fce5c`.
3. Which forks have implemented this? Answered with five examples. Interoperability remains untested.

## What fits here

For webhook delivery alone, keep direct pairing over Tailscale. A dedicated
tunnel can terminate at a local proxy which accepts POSTs to explicitly
enabled hooks and rejects everything else. Map each allowed route to a fixed
T3 hook, keep secret paths out of logs and public configuration, and preserve
the signed body. Require a compatible sender signature on scheduled tasks.
For workflows, verify the sender in the first step before starting an agent
or taking action. A valid signature still leaves user-written text untrusted.

This needs no changes to vex-code. Use the public origin with the existing
hook path if the proxy preserves it. A separate option for a friendlier UI
would be to let the scheduled task URL builder take a configured public base
for published hooks. That would only change the displayed URL. The proxy
would still decide which hooks are reachable.

For the full Connect experience, the closest fit is the Bl4ckBl1zZ deployment
pattern. Keep Clerk and the Cloudflare Worker, point Hyperdrive at an existing
Postgres database and manage the relay separately. Match its protocol to the
vex-code pin. Restrict sign-ups and require approval for new Connect devices.
The managed tunnel still routes the environment's other endpoints, with T3
handling authentication. Self-hosting changes who runs the relay.

## Claims

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| The repository includes the relay under the MIT licence. | [Licence](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/LICENSE), [relay](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/infra/relay/README.md) | 2026-12-21 | Confirmed |
| The relay handles account links and access credentials. Clients use the environment tunnel directly after sign-in. The relay forwards webhooks and optionally holds raw requests in a Durable Object. | [Connect architecture](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/docs/internals/06_t3-connect.md) | 2026-12-21 | Confirmed |
| Alchemy provisions a Worker, queues, managed tunnels and DNS, Hyperdrive with PlanetScale Postgres, and Axiom. AWS KMS protects deployment state. These are choices in the shipped stack. | [Stack](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/infra/relay/alchemy.run.ts), [database](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/infra/relay/src/db.ts), [deployment](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/infra/relay/README.md#deployment) | 2026-12-21 | Confirmed |
| Clerk supplies identity. Headless sign-in needs a CLI OAuth client with the device grant. Apple push can be disabled and FCM is optional. | [Setup](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/docs/operations/02_connect-setup.md), [Worker](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/infra/relay/src/worker.ts) | 2026-12-21 | Confirmed |
| Connect configures the tunnel for the whole hostname. Requiring device approval limits who can use a new credential. | [Ingress](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/infra/relay/src/environments/ManagedEndpointProvider.ts#L1396-L1406), [trust model](https://github.com/pingdotgg/t3code/blob/22ef9e6b790392bb79cf8852801457a40df361fa/docs/internals/06_t3-connect.md#the-relay-is-a-trusted-broker) | 2026-12-18, 2026-12-21 | Confirmed |
| The CLI checks for `T3CODE_RELAY_URL`, `T3CODE_CLERK_PUBLISHABLE_KEY` and `T3CODE_CLERK_CLI_OAUTH_CLIENT_ID` at runtime. An existing link stores its relay URL. | [CLI](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/cloud/hasCloudPublicConfig.ts), [link](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/cloud/CloudLink.ts#L829-L838) | 2026-12-18 | Confirmed. A process-local test with placeholders enabled setup help on 2026-12-21. No sign-in attempted. |
| Web, desktop and mobile builds carry their own relay and Clerk configuration. Changing the server alone leaves directly paired devices on their existing routes. | [Web](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/web/src/cloud/publicConfig.ts#L45-L56), [desktop](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/desktop/vite.config.ts#L25-L34), [mobile](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/mobile/app.config.ts#L497-L502), [direct pairing](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/docs/user/remote-access.md) | 2026-12-18 | Confirmed |
| The public URL generated by Connect depends on a link. A direct hook works through a proxy. The workflow CLI prints the secret path. | [URL builder](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/scheduledTasks/ScheduledTaskService.ts#L445-L460), [direct address](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/packages/client-runtime/src/webhookAddress.ts), [workflow CLI](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/cli/workflow.ts#L407-L425) | 2026-12-18 | Confirmed |
| Scheduled tasks can verify raw-body HMAC-SHA256 before prompting. A workflow accepts its URL token and starts a run before the author's signature check. | [Tasks](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/scheduledTasks/ScheduledTaskService.ts#L2896-L2911), [engine](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/apps/server/src/workflows/WorkflowEngine.ts#L731-L769), [authoring](https://github.com/shaneplunkett/vex-code/blob/8c7fce5cfd349f81948bfa27dfbffad310538ce1/skills/t3-workflows/SKILL.md#L353-L357) | 2026-12-18 | Confirmed |

## Implementations

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| Bl4ckBl1zZ keeps Clerk and uses Hyperdrive with externally managed Postgres. Its deployment omits PlanetScale, Axiom and AWS KMS. | [Deployment](https://github.com/Bl4ckBl1zZ/t3code/blob/7ef74be53b7033a610e55f733a3b21872101853c/infra/relay/README.md#deployment), [stack](https://github.com/Bl4ckBl1zZ/t3code/blob/7ef74be53b7033a610e55f733a3b21872101853c/infra/relay/alchemy.run.ts), [Clerk](https://github.com/Bl4ckBl1zZ/t3code/blob/7ef74be53b7033a610e55f733a3b21872101853c/infra/relay/src/worker.ts#L109-L111) | 2026-12-20 | Confirmed |
| carlosdp uses D1 and a static operator token. The CLI has an extra login path. | [Database](https://github.com/carlosdp/t3code/blob/349f553bff6b5531a81fe0eabe2a15ef087b2dea/infra/relay/src/db.ts), [identity](https://github.com/carlosdp/t3code/blob/349f553bff6b5531a81fe0eabe2a15ef087b2dea/infra/relay/src/auth/IdentityProvider.ts#L55-L94), [CLI](https://github.com/carlosdp/t3code/blob/349f553bff6b5531a81fe0eabe2a15ef087b2dea/apps/server/src/cloud/hasCloudPublicConfig.ts#L29-L34) | 2026-12-19 | Confirmed. The [README](https://github.com/carlosdp/t3code/blob/349f553bff6b5531a81fe0eabe2a15ef087b2dea/infra/relay/README.md#deployment) still lists Clerk, which the implementation disables. |
| Both forks have byte-identical copies of vex-code's hook forwarder, upstream delivery helper and inbox object at these revisions. | [vex-code](https://github.com/shaneplunkett/vex-code/tree/8c7fce5cfd349f81948bfa27dfbffad310538ce1/infra/relay/src/hooks), [Bl4ckBl1zZ](https://github.com/Bl4ckBl1zZ/t3code/tree/7ef74be53b7033a610e55f733a3b21872101853c/infra/relay/src/hooks), [carlosdp](https://github.com/carlosdp/t3code/tree/349f553bff6b5531a81fe0eabe2a15ef087b2dea/infra/relay/src/hooks) | 2026-12-21 | Confirmed by comparing `HookForwarder.ts`, `upstream.ts` and `HookInboxObject.ts`. The wider relay contracts differ. |
| X Code separates public scheduled task hooks from its other listeners and offers 24-hour holding. It replaced Connect across the clients and server. | [Public hooks](https://github.com/xdevhq/xcode/blob/61e0363e8be574aa8687369140eadc8fd50eeb86/docs/user/self-hosted-relay.md#public-webhooks), [client changes](https://github.com/xdevhq/xcode/commit/5a881ac9c009a1192cd592cd9acbcda5ffc988c6) | 2026-12-05 | Confirmed for scheduled tasks only |
| MaxProUltraUnicorn runs Node and Postgres behind Caddy. It can use its own outbound connector or Cloudflare tunnels. It keeps Clerk sign-in and forwards live webhooks only. | [Operator guide](https://gitea.domcogan.app/T3/t3code/src/commit/c93498c5e1c80a869a01d4856af62659ba23c6e6/selfhost-relay/README.md), [Node entry](https://gitea.domcogan.app/T3/t3code/src/commit/c93498c5e1c80a869a01d4856af62659ba23c6e6/infra/relay/src/selfhost/main.ts#L87-L90) | 2026-12-03 | Confirmed. Earlier instructions requiring Cloudflare are superseded. |
| TuroYT added an OIDC provider and a Node, Postgres and Caddy deployment. It also changed client sign-in and lacks offline holding. | [Implementation](https://github.com/pingdotgg/t3code/blob/dae367639fa547e4864b3197b8df29bb5673878f/infra/relay/selfhost/README.md), [proposal](https://github.com/pingdotgg/t3code/pull/34302) | 2026-12-01 | Confirmed. Closed unmerged. |
| A contributor described a Better Auth and FRP fork but provided no implementation link in the comment. | [Discussion 16450](https://github.com/pingdotgg/t3code/discussions/16450#discussioncomment-18805895) | 2026-10-08 | Unconfirmed implementation |

## Gaps

No relay was deployed. Before adopting one, test headless linking, new-device
approval, signed delivery to both kinds of hook, retries after an outage and
revocation on a disposable environment. The OIDC proposal was not tested
with Pocket ID. Costs and hosted service terms were outside this comparison.
