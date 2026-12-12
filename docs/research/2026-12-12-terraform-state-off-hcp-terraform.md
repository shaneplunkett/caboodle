# Terraform state off HCP Terraform

- **Question:** With hashicorp getting pwned. Can we have a look into managing tf state somewhere else?
- **Researched:** 2026-12-12, normal

## Sub-questions

1. Does Cloudflare R2 work as a Terraform S3 backend, lock included: answered, a real run against R2 a gap
2. What hosting the state at home takes, with the `pg` and `http` backends: answered, Garage and Forgejo a gap
3. Whether OpenTofu is a clean swap from Terraform 1.17, and what its state encryption does: answered
4. The latest on the incident, and how state gets out of HCP Terraform: answered, restoration date and what was read a gap

## Claims

Each claim ends with its source, the source's date and its verdict. "The bulletin" is
<https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-9-2026/78844>.

### R2 as the backend

- R2 evaluates `If-None-Match` and `If-Match` on PutObject atomically, and of several creates of an absent key at most one succeeds and the rest get 412. <https://developers.cloudflare.com/r2/reference/consistency>, undated, **confirmed**.
- R2's S3 API lists PutObject's conditional operations as implemented. <https://developers.cloudflare.com/r2/api/s3/api/>, undated, **confirmed**.
- R2 doesn't support a conditional PUT. <https://github.com/agentcommunity/agent-identity-discovery/issues/128>, 2026-04-07, **contradicted** by Cloudflare's consistency and S3 API pages.
- Cloudflare's own backend example sets `endpoints.s3` to `https://<account>.r2.cloudflarestorage.com`, region `auto`, `skip_credentials_validation`, `skip_metadata_api_check`, `skip_region_validation`, `skip_requesting_account_id`, `skip_s3_checksum` and `use_path_style`. <https://developers.cloudflare.com/terraform/advanced-topics/remote-backend>, undated, **confirmed**.
- In Terraform's S3 backend `use_lockfile` turns on locking in S3 and is off by default, DynamoDB locking is deprecated, and bucket versioning is "highly recommended". <https://developer.hashicorp.com/terraform/language/backend/s3>, undated, **confirmed**.
- `skip_s3_checksum` doesn't stop the `aws-chunked` encoding and CRC32 trailer on PutObject, so an endpoint that isn't AWS can answer 403, and `AWS_REQUEST_CHECKSUM_CALCULATION=WHEN_REQUIRED` works round it. Reported against IBM COS. <https://github.com/hashicorp/terraform/issues/38337>, 2026-04-01, **unconfirmed** for R2, and still open.
- R2 implements CRC64NVME checksums and not CRC32. <https://developers.cloudflare.com/r2/api/s3/api>, undated, **confirmed**.
- With `use_lockfile`, OpenTofu can retry its conditional PUT, get 412 from the lock it just made, and never release it. Reported on 1.12.1 against R2 and closed as not planned. <https://github.com/opentofu/opentofu/issues/4405>, 2026-09-09, **confirmed** as unfixed up to 1.12.1, with 1.13 unchecked.
- A `skip_s3_checksum` report of corrupted state on Terraform 1.12. <https://github.com/hashicorp/terraform/issues/37203>, 2025-06-03, **superseded** in part by #38337.
- R2 has no bucket versioning: `PutBucketVersioning` and `GetBucketVersioning` are unimplemented. <https://developers.cloudflare.com/r2/api/s3/api>, undated, **confirmed**.
- R2 bucket locks stop deletes and overwrites for a set time, and aren't a version history. <https://developers.cloudflare.com/r2/buckets/bucket-locks/>, undated, **confirmed**.
- Incus's own S3 listener ignores `If-None-Match`, so a lock on it would silently not hold. <https://github.com/lxc/incus/issues/3651>, 2026-07-17, **confirmed**.

### Hosting it at home

- The `pg` backend locks with Postgres advisory locks, has no `force-unlock`, and lets go of the lock when its session drops. <https://developer.hashicorp.com/terraform/language/backend/pg>, undated, **confirmed**.
- `pg` keeps one row per workspace with the state as text, and doesn't encrypt it. <https://developer.hashicorp.com/terraform/language/backend/pg>, undated, **confirmed**.
- `pg` takes its credentials from `conn_str`, `PG_CONN_STR` or the libpq variables. <https://developer.hashicorp.com/terraform/language/backend/pg>, undated, **confirmed**.
- OpenTofu's `pg` backend locks the same way, wants the database to exist first, and is unsafe in parallel before 1.10. <https://opentofu.org/docs/language/settings/backends/pg>, undated, **confirmed**.
- The `http` backend is GET, POST and DELETE for state plus optional LOCK and UNLOCK, with basic auth. OpenTofu's is the same. <https://developer.hashicorp.com/terraform/language/backend/http>, <https://opentofu.org/docs/language/settings/backends/http>, undated, **confirmed**.
- Gitea's package registry is an `http` state backend with locking. <https://docs.gitea.com/1.26/usage/packages/terraform>, undated, **confirmed**.
- Forgejo ships no Terraform state backend. <https://codeberg.org/forgejo/forgejo/pulls/7748>, undated, **unconfirmed**, from a search snippet.
- MinIO's community edition is no longer maintained and points at AIStor. <https://github.com/minio/minio>, undated, **confirmed**.
- Garage's PutObject ignores `If-None-Match`. <https://git.deuxfleurs.fr/Deuxfleurs/garage/issues/1326>, 2026-02-07, **unconfirmed**, from a search snippet.

### OpenTofu

- OpenTofu's latest release is 1.13.11. <https://api.github.com/repos/opentofu/opentofu/releases/latest>, 2026-11-30, **confirmed**.
- Terraform's latest release is 1.17.3. <https://github.com/hashicorp/terraform/releases/tag/v1.17.3>, 2026-12-02, **confirmed**.
- The migration guide is `tofu init`, `tofu plan` expecting no changes, then `tofu apply` to rewrite the state. Its only version-specific path is for Terraform 1.5 and older. <https://opentofu.org/docs/intro/migration/migration-guide/>, undated, **confirmed**.
- OpenTofu's documented migration stops at Terraform 1.15 or 1.16. <https://dev.to/admiral-editor/opentofu-vs-terraform-in-2026-and-how-to-migrate-3omb>, undated, **unconfirmed**, see the test below.
- State encryption happens on the client before anything reaches the backend, and covers state and plan files with separate `state` and `plan` blocks. <https://opentofu.org/docs/language/state/encryption>, undated, **confirmed**.
- The PBKDF2 key provider takes a passphrase of 16 characters or more and runs 600000 iterations by default. The other key providers are AWS KMS, GCP KMS, Azure Key Vault and OpenBao. <https://opentofu.org/docs/language/state/encryption>, undated, **confirmed**.
- Existing state is encrypted by adding an `unencrypted` method as a `fallback`, applying once, then dropping the fallback and setting `enforced = true`. <https://opentofu.org/docs/language/state/encryption>, undated, **confirmed**.
- Encryption doesn't protect against data loss, a replay of old state, or whoever runs `tofu`, and state can't be read without the key. <https://opentofu.org/docs/language/state/encryption>, undated, **confirmed**.
- OpenTofu runs its own registry, mirrors the `hashicorp` namespace, and has frozen those mirrors since the break-in. <https://opentofu.org/blog/supply-chain-26-12-05>, 2026-12-09, **confirmed**.
- The OpenTofu registry serves `cloudflare/cloudflare` 5.30.0, `hetznercloud/hcloud` 1.71.0, `ubiquiti-community/unifi` 0.70.1, `lxc/incus` 1.2.1, `hashicorp/random` 3.9.1 and `hashicorp/external` 2.4.2. `https://registry.opentofu.org/v1/providers/<namespace>/<name>/versions`, 2026-12-12, **confirmed**.
- OpenTofu supports the `cloud` block. <https://opentofu.org/docs/language/settings/backends/configuration/>, undated, **unconfirmed**.

### The incident, and getting state out

- HCP Terraform is still suspended while HashiCorp hardens it, with no restoration date. The bulletin, 2026-12-11, **confirmed**.
- A small subset of customers was affected and told directly, with no public word on what was read. The bulletin, 2026-12-11, **confirmed**.
- The bulletin doesn't mention state files, workspace variables or API tokens, and doesn't ask customers to rotate anything. The bulletin, 2026-12-11, **confirmed**.
- Customers should rotate the cloud keys HCP held. <https://www.nacionale.com/en/articles/hcp-terraform-breach-should-you-rotate-credentials-what-could-be-exposed>, 2026-12-10, **unconfirmed**, a third party's advice.
- `terraform state pull` prints the current state. <https://developer.hashicorp.com/terraform/cli/commands/state/pull>, undated, **confirmed**.
- `terraform init -migrate-state` copies state into a new backend. <https://developer.hashicorp.com/terraform/cli/commands/init>, undated, **confirmed**.
- `terraform state push` refuses a different lineage or an older serial. <https://developer.hashicorp.com/terraform/cli/commands/state/push>, undated, **confirmed**.
- The state versions API lists and downloads every version, and needs HCP Terraform up. <https://developer.hashicorp.com/terraform/cloud-docs/api-docs/state-versions>, undated, **confirmed**.
- HashiCorp documents moving from the `cloud` block to another backend. none found, undated, **unconfirmed**.
- `import` blocks rebuild state for resources that exist, and `plan -generate-config-out` writes their config. <https://developer.hashicorp.com/terraform/language/import>, undated, **confirmed**.

### Checked in this repo

- The status page still reads "Major System Outage" and `app.terraform.io/api/v2/ping` timed out from `code`. <https://status.hashicorp.com/api/v2/summary.json>, 2026-12-12, **confirmed**.
- The deploy for #182 went red at "Apply Terraform", on `init` failing to reach `app.terraform.io`. `gh run view 48887020592`, 2026-12-11, **confirmed**.
- No copy of the state is on `code`. `find` for `*.tfstate` under the home directory, 2026-12-12, **confirmed**.
- Terraform 1.17.2 takes the S3 lock with `IfNoneMatch: "*"` on a `.tflock` object. `internal/backend/remote-state/s3/client.go` at `v1.17.2`, 2026-11-11, **confirmed**.
- OpenTofu 1.13.11 from the flake's nixpkgs reads a format 4 state file written by Terraform 1.17.2 and plans no changes. One `terraform_data` resource and a sensitive output, with no providers. a scratch directory on `code`, 2026-12-12, **confirmed**.
- Postgres runs on the `vex-brain` and `norish` guests, and nothing in the hive runs Gitea, Forgejo or Garage. `modules/services`, 2026-12-12, **confirmed**.
- The backup secrets are filled in by hand from `terraform output`, so the state is the only place the R2 token values live besides agenix. `docs/hetzner/README.md`, 2026-12-12, **confirmed**.

## Gaps

- Nobody ran Terraform or OpenTofu against a real R2 bucket, so the lock and the checksum workaround are read from docs and source, not seen working.
- Whether OpenTofu 1.13 fixed the lock retry bug in #4405.
- Whether OpenTofu keeps everything in a real 1.17 state, such as resource identities. The test had no providers in it.
- Whether HCP Terraform comes back, when, and whether this workspace's state was read.
- Garage's and Forgejo's current support, which came from search snippets.
- GitLab's `http` backend and the dedicated state servers weren't looked at.
