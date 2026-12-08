#!/bin/bash - 
#===============================================================================
#
#          FILE: git-latexdiff.sh
# 
#         USAGE: ./git-latexdiff.sh 
# 
#   DESCRIPTION: 
# 
#       OPTIONS: ---
#  REQUIREMENTS: ---
#          BUGS: ---
#         NOTES: ---
#        AUTHOR: YOUR NAME (), 
#  ORGANIZATION: 
#       CREATED: 06/06/2025 13:35
#      REVISION:  ---
#===============================================================================

set -o nounset                              # Treat unset variables as an error
# git-latexdiff: Wrapper for git external diff tool using latexdiff

old="$1"
new="$2"

# Output latexdiff directly to terminal with LaTeX markers
latexdiff --flatten --encoding=UTF-8 "$old" "$new"


