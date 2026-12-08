#!/bin/bash - 
# Open N terminals (default 1) in the current directory. Usage: spawn_x_terminals_into_pwd.sh [N]

set -o nounset                              # Treat unset variables as an error
# check https://stackoverflow.com/a/2013589/2326627 or https://unix.stackexchange.com/a/122848/85082 for this syntax
n="${1:-1}"
i=1
curdir=$PWD
if [ "$TERMINAL" = "termite" ]; then
    while [ "$i" -le "$n" ]; do
	termite -d "$curdir" &
	i=$((i+1))
    done
elif [ "$TERMINAL" = "urxvt" ]; then
    while [ "$i" -le "$n" ]; do
	urxvt -e sh -c "cd $curdir && bash" &
	i=$((i+1))
    done
elif [ "$TERMINAL" = "kitty" ]; then
    while [ "$i" -le "$n" ]; do
	kitty sh -c "cd $curdir && bash" &
	i=$((i+1))
    done
fi
