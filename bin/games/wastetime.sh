#!/bin/bash - 
# Waste some time: the party parrot in the terminal, then a fortune.

set -o nounset                              # Treat unset variables as an error
curl parrot.live
fortune


