#!/bin/bash - 
# Focus a sway window picked from a wofi list.

set -o nounset                              # Treat unset variables as an error
swaymsg -t get_tree |
 jq -r '.nodes[].nodes[] | if .nodes then [recurse(.nodes[])] else [] end + .floating_nodes | .[] | select(.nodes==[]) | ((.id | tostring) + " " + .name)' |
 wofi --show dmenu | {
   read -r id name
   swaymsg "[con_id=$id]" focus
}
