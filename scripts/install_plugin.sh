#!/bin/sh
# Copies the autotest plugin into Roblox Studio's local plugin folder (once per PC, then restart Studio)
cd "$(dirname "$0")/.." && mkdir -p "$LOCALAPPDATA/Roblox/Plugins" && cp test/plugin/HTD_AutoTest.lua "$LOCALAPPDATA/Roblox/Plugins/" && echo "installed to $LOCALAPPDATA/Roblox/Plugins"
