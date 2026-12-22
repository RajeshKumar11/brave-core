#!/usr/bin/env bash
# Copyright (c) 2026 The Brave Authors. All rights reserved.
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this file,
# You can obtain one at https://mozilla.org/MPL/2.0/.

# Build Brave for Android TV / older Android versions (API 26+).
#
# Usage: script/build_android_tv.sh <arm|arm64|x86> [Static|Debug] [extra build args...]
#
# Run from src/brave after `pnpm run init --target_os=android ...`.
set -euo pipefail

ARCH="${1:-arm}"
CONFIG="${2:-Static}"
if [[ $# -ge 2 ]]; then
  shift 2
else
  shift $#
fi

cd "$(dirname "$0")/.."

echo "Building Brave Android TV: arch=$ARCH config=$CONFIG"
# DCHECKs are on by default for non-official builds; disable them for faster,
# production-like TV builds. Pass --gn=dcheck_always_on:true to re-enable.
exec pnpm run build "$CONFIG" \
  --target_os=android \
  --target_arch="$ARCH" \
  --target_android_output_format=apk \
  --gn=symbol_level:0 \
  --gn=android_static_analysis:off \
  --gn=dcheck_always_on:false \
  --gn=enable_expensive_dchecks:false \
  "$@"
