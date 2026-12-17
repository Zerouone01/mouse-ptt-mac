#!/usr/bin/env bash
set -euo pipefail
swiftc -O main.swift -o mouse-ptt-mac -framework Cocoa -framework ApplicationServices
echo "Built ./mouse-ptt-mac"
