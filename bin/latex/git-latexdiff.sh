#!/bin/bash - 
# git external diff tool: print the latexdiff of two versions of a .tex file.

set -o nounset                              # Treat unset variables as an error

old="$1"
new="$2"

# Output latexdiff directly to terminal with LaTeX markers
latexdiff --flatten --encoding=UTF-8 "$old" "$new"


