# How self-hosters receive webhooks with a private dashboard

- **Question:** What do people on Reddit, homelab blogs and YouTube actually run when third parties need to send webhooks into a private network?
- **Researched:** 2026-12-29, quick, by Tavily Web Agents, direct web reads, a follow-up researcher and a checker.

## What I'd borrow

For a deploy after CI, let the workflow call Coolify. A caller we control
can send a Cloudflare Access service token as well as Coolify's own deploy
token. This would require a new machine-only route. The existing
[Pocket ID gate](../../modules/services/nginx-ingress/apps.nix) is for people.
Neither changing the login for the dashboard nor running a webhook relay is
necessary for that use case.

For native GitHub events, the recurring pattern in these accounts was to
expose the receiver alone. Anyone can send it a request. The receiver
still has to verify the signature before acting. A second hostname by
itself doesn't restrict which parts of the app answer there.

For [our private setup](../pve/coolify.md), I'd keep the dashboard and
T3 private. Only consider publishing a native hook if we need automatic
previews or another event a workflow can't handle. With a supported GitHub
source, Coolify also lets an operator load open PRs and deploy a preview
manually. Check private repo permissions before counting on that.

## Reports from operators

| Setup | Internet-facing part | What the author tested or reported |
| --- | --- | --- |
| Coolify on a LAN | One POST handler | Signed delivery and rejected requests |
| Komodo | Listener route | Tunnel plus Traefik |
| Coolify over Tailscale | n8n | Pushes triggered private deploys |
| Local Actions runner | No inbound hook needed | Restart trouble after downtime |

- [Quentin Mayo's Coolify write-up](https://www.quentinmayo.com/2026/10/14/coolify-github-webhooks-private-lan-proxy/)
  is the closest match. He used a separate nginx proxy VM with public HTTPS,
  not a Cloudflare Tunnel. For the GitHub App he allowed only POST to
  `/webhooks/source/github/events`. He tested wrong paths, wrong methods,
  an invalid signature and a blocked connection to an unrelated LAN service.
  His Coolify build returned HTTP 200 even for a signature failure. He
  verified the response body on a real GitHub redelivery, deliberately using
  an event that would not deploy code. This establishes delivery, not a
  successful build or preview. **2026-10-14, confirmed as reported.**
- In r/selfhosted, one operator [routed Komodo's listener through Cloudflare
  Tunnel and Traefik](https://www.reddit.com/r/selfhosted/comments/1jbvuzn/comment/mhy7h5w/).
  Another [used Node-RED to select Portainer stacks](https://www.reddit.com/r/selfhosted/comments/1jbvuzn/comment/mhxjq6t/)
  from incoming GitHub events. Neither comment establishes how they checked
  signatures. **2025-03-15, read.**
- [Paul2Dev](https://paul2dev.com/blog/auto-deploying-to-coolify-on-push-without-exposing-it/)
  already ran n8n. It received a GitHub push, checked the branch and called
  Coolify's deploy API over Tailscale. This moved public delivery to n8n.
  It didn't eliminate it. **2026-08-14, confirmed as reported.**
- [An r/homelab operator](https://www.reddit.com/r/homelab/comments/1wf3r42/did_anyone_hosted_a_cicd_runner/)
  deployed locally with a GitHub Actions runner on a Pi. They reported
  having to restart it manually after longer outages. This is an alternative
  to taking a webhook, not a Coolify deployment. **2026-09-13, read.**

## What went wrong

- [Kjetil Furas](https://kjetilfuras.com/self-host-n8n-with-cloudflare-zero-trust)
  corrected a published n8n setup after a reader spotted that the webhook
  hostname also served the login page and REST API outside Access. He added
  path restrictions at Traefik. **2025-05-08, correction undated, confirmed.**
- [LabHounds' video](https://www.youtube.com/shorts/pBcVFNsEj9M) and
  [test notes](https://medium.com/@labhounds/we-self-hosted-n8n-on-a-mac-for-0-here-is-what-we-would-and-wouldnt-use-it-for-4a0b545babd3)
  report that a child path under the exempt webhook also reached n8n. The
  application returned 404. That is different from Cloudflare blocking it.
  **2026-12-18, confirmed as a lab test.**
- [An r/selfhosted comment](https://www.reddit.com/r/selfhosted/comments/1jf3xjb/comment/mirm0zr/)
  describes SSO for admin paths and a separate public webhook application.
  [Two r/n8n replies](https://www.reddit.com/r/n8n/comments/1tjlr55/how_do_you_protect_your_n8n_webhooks_that_are/)
  distinguish two separate decisions: which URLs to publish, and whether
  to verify a provider signature or use a machine credential for a caller
  you control. **2025-03-20 and 2026-05-21 respectively, read.**

Before trusting a trial, check what the upstream application received and
what it did, not just what status the sender saw. Include a child path, the
dashboard root, invalid signatures, a duplicate event and a valid event for
a disposable repo. A valid signature doesn't make a PR safe to run with
production secrets. See [the preview notes](2026-12-29-self-hosted-app-deploys.md).

## Product checks

- Cloudflare [Bypass](https://developers.cloudflare.com/cloudflare-one/access-controls/policies/)
  skips Access authentication. **2026-11-17, confirmed.**
  [Service tokens](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/)
  need headers the caller can supply. [GitHub signs the body](https://docs.github.com/en/webhooks/using-webhooks/validating-webhook-deliveries)
  instead. **Undated, read.**
- [Coolify's Actions guide](https://coolify.io/docs/applications/sources/github/actions)
  uses a deploy token. [GitHub previews](https://coolify.io/docs/applications/sources/github/preview-deploy)
  can use GitHub App or repository webhook events for automation. The manual
  Load Pull Requests option doesn't need an incoming event for each PR.
  **Undated, confirmed with correction: webhook delivery is not required
  for every preview.**

## Searched

1. Question shown to Shane: "How do self-hosters and homelab operators actually receive third-party webhooks on private networks without exposing their dashboards? 1. What do firsthand accounts on r/selfhosted, r/homelab and related Reddit communities say they run? 2. What setups do independent blogs, YouTube walkthroughs and community forums show working? 3. How do they handle GitHub or other senders that can’t send Cloudflare Access headers, and what security or maintenance problems have they hit? Cite original posts, comments or videos for each, distinguishing deployed setups from suggestions."
2. Direct searches for public threads in r/selfhosted, r/homelab, r/n8n, r/Tailscale and r/coolify, plus Coolify and GitHub deployment write-ups. Followed links to the original posts.
3. Second round: look for firsthand r/homelab deployments and YouTube tests of path restrictions, including avoiding ingress via Actions or polling. Cross-check reports against operator posts and platform docs.

## Asked and gaps

- Reddit accounts: answered from public posts and comments. Tavily and the checker couldn't open Reddit. Direct web reads worked. The checker matched the excerpts but marked the Reddit claims independently unconfirmed.
- Blogs and videos: answered. The video is a lab test, not evidence of long-term reliability.
- Authentication and maintenance: answered for these examples. This isn't a survey of how common each approach is. No routes changed and no deployments were tested here.
