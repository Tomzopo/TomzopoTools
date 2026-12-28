#!/bin/bash
# Switches the game between the working copy and a release, and builds releases.
set -euo pipefail
cd "$(dirname "$0")"
REPO=$PWD NAME=TomzopoTools
ALL=("$NAME" "${NAME}_Gear" "${NAME}_Consumables" "${NAME}_Export") # the core, then its modules; each is an addon to the game
ADDONS=${WOW_ADDONS:-/Applications/World of Warcraft/_forever_/Interface/AddOns}
TARGET=$ADDONS/$NAME # the core's; which version the game uses goes by this one
CARGO_TOML=tools/Cargo.toml

need_cargo() { command -v cargo >/dev/null || { echo "The tools need Rust: see https://rustup.rs" >&2; exit 1; }; }
tools() { cargo run -q --locked --manifest-path "$CARGO_TOML" -- "$@"; } # builds them first if they've changed

latest() { git describe --tags --abbrev=0 --match 'v*' "$@" 2>/dev/null || echo none; } # betas too, unless excluded

finish_release() { # folder with the addons, tag. The packager does the same for CurseForge.
  local name core=$1/$NAME/Core.lua toc
  sed '/--@do-not-package@/,/--@end-do-not-package@/d' "$core" > "$core.tmp"
  mv "$core.tmp" "$core"
  for name in "${ALL[@]}"; do
    toc=$1/$name/$name.toc
    sed -e '/#@do-not-package@/,/#@end-do-not-package@/d' -e "s/@project-version@/$2/" "$toc" > "$toc.tmp"
    mv "$toc.tmp" "$toc"
  done
  rm -f "$1/$NAME/Dev.lua" "$1/$NAME/DevInfo.lua"
}

next_version() { # feature or fix. The next beta after the latest tag; the first number is only raised by hand.
  local from; from=$(latest)
  [[ $from =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)(-(alpha|beta))?$ ]] || {
    echo "Can't count on from $from. Give the whole version this time, like v1.2.3-beta" >&2; return 1; }
  if [ "$1" = feature ]; then echo "v${BASH_REMATCH[1]}.$((BASH_REMATCH[2] + 1)).0-beta"
  else echo "v${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] + 1))-beta"; fi
}

export_release() { # tag, folder
  git archive "$1" "${ALL[@]}" | tar -x -C "$2"
  finish_release "$2" "$1"
}

remove_installed() { # a symlink is just unlinked; a real folder is kept in .cache/replaced
  local name at
  for name in "${ALL[@]}"; do # look at all of them before touching any
    at=$ADDONS/$name
    [ -L "$at" ] || [ ! -e "$at" ] || [ -f "$at/$name.toc" ] || { echo "$at doesn't look like this addon; leaving it alone." >&2; exit 1; }
  done
  for name in "${ALL[@]}"; do
    at=$ADDONS/$name
    if [ -L "$at" ]; then rm "$at"
    elif [ -e "$at" ]; then
      mkdir -p .cache/replaced
      mv "$at" ".cache/replaced/$name-$(date +%Y%m%d-%H%M%S)-$$"
    fi
  done
}

worktrees() { # a line each, main checkout first: name, branch (- if none), path
  local line path="" branch name main=""
  { git worktree list --porcelain; echo; } | while IFS= read -r line; do
    case $line in
      "worktree "*) path=${line#worktree } branch=- ;;
      "branch "*) branch=${line#branch refs/heads/} ;;
      "") [ -n "$path" ] || continue
        name=$(basename "$path")
        if [ -z "$main" ]; then main=$path name=main
        elif [ "$name" = "$(basename "$main")" ]; then name=$(basename "$(dirname "$path")"); fi # .../topaz-lake/TomzopoTools
        printf '%s\t%s\t%s\n' "$name" "$branch" "$path"
        path="" ;;
    esac
  done
}

find_worktree() { # name or branch; names win. Prints the path.
  worktrees | awk -F'\t' -v want="$1" '$1 == want && !n { n = $3 } $2 == want && !b { b = $3 } END { print n ? n : b }'
}

lua_string() { printf '"%s"' "$(printf %s "$1" | sed 's/[\\"]/\\&/g')"; }

write_dev_info() { # checkout. What the dev window shows, since addons can't run Git.
  [ -f "$1/$NAME/Dev.lua" ] || return 0 # its branch is from before the dev window
  local name
  name=$(worktrees | awk -F'\t' -v path="$1" '$3 == path { print $1 }')
  cat > "$1/$NAME/DevInfo.lua" <<L
-- Written by ./addon.sh dev. Not in Git.
local _, ns = ...
ns.devInfo = {
  version = $(lua_string "$(git -C "$1" describe --tags --always --match 'v*')"),
  worktree = $(lua_string "${name:-$(basename "$1")}"),
  branch = $(lua_string "$(git -C "$1" branch --show-current)"),
  date = $(lua_string "$(date '+%Y-%m-%d %H:%M')"),
}
L
}

case "${1:-}" in
  setup)
    need_cargo
    cargo build -q --locked --manifest-path "$CARGO_TOML" ;;
  test)
    need_cargo
    cargo test -q --locked --manifest-path "$CARGO_TOML" # the tools' own
    tools test "$REPO"
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT # again as a release has it
    cp -R "${ALL[@]}" "$tmp/"
    finish_release "$tmp" v0.0.0
    tools test "$tmp" --release ;;
  dev)
    if [ "${2:-}" = list ]; then
      used=$(readlink "$TARGET" || true)
      worktrees | while IFS=$'\t' read -r name branch path; do
        mark=" "; [ "$used" != "$path/$NAME" ] || mark="*"
        [ "$branch" != - ] || branch="(no branch)"
        printf '%s %-20s %-20s %s\n' "$mark" "$name" "$branch" "$path"
      done
      echo "* is the one the game uses"
      exit
    fi
    [ -d "$ADDONS" ] || { echo "No AddOns folder at $ADDONS" >&2; exit 1; }
    from=$REPO
    if [ -n "${2:-}" ]; then
      from=$(find_worktree "$2")
      [ -n "$from" ] || { echo "No worktree or branch called $2. See ./addon.sh dev list" >&2; exit 1; }
    fi
    [ -f "$from/$NAME/$NAME.toc" ] || { echo "No addon in $from" >&2; exit 1; }
    write_dev_info "$from"
    remove_installed
    for name in "${ALL[@]}"; do
      [ ! -d "$from/$name" ] || ln -s "$from/$name" "$ADDONS/$name" # its branch may be from before a module
    done
    echo "Game now uses $from. /reload after each change; restart the game if files were added." ;;
  release)
    [ -d "$ADDONS" ] || { echo "No AddOns folder at $ADDONS" >&2; exit 1; }
    case "${2:-}" in
      "") tag=$(latest --exclude '*-*') ;;
      beta) tag=$(latest) ;;
      *) tag=$2 ;;
    esac
    git rev-parse -q --verify "refs/tags/$tag" >/dev/null || { echo "No such release: $tag" >&2; exit 1; }
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    export_release "$tag" "$tmp"
    remove_installed
    for name in "${ALL[@]}"; do mv "$tmp/$name" "$ADDONS/$name"; done
    echo "Game now uses $tag." ;;
  tag)
    v=${2:-}
    case $v in feature|fix) v=$(next_version "$v") ;; esac
    # The packager publishes anything that isn't an alpha or beta as a full release.
    [[ $v =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta))?$ ]] || {
      echo "Usage: ./addon.sh tag feature, fix, or a version like v1.2.3 or v1.2.3-beta (latest is $(latest))" >&2; exit 1; }
    ! git rev-parse -q --verify "refs/tags/$v" >/dev/null || { echo "$v already exists." >&2; exit 1; }
    [ -z "$(git status --porcelain)" ] || { echo "Commit your changes first." >&2; exit 1; }
    "$0" test
    git tag -a "$v" -m "$v"
    mkdir -p dist
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    export_release "$v" "$tmp"
    cp LICENSE THIRD_PARTY.md "$tmp/$NAME/" # both licences have to go with it
    rm -f "dist/$NAME-$v.zip"
    (cd "$tmp" && zip -qrX "$REPO/dist/$NAME-$v.zip" "${ALL[@]}")
    echo "Tagged $v and built dist/$NAME-$v.zip"
    echo "To send it to GitHub: git push origin main $v" ;;
  data)
    need_cargo
    mkdir -p .cache
    if [ -d .cache/forever ]; then git -C .cache/forever pull -q --ff-only
    else git clone -q --depth 1 https://github.com/wowsims/forever.git .cache/forever; fi
    tools data .cache/forever "$REPO"
    "$0" test
    git --no-pager diff --stat ;;
  status)
    if [ -L "$TARGET" ]; then echo "Game: dev, linked to $(readlink "$TARGET")"
    elif [ -d "$TARGET" ]; then echo "Game: release copy, $(sed -n 's/^## Version: *v*/v/p' "$TARGET/$NAME.toc")"
    else echo "Game: not installed"; fi
    for name in "${ALL[@]}"; do
      [ -e "$ADDONS/$name" ] || [ ! -e "$TARGET" ] || echo "Not in the game yet: $name. Run ./addon.sh dev, then restart the game"
    done
    echo "Repo: $(git describe --tags --always --match 'v*') on $(git branch --show-current)"
    echo "Latest release: $(latest --exclude '*-*'), latest including betas: $(latest)" ;;
  *)
    cat <<'H'
./addon.sh dev             the game uses this working copy (symlink)
./addon.sh dev NAME        the same for another worktree, by its name or branch; "main" is the main checkout
./addon.sh dev list        the worktrees, and which one the game uses
./addon.sh release [vX]    the game uses a copy of a release: the latest full one by default, or "beta" for the newest
./addon.sh status          which one is in use
./addon.sh test            run the tests
./addon.sh data            refresh the gear lists and consumables from WowSims
./addon.sh tag feature     test, tag this commit as the next beta and build a zip: v1.2.3 to v1.3.0-beta
./addon.sh tag fix         the same for bug fixes and very minor features: v1.2.3 to v1.2.4-beta
./addon.sh tag vX          the same with a version of your own, like v2.0.0 or v2.0.0-beta
./addon.sh setup           build the tools for the tests and data; needs Rust. The others do it too if needed
H
  ;;
esac
