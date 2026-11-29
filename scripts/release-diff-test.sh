#!/bin/sh
# Tests scripts/release-diff.sh against a throwaway repo and hosts it plays
# here, so it reaches no machine, asks GitHub nothing and evaluates nothing. A
# fake ssh answers the generations question from a line per host and runs
# anything else against a fake nix, whose stores are folders of closures under
# $work/stores. A fake gh answers from the pull requests written down under
# $work/github. A fake quietly.sh names the system main "built" after the host
# and the commit's subject. Passes print to stdout and failures to stderr, so
# scripts/check.sh can stay quiet about the passes.
set -eu

script="$(cd "$(dirname "$0")" && pwd)/release-diff.sh"

# A pre-commit hook runs with git's variables pointing at the real repo, and a
# commit here would write to its index. Config from outside could sign or hook.
for name in $(git rev-parse --local-env-vars); do
  unset "$name"
done
GIT_CONFIG_GLOBAL=/dev/null
GIT_CONFIG_NOSYSTEM=1
GIT_AUTHOR_NAME=tester
GIT_AUTHOR_EMAIL=test@example.com
GIT_COMMITTER_NAME=tester
GIT_COMMITTER_EMAIL=test@example.com
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
failures=0

ok() { echo "ok - $1"; }
not_ok() {
  echo "not ok - $1" >&2
  failures=$((failures + 1))
}

mkdir -p "$work/bin" "$work/hosts" "$work/github/landed"

cat >"$work/bin/hostname" <<'SHIM'
#!/bin/sh
echo testbox
SHIM

cat >"$work/bin/ssh" <<SHIM
#!/bin/sh
while [ "\$1" = -o ]; do shift 2; done
host="\$1"
shift
if [ ! -e "$work/hosts/\$host" ]; then
  echo "ssh: connect to host \$host port 22: Connection timed out" >&2
  exit 255
fi
case "\$*" in
  *'system-*-link'*) cat "$work/hosts/\$host" ;;
  *) FAKE_HOST="\$host" sh -c "\$*" ;;
esac
SHIM

cat >"$work/bin/nix" <<SHIM
#!/bin/sh
store="$work/stores/\$FAKE_HOST"
where="\$FAKE_HOST"
case "\$1 \$2" in
  "store diff-closures")
    shift 2
    if [ "\$1" = --store ]; then
      store="$work/stores/cache"
      where=cache
      shift 2
    fi
    if [ ! -e "\$store/\${1##*/}" ] || [ ! -e "\$store/\${2##*/}" ]; then
      echo "error: path is not valid" >&2
      exit 1
    fi
    echo "compared on \$where: \$1 -> \$2"
    ;;
  "path-info -r")
    if [ ! -e "\$store/\${3##*/}" ]; then
      echo "error: path '\$3' is not valid" >&2
      exit 1
    fi
    cat "\$store/\${3##*/}"
    ;;
  *)
    echo "fake nix: unexpected \$*" >&2
    exit 1
    ;;
esac
SHIM

cat >"$work/bin/gh" <<SHIM
#!/bin/sh
for filter; do :; done
case "\$1 \$2" in
  "pr list") jq -r -s "\$filter" "$work/github/merged" ;;
  "api repos/shaneplunkett/caboodle/commits/"*)
    commit="\${2#*/commits/}"
    commit="\${commit%/pulls}"
    if [ -e "$work/github/landed/\$commit" ]; then
      jq -r "\$filter" "$work/github/landed/\$commit"
    fi
    ;;
  *)
    echo "fake gh: unexpected \$*" >&2
    exit 1
    ;;
esac
SHIM

# Main on GitHub. The checkout is cloned before anything but the first commit
# lands, so its origin/main is stale until the script fetches.
git init --quiet --initial-branch=main "$work/upstream"
commit() {
  GIT_COMMITTER_DATE="$2" git -C "$work/upstream" commit --quiet --allow-empty --message "$1"
  git -C "$work/upstream" rev-parse HEAD
}
# A pull request, when GitHub merged it, and the commits it landed as.
merged() {
  number="$1"
  at="$2"
  shift 2
  for landed in "$@"; do
    echo "[{\"number\":$number}]" >"$work/github/landed/$landed"
  done
  echo "{\"number\":$number,\"mergedAt\":\"$at\",\"mergeCommit\":{\"oid\":\"$landed\"}}" >>"$work/github/merged"
}
commit older 2026-11-27T09:58:33+11:00 >/dev/null
git clone --quiet "$work/upstream" "$work/repo"
mkdir "$work/repo/scripts"

# The weekly bump, eleven seconds after an unrelated merge. GitHub stamps a
# merge commit a second before the mergedAt the script is given.
merged_at=2026-11-28T18:34:01Z
before="$(commit before 2026-11-28T18:33:49Z)"
merged 135 2026-11-28T18:33:50Z "$before"
merged 136 "$merged_at" "$(commit bump 2026-11-28T18:34:00Z)"
second="$(commit second 2026-11-28T18:42:19Z)"
merged 137 2026-11-28T18:42:20Z "$second"
# A bump made by hand lands as its two commits, rebased in the same second.
rebased_at=2026-11-28T19:00:01Z
merged 138 "$rebased_at" "$(commit rebased-one 2026-11-28T19:00:00Z)" "$(commit rebased-two 2026-11-28T19:00:00Z)"

cat >"$work/repo/scripts/quietly.sh" <<SHIM
#!/bin/sh
for ref; do :; done
echo "\$ref" >>"$work/evals"
commit="\${ref%%#*}"
commit="\${commit##*/}"
host="\${ref#*Configurations.}"
host="\${host%%.*}"
if [ "\$host" = broken ]; then
  echo "error: attribute 'broken' missing" >&2
  exit 1
fi
echo "/nix/store/\$host-at-\$(git log -1 --format=%s "\$commit")"
SHIM
chmod +x "$work/bin/hostname" "$work/bin/ssh" "$work/bin/nix" "$work/bin/gh" "$work/repo/scripts/quietly.sh"

cd "$work/repo"

# What each host answers: whether a generation came after the bump, its newest
# one from before, the system it runs, and its kernel.
plays() {
  echo "$2 $3 /nix/store/$1-now Linux" >"$work/hosts/$1"
}
# Closures in a store, each as the paths nix path-info -r would list.
in_store() {
  store="$work/stores/$1"
  shift
  mkdir -p "$store"
  for path in "$@"; do
    echo /nix/store/aaaa-glibc-2.42 >"$store/$path"
  done
}

# The runner answers SSH, and is only ever asked to compare.
touch "$work/hosts/runner"

plays guest yes -
in_store runner guest-at-before guest-at-second guest-now

plays kept yes system-41-link
in_store kept system-41-link kept-now

plays byhand no system-7-link
in_store runner byhand-now byhand-at-rebased-two

plays broken yes -

plays cached yes -
in_store runner cached-now
in_store cache cached-at-before cached-now

plays alone no -
in_store alone alone-now
in_store runner alone-at-rebased-two
cat >>"$work/stores/alone/alone-now" <<'CLOSURE'
/nix/store/bbbb-openssl-3.5.0
/nix/store/cccc-openssl-3.5.0.drv
/nix/store/dddd-nixpkgs-source
CLOSURE
echo /nix/store/eeee-openssl-3.6.0 >>"$work/stores/runner/alone-at-rebased-two"

plays lost yes -
in_store runner lost-now

status=0
PATH="$work/bin:$PATH" "$script" "$merged_at" \
  asleep guest broken kept byhand cached alone lost >"$work/out" 2>"$work/stderr" || status=$?

# The lines a host got, between its heading and the blank line that ends them.
section() {
  awk -v heading="# $1" '$0 == heading { on = 1; next } on && $0 == "" { exit } on' "$work/out"
}
has() {
  if section "$1" | grep -qxF -- "$3"; then
    ok "$2"
  else
    not_ok "$2 ($1 got: $(section "$1"))"
  fi
}
lacks() {
  if section "$1" | grep -qF -- "$3"; then
    not_ok "$2 ($1 got: $(section "$1"))"
  else
    ok "$2"
  fi
}

if [ "$status" = 0 ]; then
  ok "hosts with no diff don't fail the run"
else
  not_ok "the run exited $status: $(cat "$work/stderr")"
fi

has asleep "a host that can't be reached is skipped with SSH's reason" \
  "asleep couldn't be reached, so no diff: ssh: connect to host asleep port 22: Connection timed out"

has guest "a guest with one generation diffs from what main built under the bump, however close the merge before" \
  "compared on runner: /nix/store/guest-at-before -> /nix/store/guest-now"
has guest "and says which commit that was" \
  "(no generation from before the bump, so from what main built at $before: /nix/store/guest-at-before -> /nix/store/guest-now)"

has broken "a host that doesn't evaluate is skipped by name" \
  "broken kept no generation from before the bump and doesn't evaluate at $before, so no diff"

has kept "a host that kept its old generation diffs its own generations" \
  "compared on kept: /nix/var/nix/profiles/system-41-link -> /nix/store/kept-now"
if grep -q 'Configurations\.kept\.' "$work/evals"; then
  not_ok "a host that kept its old generation was evaluated"
else
  ok "and costs no evaluation"
fi

has byhand "a hand-switched host diffs from what it runs to what main builds, fetched first" \
  "compared on runner: /nix/store/byhand-now -> /nix/store/byhand-at-rebased-two"
has byhand "and says it isn't switched yet" \
  "(not switched yet: /nix/store/byhand-now -> /nix/store/byhand-at-rebased-two)"

has cached "a closure the runner dropped is compared through the cache" \
  "compared on cache: /nix/store/cached-at-before -> /nix/store/cached-now"

has alone "a system in no store but its host's is compared by name" \
  "(by name only: alone's system is in no store but its own)"
has alone "by name, a package that left is a minus" "- openssl-3.5.0"
has alone "and one that arrived is a plus" "+ openssl-3.6.0"
lacks alone "a package in both closures isn't listed" glibc
lacks alone "derivations aren't packages" .drv
lacks alone "sources aren't packages" source

has lost "a closure in no store is skipped by name" \
  "lost's two systems aren't both in a store this can read, so no diff"

PATH="$work/bin:$PATH" "$script" "$rebased_at" guest >"$work/out" 2>"$work/stderr" || true
has guest "a bump that landed as two commits diffs from what main built under the first" \
  "(no generation from before the bump, so from what main built at $second: /nix/store/guest-at-second -> /nix/store/guest-now)"

PATH="$work/bin:$PATH" "$script" 2026-11-28T18:34:00Z guest byhand >"$work/out" 2>"$work/stderr" || true
has guest "a time no pull request merged at leaves a guest skipped by name" \
  "guest kept no generation from before the bump and the commit before it couldn't be found, so no diff"
if grep -q "pull request" "$work/stderr"; then
  ok "and says so on stderr"
else
  not_ok "stderr was: $(cat "$work/stderr")"
fi
has byhand "and a hand-switched host still gets its diff" \
  "compared on runner: /nix/store/byhand-now -> /nix/store/byhand-at-rebased-two"

git remote set-url origin "$work/gone"
if PATH="$work/bin:$PATH" "$script" "$merged_at" byhand >"$work/out" 2>"$work/stderr"; then
  not_ok "a main it can't fetch should stop the run"
elif [ -s "$work/out" ]; then
  not_ok "a main it can't fetch still printed: $(cat "$work/out")"
elif ! grep -q "couldn't fetch origin/main" "$work/stderr"; then
  not_ok "a main it can't fetch (stderr was: $(cat "$work/stderr"))"
else
  ok "a main it can't fetch stops the run, since a stale one would pass for what main builds"
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures failed" >&2
  exit 1
fi
