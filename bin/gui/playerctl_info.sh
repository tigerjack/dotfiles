#!/bin/bash - 
# Show the artist and title playing in spotify/spotifyd in a notification.

set -o nounset                              # Treat unset variables as an error
artist=""
title=""
#  | tr -s ' ' | cut -d ' ' -f 2
#  mstr2=${mstr#*Artist}
if pgrep -x "spotifyd" >/dev/null; then
    process=spotifyd
elif pgrep -x "spotify" >/dev/null; then
    process=spotify
else
    echo "No spotify-related player found"
    exit 1
fi
echo "found player $process"
    
while IFS= read -r line; do
    # echo "$line"
    field=$(echo "$line" | tr -s ' ' | cut -d ' ' -f 2)
    if [[ $field == *"artist" ]]; then
	# echo "EUREKART"
	artist=$(echo "${line#*artist}" | tr -s ' ') 
    elif [[ $field == *"title" ]]; then
	# echo "EUREKTIT"
	title=$(echo "${line#*title}" | tr -s ' ') 
    fi
done < <(playerctl -p $process metadata)
echo "$artist"
echo "$title"
notify-send -t 3000 -u low "$process" "$artist-$title"
