#!/bin/bash
# Mac: double-click to remove the Groove Mod Loader.
cd "$(dirname "$0")" && bash installer/uninstall.sh "$@"
echo; read -r -p "  Press Return to close. " _
