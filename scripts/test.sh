#!/bin/bash
set -euo pipefail

developer_dir="$(xcode-select -p 2>/dev/null || true)"
if [[ ! -x "$developer_dir/usr/bin/xctest" ]]; then
    developer_dir=""
    for candidate in /Applications/Xcode*.app/Contents/Developer; do
        if [[ -x "$candidate/usr/bin/xctest" ]]; then
            developer_dir="$candidate"
            break
        fi
    done
fi

if [[ -z "$developer_dir" ]]; then
    printf '%s\n' "XCTest is unavailable in the selected Command Line Tools." "Install Xcode or select a full Xcode developer directory with xcode-select, then rerun this script." >&2
    exit 1
fi

DEVELOPER_DIR="$developer_dir" swift test "$@"
