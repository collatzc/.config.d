#!/bin/bash

###
# Copy home/.wezterm.lua.win to where the Windows build of WezTerm loads its
# config: %USERPROFILE%\.wezterm.lua. Run it inside WSL, and re-run it after
# every change to the config.
#
# Usage: Windows/installWezTerm.sh [windows-profile-dir]   (default: %USERPROFILE%)
###

set -eu

repo=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
src="$repo/home/.wezterm.lua.win"

if [ -n "${1:-}" ]; then
	win_home=$1
elif [ -n "${USERPROFILE:-}" ]; then
	# C:\Users\<name> as seen from WSL, e.g. /mnt/c/Users/<name>
	win_home=$(wslpath -u "$USERPROFILE")
else
	echo "Cannot find the Windows profile dir; pass it as an argument: $0 /mnt/c/Users/<name>" >&2
	exit 1
fi
dest="$win_home/.wezterm.lua"

[ -f "$src" ] || { echo "Config not found: $src" >&2; exit 1; }
[ -d "$win_home" ] || { echo "Windows profile dir not found: $win_home" >&2; exit 1; }

# WezTerm loads a config from here in preference to ~/.wezterm.lua
if [ -e "$win_home/.config/wezterm/wezterm.lua" ]; then
	echo "Warning: WezTerm loads $win_home/.config/wezterm/wezterm.lua instead of $dest" >&2
fi

if [ -e "$dest" ] && cmp -s "$src" "$dest"; then
	echo "Already up to date: $dest"
	exit 0
fi
if [ -e "$dest" ]; then
	# Keep a config that was edited on the Windows side
	cp "$dest" "$dest.bak"
	echo "Saved existing config to $dest.bak"
else
	# WezTerm only watches a config that existed when it started
	echo "WezTerm loads the config after a restart."
fi

cp "$src" "$dest"
echo "Copied $src -> $dest"
