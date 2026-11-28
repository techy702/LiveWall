#!/bin/bash
set -e
cd "$(dirname "$0")"
rm -rf LiveWall.app
mkdir -p LiveWall.app/Contents/MacOS LiveWall.app/Contents/Resources
cp Info.plist LiveWall.app/Contents/
iconutil -c icns AppIcon.iconset -o LiveWall.app/Contents/Resources/AppIcon.icns
cp revtech-r-hold.mp4 LiveWall.app/Contents/Resources/
swiftc -O -o LiveWall.app/Contents/MacOS/LiveWall main.swift
codesign --force --deep -s - LiveWall.app
echo built
