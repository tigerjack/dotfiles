# ~/bin

`~/bin` and its `git/`, `latex/`, `gui/` and `games/` dirs are on PATH (set in `~/.shell_commons.d/exports`).
`lib/` is not: it holds files that get sourced, not run.
Each script starts with a comment saying what it does.

## latex/
- `latex_camera_ready_sources.sh`: builds the camera-ready sources and PDF of a paper (calls the next three via PATH)
- `latex_redacted.py`: deletes `\deleted{…}` and unwraps `\redacted{…}`
- `LaTeXpkges.py`: removes `\usepackage`s the output doesn't need (compiles each variant and compares the pages)
- `biblatex_check.py`: checks .bib entries for missing fields and inconsistent names
- `git-latexdiff.sh`, `git-latexdiff-driver.sh`: latexdiff as a git diff tool or driver (the 25c_ASIACRYPT repo calls the driver by absolute path)
- `texcount` and `de-macro` come from TeX Live and are not kept here

## git/
- `git-status-rec.sh`: `git status -s` for every repo under the current dir
- `list_git_repos.sh <dir> > repos.json` and `restore_git_repos.sh repos.json <dir>`: export repos and their remotes, then re-clone them

## ~/bin: everything else

**Files and system**
- `my_rsync.sh <server> <root>`: rsyncs the current project, excluding what `my_rsync_filter.txt` lists
- `clean_my_temp_dirs.sh`: deletes screenshots older than 5 days (absolute path in `clean_tmp.service`, so don't move it)
- `clean_zotero_storage.py`: moves or deletes Zotero storage dirs that are not in the database
- `yaycache`: prunes the yay and pacman package caches
- `zathura_session_save.sh`, `zathura_session_restore.sh`: save and reopen the open zathura windows
- `tmpclip.sh`: dumps the clipboard to `/tmp/xclipfile`
- `mslink.sh`: creates Windows `.lnk` shortcuts
- `tldr`: tldr-pages client

**Session and config**
- `sway_launch.sh`: starts sway (the `zw` alias calls it by absolute path, so don't move it)
- `generate_config.sh`: renders the `*.template` configs with envsubst and symlinks the per-host variants

## gui/: needs a sway session
- `dmenu_exit.sh`: power menu (`$sup+Shift+q`)
- `toggle_touchpad.sh`: bound to `XF86TouchpadToggle`
- `switch_theme.sh [light|dark]`: switches the light/dark theme across apps
- `screen-mirror.sh`, `tablet-mirror.sh`: mirror the laptop or an Android tablet to an external monitor
- `sway_window_switch.sh`: window switcher in wofi
- `spawn_x_terminals_into_pwd.sh [n]`: opens n terminals in the current dir (alias `spwnd`)
- `playerctl_info.sh`: notification showing the current Spotify track
- `colorpick.sh`: screen color picker (prints the hex value)
- `alarm.sh <duration>`: notification and sound after `sleep <duration>`
- `periodic_change_background.sh`: picks a random wallpaper every 30 min
- `pick_gtk3_settings.sh`: copies settings from gtk-3.0 settings.ini into gsettings
- `pdf_xchange_wrapper6_porta.sh`, `pdf_xchange_wrapper10.sh`: PDF-XChange under wine (used by ranger and the .desktop files)

## games/
- `europe.py`: quiz on the countries of Europe (curses)
- `random_note.sh`: random chord, for practice
- `cena`, `wastetime.sh`: jokes

## lib/: sourced, not run
- `bash_complete_alias.sh`: completion for aliases, sourced by `~/.bash.d/bash_functions`
