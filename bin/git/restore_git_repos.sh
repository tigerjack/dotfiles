#!/bin/bash - 
# Re-clone the repos listed by list_git_repos.sh and re-add their other remotes.

set -o nounset                              # Treat unset variables as an error
# Usage: restore_git_repos.sh <repos.json> <vc_folder>   (list made by list_git_repos.sh)
LIST_FILE="${1:-}"
BASE_DIR="${2:-}"

[[ -z "$LIST_FILE" || -z "$BASE_DIR" ]] && { echo "Usage: $0 <repos.json> <vc>"; exit 1; }

mkdir -p "$BASE_DIR"

jq -c '.[]' "$LIST_FILE" | while read -r repo; do
    path=$(echo "$repo" | jq -r '.path')
    target="$BASE_DIR/$path"
    mkdir -p "$(dirname "$target")"

    # Skip if already exists
    if [[ -d "$target/.git" ]]; then
        echo "Skipping $path (already exists)"
        continue
    fi

    origin=$(echo "$repo" | jq -r '.remotes.origin // empty')
    if [[ -z "$origin" ]]; then
        echo "No origin for $path, skipping clone"
        continue
    fi

    echo "Cloning $origin into $target"
    git clone "$origin" "$target"

    # Add other remotes
    jq -r '.remotes | to_entries[] | select(.key != "origin") | "\(.key) \(.value)"' <<< "$repo" | \
    while read -r name url; do
        git -C "$target" remote add "$name" "$url"
        echo "  Added remote $name -> $url"
    done
done


