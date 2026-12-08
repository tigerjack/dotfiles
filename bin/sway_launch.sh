#!/bin/bash - 
# Load the global and GUI environment, then start sway (called by the zw alias).

set -o nounset                              # Treat unset variables as an error
source ~/.env_global
source ~/.env_gui
exec /usr/bin/sway # --unsupported-gpu
# exec /mnt/internal/LinuxData/online_repos/git/forked/sway/build/sway/sway -d
# D-Bus session bus is started automatically, but if you want to have multiple simultaneous sessions for the same user on the same machine, you may want to create own bus for each session and therefore explicitly invoke dbus-run-session. See https://www.reddit.com/r/swaywm/comments/csb5w8/how_to_start_a_local_dbus_session/ and https://www.reddit.com/r/swaywm/comments/ibainf/sway_xdg_dbus_session_pulseaudio_systemd_etc_need/
# However, it can create problems https://bbs.archlinux.org/viewtopic.php?pid=2013344
# exec dbus-run-session /usr/bin/sway

