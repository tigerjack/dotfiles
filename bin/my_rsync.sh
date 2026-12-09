#!/bin/bash - 
# Rsync the current project dir to <server>:<root>/, skipping what my_rsync_filter.txt excludes.
# Run it from the project root. Usage: my_rsync.sh <server> <server_root_dir> [filter_file]

set -o nounset                              # Treat unset variables as an error
PROJECT="$(basename "$PWD")"
PROJECT_ROOT="$(dirname "$PWD")"
SERVER=$1
SERVER_ROOT=$2
FILTERS="${3:-$HOME/bin/my_rsync_filter.txt}"
echo "Project: $PROJECT, root: $PROJECT_ROOT, server: $SERVER, root: $SERVER_ROOT, filters: $FILTERS"
#
rsync -avz --info=progress2 \
  --filter="merge $FILTERS" \
  "$PROJECT_ROOT/$PROJECT" "$SERVER":"$SERVER_ROOT"/

