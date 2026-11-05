#!/bin/zsh
set -e
cd "$(dirname "$0")"
if [[ ! -x CasinoLab.app/Contents/MacOS/CasinoLab ]]; then
  make app
fi
open CasinoLab.app
