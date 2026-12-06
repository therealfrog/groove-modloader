#!/bin/bash
# Linux: run to install the Groove Mod Loader (double-click and "Run", or: bash Install-Linux.sh).
cd "$(dirname "$0")" && bash installer/install.sh "$@"
[ -t 0 ] && { echo; read -r -p "  Press Return to close. " _; }
true
