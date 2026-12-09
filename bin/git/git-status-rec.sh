#!/bin/sh
# Print `git status -s` for every repo directly under the current directory.
for i in *; do 
    echo "$i"
    git --work-tree="$i" --git-dir="$i/.git" status -s
done
