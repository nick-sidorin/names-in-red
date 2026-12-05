#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

python3 scripts/standards.py check --target .
python3 scripts/check_manifest.py
python3 tests/release_intent.py
for file in NamesInRed/*.lua tests/*.lua; do
    luac5.1 -p "$file"
done
lua5.1 tests/ledger.lua
lua5.1 tests/rival-identity.lua
lua5.1 tests/outcomes.lua
lua5.1 tests/personal-outcomes.lua
lua5.1 tests/rival-contributions.lua
lua5.1 tests/rival-modes.lua
lua5.1 tests/debug.lua
lua5.1 tests/kills.lua
lua5.1 tests/deaths.lua
lua5.1 tests/book.lua
lua5.1 tests/overview.lua
lua5.1 tests/earned-honor.lua
lua5.1 tests/waypoints.lua
lua5.1 tests/nameplates.lua
lua5.1 tests/settings.lua
lua5.1 tests/world.lua
lua5.1 tests/intervention.lua
lua5.1 tests/skirmish-boundaries.lua
lua5.1 tests/issue-report.lua
lua5.1 tests/battlegrounds.lua
lua5.1 tests/battleground-archive.lua
lua5.1 tests/gnomeregan-outcomes.lua
lua5.1 tests/gnomeregan-world.lua
lua5.1 tests/combat-diagnostics.lua
