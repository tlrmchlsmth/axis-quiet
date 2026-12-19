#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p ../.build/viewer-cache
node_modules/.bin/esbuild viewer.js --bundle --platform=browser --format=esm --minify --outfile=../.build/viewer.js
swiftc -parse-as-library -O -module-cache-path ../.build/viewer-cache Viewer.swift -o ../.build/axis-viewer
codesign --force --options runtime --identifier local.axis-viewer -s - ../.build/axis-viewer
codesign --verify --strict ../.build/axis-viewer
cp paste.py display-session ../.build/
