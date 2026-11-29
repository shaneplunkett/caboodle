#!/bin/sh
# The gate: the one check for this repo. Pre-commit, CI and the agents'
# hooks all run exactly this, so there's one answer to "is the repo clean".
# Terraform is checked offline: validate needs the providers' schemas but
# not the backend, so it runs without any tokens. It keeps its own data dir
# because init reads the backend a real run recorded in terraform/.terraform,
# then asks for a token even with -backend=false. The plan stays in CI.
set -eu
cd "$(git rev-parse --show-toplevel)"
TF_DATA_DIR="$(git rev-parse --absolute-git-dir)/check-terraform"
export TF_DATA_DIR

scripts/check-suppressions.sh

modules/services/github-runner/job-started-test.sh

git ls-files --cached --others --exclude-standard -z '*.nix' | xargs -0 -r nixfmt --check
statix check .
deadnix --fail .

ruff format --check .
ruff check .
git ls-files --cached --others --exclude-standard -z '*.py' | xargs -0 -r mypy

biome ci --colors=off --error-on-warnings .

git ls-files --cached --others --exclude-standard -z '*.sh' | xargs -0 -r shfmt -d
git ls-files --cached --others --exclude-standard -z '*.sh' | xargs -0 -r shellcheck
scripts/test-build-linux-hosts.sh
scripts/terraform-guard-test.sh >/dev/null
scripts/terraform-changed-test.sh >/dev/null
scripts/report-deploy-failure-test.sh >/dev/null
scripts/release-diff-test.sh >/dev/null

unformatted="$(git ls-files --cached --others --exclude-standard -z '*.go' | xargs -0 -r gofmt -l)"
if [ -n "$unformatted" ]; then
  echo "gofmt would change:"
  echo "$unformatted"
  exit 1
fi

terraform fmt -check -recursive terraform
if ! init="$(terraform -chdir=terraform init -backend=false -input=false -no-color 2>&1)"; then
  echo "$init"
  exit 1
fi
terraform -chdir=terraform validate -no-color
tflint --chdir=terraform --recursive --config "$PWD/terraform/.tflint.hcl" -f compact
