#!/bin/bash - 
#===============================================================================
#
#          FILE: a.sh
# 
#         USAGE: ./a.sh 
# 
#   DESCRIPTION: 
# 
#       OPTIONS: ---
#  REQUIREMENTS: ---
#          BUGS: ---
#         NOTES: ---
#        AUTHOR: YOUR NAME (), 
#  ORGANIZATION: 
#       CREATED: 08/08/2021 19:59
#      REVISION:  ---
#===============================================================================

set -o nounset                              # Treat unset variables as an error
makoctl mode -s dnd
pamixer -m
# pdfpc --wayland-workaround -d 30 slides.pdf
# force single screen
# pdfpc --wayland-workaround -d "$2" -w both "$1"
# NOTE: consider using Shift+C to adjust presenter layout
pdfpc --disable-auto-grouping --wayland-workaround -d "$2" "$1"
