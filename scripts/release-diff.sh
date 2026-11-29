#!/bin/sh
# What a bump changed on each host, as nix store diff-closures prints it: every
# package whose version moved between the system the host ran before the bump
# and the one it runs now, or will run once Shane switches it. The flake-update
# skill reads this for its release notes.
#
#   scripts/release-diff.sh <merged-at> <host>...
#
# <merged-at> is when the bump landed on main, as gh pr view prints mergedAt.
# A host with a system generation newer than that was deployed by the merge.
# If it still has a generation from before the bump, its diff runs on the host,
# from the newest of those to the one it runs. A guest doesn't: it cleans up to
# one generation after every deploy (modules/guest.nix), so its diff is from
# what main built for it before the bump to what it runs. A host with no newer
# generation is switched by hand, so its diff is from what it runs to what main
# builds for it now. Either way the closure main built is evaluated here and
# the two are compared on the runner, which built it, or on this Mac for a Mac,
# then through the cache, and when the host's system is in no store but its
# own, by the names in the two closures, which drops the sizes and pairs
# nothing. Each host is reached as the generated SSH config names it, with the
# user its homelab.sshUser sets. The Deck and the MacBooks are often asleep; a
# host that can't be reached is skipped, with SSH's reason, and so is one whose
# diff fails, so every host gets a diff or a line saying why it has none.
#
# What main builds now is origin/main, fetched first, because a stale one would
# pass for it. What main built before the bump is the commit under the pull
# request GitHub merged at <merged-at>. Commit times can't say which that is: a
# merge commit is stamped a second before its mergedAt, and two pull requests
# can merge seconds apart.
set -eu

merged_at="$1"
shift
root="$(git rev-parse --show-toplevel)"
repo=shaneplunkett/caboodle
if ! git -C "$root" fetch --quiet origin main; then
  echo "release-diff: couldn't fetch origin/main, and a stale one would pass for what main builds" >&2
  exit 1
fi
main="$(git -C "$root" rev-parse origin/main)"
cache="http://cache.home.arpa:5000"
me="$(hostname -s)"
since="$(date -u -d "$merged_at" +%s 2>/dev/null || date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$merged_at" +%s)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# The commit main was at before the bump: the first parent of the earliest
# commit the bump's pull request landed as. A squash lands as one commit and a
# rebase merge as one for each of the pull request's own, and GitHub lists the
# pull request against every one of them.
commit_before_bump() {
  bump="$(gh pr list --repo "$repo" --base main --state merged --limit 100 --json number,mergedAt,mergeCommit \
    --jq ".[] | select((.mergedAt | fromdateiso8601) == $since) | \"\(.number) \(.mergeCommit.oid)\"")" || return
  read -r number commit <<EOF
$bump
EOF
  if [ -z "$commit" ]; then
    echo "release-diff: none of the last 100 pull requests merged to main has mergedAt $merged_at" >&2
    return 1
  fi
  while :; do
    commit="$(git -C "$root" rev-parse --verify --quiet "$commit^")" || return
    landed="$(gh api "repos/$repo/commits/$commit/pulls" --paginate --jq '.[].number')" || return
    echo "$landed" | grep -qx "$number" || break
  done
  echo "$commit"
}
before="$(commit_before_bump)" || before=""

run_on() {
  host="$1"
  shift
  if [ "$host" = "$me" ] || { [ "$host" = mini ] && [ "$me" = mini-server ]; }; then
    sh -c "$*"
  else
    ssh -o BatchMode=yes -o ConnectTimeout=8 "$host" "$*"
  fi
}

# Where a hand-switched host's two closures can be compared: its store if it's
# this Mac, else the runner's.
compare_on() {
  if [ "$1" = local ]; then
    shift
    sh -c "$*"
  else
    shift
    ssh -o BatchMode=yes runner "$*"
  fi
}

# The newest system generation made before the bump, or - when none is left,
# and whether any came after.
cat >"$tmp/generations" <<EOF
  cd /nix/var/nix/profiles
  old=""; oldt=0; after=no
  for g in system-*-link; do
    t=\$(stat -c %Y "\$g" 2>/dev/null || stat -f %m "\$g")
    if [ "\$t" -le $since ]; then
      if [ "\$t" -gt "\$oldt" ]; then old=\$g; oldt=\$t; fi
    else after=yes; fi
  done
  echo "\$after \${old:--} \$(readlink /run/current-system) \$(uname -s)"
EOF

names="sed 's|^/nix/store/[a-z0-9]*-||' | grep -v -e '\\.drv\$' -e '-source\$' | sort -u"

# The system main built for the host at a commit.
built() {
  "$root/scripts/quietly.sh" nix eval --raw "github:$repo/$1#$attr"
}

# The names in a closure, from the host's store or the one its systems are
# compared in, whichever holds it.
closure_names() {
  run_on "$host" "nix path-info -r $1 2>/dev/null | $names" >"$2" 2>/dev/null || true
  [ -s "$2" ] || compare_on "$where" "nix path-info -r $1 2>/dev/null | $names" >"$2" 2>/dev/null || true
  [ -s "$2" ]
}

diff_host() {
  if ! state="$(run_on "$host" "$(cat "$tmp/generations")" 2>"$tmp/ssh-error")"; then
    echo "$host couldn't be reached, so no diff: $(tail -n 1 "$tmp/ssh-error")"
    return
  fi
  read -r after old current kernel <<EOF
$state
EOF
  if [ "$after" = yes ] && [ "$old" != - ]; then
    run_on "$host" "nix store diff-closures /nix/var/nix/profiles/$old $current" ||
      echo "$host couldn't compare its generations, so no diff"
    return
  fi
  case "$kernel" in
    Darwin) attr="darwinConfigurations.$host.system" where=local ;;
    *) attr="nixosConfigurations.$host.config.system.build.toplevel" where=runner ;;
  esac
  if [ "$after" = no ]; then
    from="$current"
    if ! to="$(built "$main")"; then
      echo "$host doesn't evaluate on main, so no diff"
      return
    fi
    echo "(not switched yet: $from -> $to)"
  elif [ -z "$before" ]; then
    echo "$host kept no generation from before the bump and the commit before it couldn't be found, so no diff"
    return
  else
    to="$current"
    if ! from="$(built "$before")"; then
      echo "$host kept no generation from before the bump and doesn't evaluate at $before, so no diff"
      return
    fi
    echo "(no generation from before the bump, so from what main built at $before: $from -> $to)"
  fi
  if compare_on "$where" "nix store diff-closures $from $to 2>/dev/null || nix store diff-closures --store $cache $from $to 2>/dev/null"; then
    return
  fi
  if closure_names "$from" "$tmp/from" && closure_names "$to" "$tmp/to"; then
    echo "(by name only: $host's system is in no store but its own)"
    diff "$tmp/from" "$tmp/to" | grep '^[<>]' | sed 's/^</-/; s/^>/+/' || true
    return
  fi
  echo "$host's two systems aren't both in a store this can read, so no diff"
}

for host in "$@"; do
  echo "# $host"
  diff_host
  echo
done
