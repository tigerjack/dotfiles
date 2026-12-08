#!/bin/bash - 
# Print a random chord (root note + Maj/Min/7), for practice.

set -o nounset                              # Treat unset variables as an error
NOTES=(A A# Bb B C C# Db D D# Eb E F F# Gb G G# Ab)
TYPE=(Maj Min 7)

size_n=${#NOTES[@]}
size_t=${#TYPE[@]}
# echo "$size"
idx_n=$((RANDOM % size_n))
idx_t=$((RANDOM % size_t))
# echo "$index"
echo "${NOTES[$idx_n]} ${TYPE[$idx_t]}"

