#!/bin/bash - 
# Save the command lines of the open zathura windows (except the one emacs spawns)
# to $XDG_CACHE_HOME/zathura/zathura_session; reopen them with zathura_session_restore.sh.

set -o nounset                              # Treat unset variables as an error
mkdir -p "$XDG_CACHE_HOME/zathura"
# exclude the zathura spawned by emacs
pgrep -ax zathura | grep -v emacs | awk '{
    quote = 0;
    for(i=2; i<=NF; i++) {
        if ($i == "--") {
            printf "%s ", $i;      # Print the '--' token
            quote = 1;             # Set flag to start quoting
        } else if (quote == 1) {
            printf "\"%s", $i;     # Start quote before the first file path token
            quote = 2;             # Set flag to indicate quoting is active
        } else if (quote == 2) {
            printf " %s", $i;      # Continue printing inside quotes
        } else {
            printf "%s%s", $i, (i==NF?"\n":" ");  # Normal printing before the '--'
        }
    }
    if (quote == 2) printf "\"\n";  # Close the quote at the end of the file path
}' > "$XDG_CACHE_HOME/zathura/zathura_session"

