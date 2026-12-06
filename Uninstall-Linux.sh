#!/bin/bash
# Linux: run to remove the Groove Mod Loader (double-click and "Run", or: bash Uninstall-Linux.sh).
cd "$(dirname "$0")" && bash installer/uninstall.sh "$@"
[ -t 0 ] && { echo; read -r -p "  Press Return to close. " _; }
true
