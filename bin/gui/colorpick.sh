#!/bin/bash - 
# Pick a pixel on screen (slurp + grim) and print its color as #rrggbb.

set -o nounset                              # Treat unset variables as an error
# Taken from https://www.reddit.com/r/wayland/comments/fbhiez/color_picker_eyedropper_on_wayland/
grim -g "$(slurp -p)" - -t png -o | convert png:- -format '%[pixel:s]\n' info:- | awk -F '[(,)]' '{printf("#%02x%02x%02x\n",$2,$3,$4)}'
