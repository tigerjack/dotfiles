#!/bin/bash - 
# Reopen the zathura windows saved by zathura_session_save.sh.

set -o nounset                              # Treat unset variables as an error
while read -r cmd; do
    echo "# executing $cmd"
    eval "$cmd" > /dev/null &
    disown
    sleep 0.5
done < "$XDG_CACHE_HOME/zathura/zathura_session"




