#!/bin/bash
# Re-applies local build fixes for Xcode 27 inside nested submodules that
# point at upstream repos we can't push to. Idempotent: safe to re-run.
#
# Fresh checkout:
#   git clone -b swipe-controls https://github.com/7inh/Delta.git DeltaSwipe
#   cd DeltaSwipe && Scripts/apply-xcode27-patches.sh --init
#
# --init also initialises submodules, skipping visualboyadvance-m/dependencies
# (~1 GB of Windows libraries the iOS build never uses).
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${1:-}" == "--init" ]]; then
  git submodule update --init Cores/GBADeltaCore
  git -C Cores/GBADeltaCore submodule update --init visualboyadvance-m
  git -C Cores/GBADeltaCore/visualboyadvance-m config submodule.dependencies.update none
  git submodule update --init --recursive --jobs 6
fi

# 1. Xcode 27 supports iOS 15.0+ only: raise lower deployment targets.
grep -rlE --include=project.pbxproj \
  'IPHONEOS_DEPLOYMENT_TARGET = (8|9|10|11|12|13|14)\.[0-9]+;' Cores External |
while IFS= read -r f; do
  sed -i '' -E 's/IPHONEOS_DEPLOYMENT_TARGET = (8|9|10|11|12|13|14)\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.0;/' "$f"
  echo "deployment target -> 15.0: $f"
done

# 2. snes9x: newer libc++ calls set comparators through a const object.
s9x=Cores/SNESDeltaCore/snes9x
sed -i '' -E \
  -e 's/(bool operator\(\)\(const ConfigEntry &a, const ConfigEntry &b\));/\1 const;/' \
  -e 's/(bool operator\(\)\(const ConfigEntry &a, const ConfigEntry &b\))\{/\1 const{/' \
  "$s9x/conffile.h"
sed -i '' -E \
  's/(section_then_key_less::operator\(\)\(const ConfigEntry &a, const ConfigEntry &b\)) \{/\1 const {/' \
  "$s9x/conffile.cpp"
echo "snes9x comparators made const"
