# Private apps on Coolify

Caboodle provisions the [Debian VM](../../terraform/coolify.tf) and the
[private ingress](../../modules/services/nginx-ingress/apps.nix). Coolify
owns Docker and the apps inside the VM. No public DNS, tunnel or WAN
forward points at the apps, the dashboard or a webhook.

## First sign-in

1. After the merge deploy, add yourself to `apps_admins` under User Groups
   in [Pocket ID](https://auth.shaneplunkett.com). Only trusted operators
   belong here. The same group can reach the panel and all the apps.
2. On the LAN, open [Coolify](https://coolify.apps.shaneplunkett.dev).
   Pocket ID guards access to the site. The first account registered
   inside Coolify becomes its admin. Keep that login in Bitwarden and
   close registration after claiming it.
3. Choose the local server in Coolify and start its proxy. Leave the panel
   on its default ports. Our nginx handles its TLS, realtime and terminal
   paths separately from the app proxy.

## Sign in with Pocket ID

The Private apps client gets you through nginx. The Coolify client signs
you into the dashboard. Both use `apps_admins`, but each has its own
callback and secret.

After the auth deploy, open [OpenID Connect](https://coolify.apps.shaneplunkett.dev/settings/oauth/oidc)
in Coolify. Set the issuer to `https://auth.shaneplunkett.com`, the client
ID to `coolify` and the secret to the Bitwarden entry
`coolify-oidc-client-secret`. The callback is
`https://coolify.apps.shaneplunkett.dev/auth/oidc/callback`.

Keep PKCE and verified email on. Turn off OIDC user creation and automatic
Root team membership before enabling the provider. The first sign-in links
the existing account by its verified Pocket ID email. Keep the local
password as a fallback if the dashboard's OIDC settings break.

## Adding an app

For the first test, use an app without important data. Add its private
repository with a read-only deploy key and deploy it from the dashboard.
Set the app domain in Coolify to `http://notes.apps.shaneplunkett.dev`
with the app's internal port if needed. Open
`https://notes.apps.shaneplunkett.dev` in the browser. The HTTP route
is between nginx and Coolify's proxy. Asking Coolify to terminate TLS
again can cause redirects or certificate failures. If the app needs a
public URL setting, use the HTTPS URL.

Use one label per app, reserving `login` and `coolify`. The wildcard
covers `notes-pr-42`, not `42.notes`. All names resolve to ingress on the
LAN, so a second app needs no DNS change or caboodle PR.

GitHub can't deliver events to a private webhook. Push deploys and automatic
PR previews aren't wired up. For CI later, a deploy job needs a private path
to Coolify with its own credentials, not a browser sign-in or the
[caboodle runner](runner.md#the-guard). See the
[preview notes](../research/2026-12-29-self-hosted-app-deploys.md)
before connecting production data.

## If it doesn't come up

Terraform waits for cloud-init and the local health check. On PVE:

```sh
incus list coolify
incus exec coolify -- cloud-init status --long
incus exec coolify -- curl -fsS http://127.0.0.1:8000/api/health
incus exec coolify -- nft list chain inet coolify incoming
```

Check the VM's lease against its reservation. Direct connections from a
workstation to a published Docker port should fail. The VM filters incoming
connections before Docker translates their destination. Administer it with
`incus exec coolify -- bash` on PVE, not SSH over the LAN. Treat the
installer log in `/root/coolify-install.log` as private.

If the local check passes but sign-in fails, check `apps-oauth2-proxy` on
ingress and `pocket-id-clients` on auth. The existing media gate uses
different cookies and a different Pocket ID client.

## Updates and recovery

Cloud-init runs once. Editing the template won't upgrade or replace a
running VM. Coolify manages its own updates. For a failed first install,
fix the cause before running `/usr/local/sbin/bootstrap-coolify` inside
the VM again. It installs the initial version, not an upgrade.

Incus takes local snapshots. They protect against a bad update, not a
lost host. Before keeping irreplaceable data, back up Coolify's keys,
configuration and database off-host, and test restores of the apps'
databases and volumes too. Reverting the provisioning PR won't delete the
VM automatically. The runner refuses guest deletions.
