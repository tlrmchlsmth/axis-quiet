#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build/menu-cache
swiftc -O -module-cache-path .build/menu-cache Container/main.swift Container/MenuIcon.swift -o .build/axis-menu
codesign --force --options runtime --identifier local.axis-menu -s - .build/axis-menu
codesign --verify --strict .build/axis-menu
