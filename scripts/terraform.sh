#!/bin/sh
# Terraform, from the desktop or the deploy job. The tokens are the
# terraform-*.age secrets in modules/agenix, so nothing is copied into a CI
# secret store. The desktop decrypts them with Shane's key. The runner's agenix
# has already put them in /run/agenix, and the job says so with
# TERRAFORM_SECRETS_DIR, so it needs neither agenix nor the dev shell.
#
#   scripts/terraform.sh               # plan
#   scripts/terraform.sh apply         # plan, then apply that plan
#   scripts/terraform.sh unlock <id>   # take off a lock a killed apply left
#
# The Incus provider reads its client certificate from INCUS_CONF. The job only
# applies what scripts/terraform-guard.sh passes, and the desktop applies anything.
#
# The state is an object in the terraform-state R2 bucket. R2's S3 API takes
# any Cloudflare token as a key pair: the token's ID is the access key, and the
# SHA-256 of its value is the secret key. So the token the provider already
# uses signs the backend too, and the state needs no secret of its own.
#
# Init gets three goes, 20 seconds apart. Terraform's own four retries are over
# inside two seconds, so one bad moment at the backend used to fail the deploy.
set -eu

if [ -z "${TERRAFORM_SECRETS_DIR:-}" ]; then
  if ! command -v terraform >/dev/null 2>&1 || ! command -v agenix >/dev/null 2>&1; then
    exec "$(dirname "$0")/in-dev-shell.sh" "$0" "$@"
  fi
fi

mode="${1:-plan}"
root="$(git rev-parse --show-toplevel)"

creds="$(mktemp -d)"
trap 'rm -rf "$creds"' EXIT
secret() {
  if [ -n "${TERRAFORM_SECRETS_DIR:-}" ]; then
    cat "$TERRAFORM_SECRETS_DIR/terraform-$1"
  else
    (cd "$root/modules/agenix" && agenix -d "terraform-$1.age")
  fi
}

TF_VAR_hcloud_token="$(secret hcloud-token)"
TF_VAR_cloudflare_api_token="$(secret cloudflare-token)"
TF_VAR_access_editor_emails="$(secret access-emails)"
TF_VAR_unifi_api_key="$(secret unifi-token)"
export TF_VAR_hcloud_token TF_VAR_cloudflare_api_token TF_VAR_access_editor_emails TF_VAR_unifi_api_key

account=7d4e6e95bf7ff3d09d92e7903193826b
AWS_ACCESS_KEY_ID="$(printf 'header = "Authorization: Bearer %s"\n' "$TF_VAR_cloudflare_api_token" |
  curl -fsS --config - "https://api.cloudflare.com/client/v4/accounts/$account/tokens/verify" |
  jq -er .result.id)"
AWS_SECRET_ACCESS_KEY="$(printf %s "$TF_VAR_cloudflare_api_token" | sha256sum | cut -d' ' -f1)"
export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY

INCUS_CONF="$creds"
cp "$root/modules/services/incus/terraform.crt" "$INCUS_CONF/client.crt"
(umask 077 && secret incus-key >"$INCUS_CONF/client.key")
export INCUS_CONF

cd "$root/terraform"
for attempt in 1 2 3; do
  if terraform init -reconfigure -input=false -no-color >/dev/null; then
    break
  fi
  if [ "$attempt" -eq 3 ]; then
    echo "terraform: init failed three times, so nothing was planned" >&2
    exit 1
  fi
  echo "terraform: init failed, trying again in 20 seconds" >&2
  sleep 20
done

if [ "$mode" = unlock ]; then
  terraform force-unlock -force "${2:?usage: scripts/terraform.sh unlock <lock ID>}"
  exit
fi

terraform plan -input=false -no-color -lock-timeout=10m -out="$creds/tfplan"

if [ "$mode" = apply ]; then
  if [ -n "${TERRAFORM_SECRETS_DIR:-}" ]; then
    terraform show -json -no-color "$creds/tfplan" >"$creds/tfplan.json"
    "$root/scripts/terraform-guard.sh" "$creds/tfplan.json"
  fi
  terraform apply -input=false -no-color -lock-timeout=10m "$creds/tfplan"
fi
