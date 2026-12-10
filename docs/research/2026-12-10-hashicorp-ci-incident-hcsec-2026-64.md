# HashiCorp CI incident (HCSEC-2026-64)

- **Question:** Hashicorp has posted a CI incident CVE thingo. Can you check the scope of it and what mitigation we need to do considering we use it and terraform?
- **Researched:** 2026-12-10, normal

## Sub-questions

1. What is the incident (id, dates, what was hit, root cause, real tampering or not): answered, root cause a gap
2. Which products, versions and artefacts are affected or cleared: answered, HCP Terraform customer data a gap
3. What HashiCorp tells customers to do: answered
4. Whether it reaches Terraform as nixpkgs packages it, and whether nixpkgs has responded: answered, git tags a gap

## Claims

Each claim ends with its source, the source's date and its verdict. "The bulletin" is
<https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-9-2026/78844>.

### The incident

- The incident is HCSEC-2026-64, "Security Update Regarding HashiCorp CI Systems", published 7 Dec and updated 8 and 9 Dec. The bulletin, 2026-12-09, **confirmed**.
- It has no CVE id. The bulletin, 2026-12-09, **confirmed**.
- Malicious activity in HashiCorp's CI systems was first identified on 5 Dec. The bulletin, 2026-12-08, **confirmed**.
- There was unauthorized access inside the HCP Terraform environment, and HashiCorp suspended HCP Terraform services to contain it. The bulletin, 2026-12-09, **confirmed**.
- HCP Terraform is still down: the status page reads "Major System Outage", the incident is "investigating", and `app.terraform.io/api/v2/ping` timed out from `code`. <https://status.hashicorp.com/api/v2/summary.json>, 2026-12-10, **confirmed**.
- The Terraform Registry is degraded, with some requests getting 5xx, so some `terraform init` runs fail. <https://status.hashicorp.com/api/v2/summary.json>, 2026-12-10, **confirmed**.
- Two internal HashiCorp GitHub bot accounts were hijacked between 13:59 and 19:54 UTC on 5 Dec. <https://phoenix.security/hashicorp-ci-breach-hcsec-2026-64-release-signing-keys-stolen>, undated, **unconfirmed**.

### What is affected

- Self-managed Terraform, Vault, Packer, Boundary, Consul and Nomad are "not impacted" and out of scope. The bulletin, 2026-12-09, **confirmed** as HashiCorp's position, with its scope assessment still open.
- Release binaries on releases.hashicorp.com are verified authentic, with no version range given. The bulletin, 2026-12-09, **confirmed**.
- HashiCorp-maintained providers are verified for release integrity, naming AWS, Azure and GCP. `random` and `external` are not named. The bulletin, 2026-12-09, **confirmed**.
- Third-party and community providers do not go through HashiCorp's CI or signing and are out of scope. The bulletin, 2026-12-09, **confirmed**.
- The signing key "Signore1" shows no evidence of compromise or exfiltration, and there was no unauthorized successful release signing from 4 to 8 Dec. The bulletin, 2026-12-08, **confirmed** as HashiCorp's finding.
- Release signing keys were stolen. <https://www.decryptiondigest.com/blog/hashicorp-supply-chain-attack-signing-keys-stolen> (undated) and <https://www.aikido.dev/blog/stolen-hashicorp-release-keys-users-at-risk> (2026-12-08), **contradicted** by the bulletin's 8 Dec update.
- A Registry sync token was stolen. <https://blog.ostorlab.co/hashicorp-ci-breach-signing-keys-hcsec-2026-64.html>, 2026-12-08, **unconfirmed**.

### What HashiCorp says to do

- Indicators of compromise: 154.192.25[.]245, 32.197.127[.]15, 84.75.40[.]249, euploading[.]com, app.lhr[.]life. The bulletin, 2026-12-07, **confirmed**.
- HashiCorp recommends: check logs for the indicators, pin providers with lock files, take providers from the Registry, and avoid automated upgrades of Terraform and providers for now. The bulletin, 2026-12-09, **confirmed**.
- HashiCorp is rotating its own credentials and has not asked customers to rotate anything. The bulletin, 2026-12-09, **confirmed**.
- HashiCorp will notify clients if it finds impact to a client or client data. The bulletin, 2026-12-09, **confirmed**.
- No fixed version exists, since this is a breach of infrastructure and not a product bug. The bulletin, 2026-12-09, **confirmed**.
- No change to the signing key, its fingerprint or the checksum procedure has been announced. The bulletin, 2026-12-09, **confirmed**.
- Terraform v1.17.3, released 2 Dec, is dependency bumps and a Go 1.26.11 build, with no security note. <https://github.com/hashicorp/terraform/releases/tag/v1.17.3>, 2026-12-02, **confirmed**.

### nixpkgs

- nixpkgs builds `terraform` from the `hashicorp/terraform` git tag with `buildGoModule` and pinned hashes, not from release binaries. <https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/te/terraform/package.nix>, 2026-12-02, **confirmed**.
- nixpkgs master and nixos-unstable carry 1.17.3, from PR #596625 merged 2 Dec, before the incident. <https://github.com/NixOS/nixpkgs/pull/596625>, 2026-12-02, **confirmed**.
- nixpkgs issue #599511 asks to freeze automatic HashiCorp updates until the investigation ends, and is open with no comments. <https://github.com/NixOS/nixpkgs/issues/599511>, 2026-12-08, **confirmed**.
- `terraform init` checks a provider's signed checksums at first install and checks later downloads against the lock file's hashes. <https://developer.hashicorp.com/terraform/language/files/dependency-lock>, undated, **confirmed**.

### Checked in this repo

- `code` runs Terraform 1.17.2 from a nixpkgs pinned on 1 Dec. `terraform version` and `flake.lock`, 2026-12-10, **confirmed**.
- `hashicorp/random` 3.9.1 and `hashicorp/external` 2.4.2 were released on 11 Sep, and their lock file blocks are unchanged since 14 Nov. GitHub releases and `git show 1c1b99c0:terraform/.terraform.lock.hcl`, 2026-12-10, **confirmed**.
- Renovate changed the lock file on 5 Dec at 19:01 and 19:04 UTC (#150, #151), moving `hcloud`, `unifi` and `cloudflare` only. `git log -- terraform/.terraform.lock.hcl`, 2026-12-05, **confirmed**.
- Every `zh:` hash the lock file holds for those three versions is in the provider's own `SHA256SUMS` on its GitHub release. GitHub release assets of each provider, 2026-12-10, **confirmed**.
- The state holds the storage box passwords and the Cloudflare account tokens for backups and ACME, as resource attributes. `terraform/hetzner.tf`, `terraform/cloudflare-r2.tf` and `terraform/cloudflare.tf`, 2026-12-10, **confirmed**.
- The provider tokens (Hetzner, Cloudflare, UniFi, Incus) reach Terraform as environment variables on the machine that runs it. `scripts/terraform.sh`, 2026-12-10, **confirmed**.

## Gaps

- The root cause. The bulletin gives none, and the bot-account story comes from a secondary source.
- Whether HCP Terraform customer data was read: stored state, variables or API tokens. The bulletin names none of them and only promises to notify affected clients.
- When HCP Terraform comes back.
- Whether any git tag in `hashicorp/terraform` was moved. The bulletin covers commits and merges on main and release branches and says nothing about tags.
- The workspace's execution mode couldn't be read while HCP Terraform is down. The script implies local, since the plan reaches LAN addresses and reads a certificate from disk.
- No IBM security bulletin turned up.
