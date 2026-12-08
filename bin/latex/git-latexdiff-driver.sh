#!/bin/sh
# Custom diff driver script for Git using latexdiff
# Git provides: $1 = old file, $2 = new file

# latexdiff --git --flatten --encoding=UTF-8 "$1" "$2"
latexdiff-vc --git --flatten --only-changes "$1" "$2"
