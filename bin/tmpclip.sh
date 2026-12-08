#!/bin/bash - 
# Dump the clipboard into /tmp/xclipfile and print that path.

set -o nounset                              # Treat unset variables as an error
FILE=/tmp/xclipfile
xclip -sel clip -o > "$FILE"
# To return the file name 
echo "$FILE"
