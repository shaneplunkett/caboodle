#!/bin/sh
# Tests scripts/release-diff.sh against a throwaway repo and hosts it plays
# here, so it reaches no machine and evaluates nothing. A fake ssh answers the
# generations question from a line per host and runs anything else against a
# fake nix, whose stores are folders of closures under $work/stores. A fake
# quietly.sh names the system main "built" after the host and the commit's
# subject. Passes print to stdout and failures to stderr, so scripts/check.sh
# can stay quiet about the passes.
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

mkdir -p "$work/bin" "$work/hosts" "$work/repo/scripts"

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
chmod +x "$work/bin/hostname" "$work/bin/ssh" "$work/bin/nix" "$work/repo/scripts/quietly.sh"

# Main as the weekly bump leaves it. GitHub stamped the bump's merge commit a
# second before the mergedAt the script is given.
merged_at=2026-11-28T18:34:01Z
git init --quiet --initial-branch=main "$work/repo"
cd "$work/repo"
commit() {
  GIT_COMMITTER_DATE="$2" git commit --quiet --allow-empty --message "$1"
}
commit older 2026-11-27T09:58:33+11:00
commit before 2026-11-28T11:44:10+11:00
commit bump 2026-11-28T18:34:00Z
commit second 2026-11-28T18:42:19Z
git update-ref refs/remotes/origin/main HEAD
before="$(git rev-parse HEAD~2)"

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
in_store runner guest-at-before guest-now

plays kept yes system-41-link
in_store kept system-41-link kept-now

plays byhand no system-7-link
in_store runner byhand-now byhand-at-second

plays broken yes -

plays cached yes -
in_store runner cached-now
in_store cache cached-at-before cached-now

plays alone no -
in_store alone alone-now
in_store runner alone-at-second
cat >>"$work/stores/alone/alone-now" <<'CLOSURE'
/nix/store/bbbb-openssl-3.5.0
/nix/store/cccc-openssl-3.5.0.drv
/nix/store/dddd-nixpkgs-source
CLOSURE
echo /nix/store/eeee-openssl-3.6.0 >>"$work/stores/runner/alone-at-second"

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

has guest "a guest with one generation diffs from what main built before the bump" \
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

has byhand "a hand-switched host diffs from what it runs to what main builds" \
  "compared on runner: /nix/store/byhand-now -> /nix/store/byhand-at-second"
has byhand "and says it isn't switched yet" \
  "(not switched yet: /nix/store/byhand-now -> /nix/store/byhand-at-second)"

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

PATH="$work/bin:$PATH" "$script" 2026-11-27T09:59:00+11:00 guest >"$work/out" 2>"$work/stderr" || true
has guest "a bump with less than a minute of main before it is skipped by name" \
  "guest kept no generation from before the bump and main has no commit that old, so no diff"

if [ "$failures" -gt 0 ]; then
  echo "$failures failed" >&2
  exit 1
fi
