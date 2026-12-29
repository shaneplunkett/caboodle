# Deploying apps without a caboodle merge

- **Question:** Can we provision one guest and get Vercel-style deploys from independent app repos? Are Coolify and Dokploy still good picks?
- **Researched:** 2026-12-29, quick, by Web Agents. This is a proposal, not a deployed service.

## What I'd try

Start with one private GitHub repo on Coolify. Open a PR that changes both
a web app and its Compose file. Check that the link on the PR serves the
new version with disposable data. Push again, then close it. The same URL
should update and then stop serving the app. Repeat with a second repo
without touching caboodle. That's the part worth testing before moving
anything important.

Both products can post a preview and remove it when the PR closes. The
difference is what gets previewed. Dokploy previews an Application, not
a Compose service. Coolify can start the web app, worker and database
together as a Git-backed Compose application. For the PR's own Compose
file to take effect, use a same-repo branch, members-only previews, the
GitHub webhook or Load Pull Requests, and non-raw Compose. Otherwise the
base branch's Compose file can run instead.

Give every credential an explicit, limited preview value. Coolify can copy
a new production variable into the preview settings. With members-only
previews and at least one runtime preview variable, a missing key can also
fall back to its production runtime value. Test with dummy values before
adding real secrets. Avoid shared mounts and external networks.

If all we want is a new version on merge, a workflow that updates a
container would do. Dokku's GitHub Action also has review app commands
if we'd rather manage their lifecycle in each workflow.

## What belongs where

- Caboodle provisions a dedicated Ubuntu LTS Incus VM on PVE and owns its
  network, backups, monitoring and ingress. Keep Docker inside the VM.
  [Today's guest resource](../../terraform/incus.tf) uses a NixOS container
  image with nesting on. A VM needs a separate image and provisioning path.
  That buys a separate kernel and keeps Docker's kernel requirements off
  the NAS host. It doesn't isolate apps from each other inside the VM.
- Give [nginx](../../modules/services/nginx-ingress/default.nix) one
  wildcard route, preserve the host header and let Coolify route inside
  the VM. For `*.apps.shaneplunkett.dev`, add [local DNS](../../modules/services/blocky/default.nix),
  a matching certificate and a dedicated Pocket ID gate. Use flat names
  like `notes-pr-42.apps.shaneplunkett.dev`. The current certificate for
  `*.shaneplunkett.dev` doesn't cover that extra level. Keep the existing
  [media cookie](../../modules/services/nginx-ingress/oauth2-proxy.nix)
  off app hosts and strip the gate's own session cookie before proxying.
  Restrict direct access to the VM so apps can't bypass the gate.
- Each app repo runs its own tests on GitHub-hosted runners. Require those
  checks before merging to a protected main branch, then let Coolify deploy
  on push to main. For checks that must pass *after* merge, disable push
  deploys and have CI publish the tested image and trigger deployment on
  success. Verify the deployed revision, not just webhook acceptance.
  Don't reuse [caboodle's runner](../pve/runner.md#the-guard).
- Keep the panel private. Route only the signed GitHub App webhook through
  a tunnel for GitHub delivery. An authenticated deploy call from hosted CI
  needs its own route or private connectivity. Neither requires making
  preview pages public.

## Searched

1. Question shown before sending: "For a solo developer wanting self-hosted Vercel-style deployments independent of an infrastructure repo, would you choose Coolify, Dokploy or a stronger alternative today? 1. Which are actively maintained? 2. How do GitHub push and automatic PR preview URLs and cleanup work? 3. How can deployment wait for passing CI? 4. What matters for a single Linux VM versus a system container behind existing ingress? Cite primary sources for each."
2. Follow-up checks against upstream docs and releases covered Compose
   support, delivery through a tunnel, CI triggers, VM isolation and the
   scope of wildcard certificates and cookies.

## Asked

1. Maintenance: both published stable releases this month.
2. Automatic previews and cleanup: answered for GitHub PRs, not arbitrary branches.
3. Passing CI: answered for deploy triggers. No live deployment tested.
4. VM or container: answered for kernel isolation. PVE capacity and VM boot support still need checking.

## Claims

- Coolify published v4.7.13.
  [Release](https://github.com/coollabsio/coolify/releases/tag/v4.7.13), 2026-12-19, confirmed.
- Dokploy published v0.32.1.
  [Release](https://github.com/Dokploy/dokploy/releases/tag/v0.32.1), 2026-12-28, confirmed.
- Coolify supports PR links, member restrictions, cleanup and conditional Compose file selection.
  [Previews](https://coolify.io/docs/applications/deployments/preview-deployments), undated, confirmed.
- A missing preview variable can expose its production runtime value.
  [Preview variables](https://coolify.io/docs/applications/deployments/preview-deployments#separate-preview-variables-from-production), undated, read.
- Dokploy supports automatic GitHub PR previews and cleanup for Applications, not Compose services.
  [Previews](https://docs.dokploy.com/docs/core/applications/preview-deployments), undated, confirmed.
- Coolify can deploy on push or let CI trigger the release instead.
  [Triggers](https://coolify.io/docs/applications/deployments/automatic-deployments), [Actions](https://coolify.io/docs/applications/sources/github/actions), undated, confirmed.
- GitHub can deliver to a custom public endpoint through a tunnel.
  [GitHub App](https://coolify.io/docs/applications/sources/github/app), undated, confirmed.
- Incus containers share a kernel, VMs don't. Nested Docker can need host modules.
  [Incus](https://linuxcontainers.org/incus/introduction/), [FAQ](https://linuxcontainers.org/incus/docs/main/faq/), undated, confirmed.
- Coolify runs on Ubuntu LTS with Docker.
  [Install](https://coolify.io/docs/start-with-self-hosted), undated, confirmed.
- Dokploy accepts a deploy request from CI.
  [API trigger](https://docs.dokploy.com/docs/core/auto-deploy), undated, confirmed.
- Dokku's GitHub Action can create and remove review apps.
  [Action](https://github.com/dokku/github-action), undated, confirmed.
- A certificate wildcard matches one label, but a domain cookie includes subdomains.
  [RFC 9525 §6.3](https://datatracker.ietf.org/doc/html/rfc9525#section-6.3), [MDN](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Set-Cookie#domain), undated, read.

## Gaps

The proposed ingress chain hasn't run here. Test redirects, WebSockets,
the Pocket ID callback and webhook delivery before relying on it. Confirm
that a failed check leaves the previous release serving traffic. Before
keeping data, test restoring Coolify's state, keys and app data separately.
