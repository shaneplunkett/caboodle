# Cloudflare

Cloudflare is the registrar and DNS for the personal domains, and also runs Pages sites, Access and tunnels for Shane's services.

## Tooling

The Cloudflare MCP covers the whole API: DNS, DNSSEC, Registrar, Access,
tunnels, Pages, Workers and analytics. It comes from T3's list of MCP
servers, switched on for this project (`docs/pve/code.md`). `cf` is the
official CLI, a scriptable fallback for the same API, and it's beta.
`wrangler` only does Workers and Pages, with no DNS, zone, Registrar or
Access commands.

## Credentials

- **The MCP server:** Shane's own sign-in, made once in T3's MCP settings. It isn't one of the tokens below, so what it can do is what that sign-in granted.
- **`cf` and local dev:** a user token, stored in rbw as `homelab_cf_token`. The password is the token and the username is the account ID. It's a user token because the Workers Builds API rejects account tokens with `12006 Invalid token`, whatever their permissions. Edit it in the dashboard under **My Profile → API Tokens**.
- **Terraform:** an account token, stored in rbw as `homelab_cf_terraform_token` and in agenix as `terraform-cloudflare-token` for `scripts/terraform.sh`. It has Account API Tokens: Edit, so it can mint tokens with any permission and gets the same care as the Hetzner token. That also lets it update its own policies through the API (`PUT /accounts/{id}/tokens/{token_id}`), which is how to give it more permissions without the dashboard. Its zone permissions cover the personal zones only. It also signs Terraform in to its state in R2 (`docs/pve/runner.md`), so without Workers R2 Storage: Edit no plan can start.

The ingress host's ACME renewals use a third token, scoped to DNS edit on the personal zones only, kept in agenix as `cloudflare-dns`. Terraform manages its permissions.

The `.envrc` reads both tokens from rbw when direnv loads it.

User token permissions:

| Scope | Permission | Level |
|-------|------------|-------|
| Account | Account Settings | Read |
| Account | Account Analytics | Read |
| Account | Access: Apps and Policies | Edit |
| Account | Access: Custom Pages | Edit |
| Account | Cloudflare Tunnel | Edit |
| Account | Cloudflare Pages | Edit |
| Account | Workers Scripts | Edit |
| Account | Workers Builds Configuration | Edit |
| Account | Registrar: Domains | Admin |
| Zone | Zone | Read |
| Zone | Zone Settings | Edit |
| Zone | DNS | Edit |
| Zone | Analytics | Read |

Zone permissions only take effect when the token's Zone Resources point at the account's zones. On the user token page, the Zone Resources section only appears once a permission row is set to Zone; set it to *Include → All zones from an account*. DNSSEC has no permission of its own; it needs DNS Edit.

## Gotchas

- Anything in `terraform/cloudflare*.tf` has to change in code. A change made through the MCP or the dashboard gets reverted on the next apply.
- The repo and its plan comments are public, so private values reach Terraform through agenix as `sensitive` variables, the same way the provider tokens do. The Editor policy's emails are `terraform-access-emails`. The Vex CLI's service token stays out of Terraform, and its policy refers to it by ID.
- Some things stay out of Terraform on purpose. The Red Book Pages project belongs to its own repo's `wrangler` deploys. Martin's zones and his Workers custom domains belong to his site.
- The dashboard's account-token page has no zone picker. It puts every permission into one account-wide policy, so zone permissions save and display but grant nothing, and saving an account token there drops any zone policy added through the API. Change account tokens through Terraform.
- On the LAN, Blocky answers for all of `shaneplunkett.com` itself, so LAN lookups don't match the public answer. Ask public DNS instead, e.g. `dig @1.1.1.1` or `doggo @https://cloudflare-dns.com/dns-query`.
- The `cf` CLI is beta. Non-interactive deletes without `--force` print `Aborted.` and exit 0, so check the result rather than the exit code.
- The legacy Registrar `domains` list endpoint is end-of-life. Use `GET /accounts/{id}/registrar/registrations/{domain}` for `auto_renew` and `expires_at`.
- The MCP's sign-in and the user token aren't the same grant. A call the sign-in can't make comes back refused, naming the permission it needs. `cf` with the user token is the way round it.
