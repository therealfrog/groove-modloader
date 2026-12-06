#!/bin/bash
# Mac: double-click to install the Groove Mod Loader.
cd "$(dirname "$0")" && bash installer/install.sh "$@"
echo; read -r -p "  Press Return to close. " _
