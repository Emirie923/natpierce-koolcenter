#!/bin/sh
set -e
cd "$(dirname "$0")"

echo "Checking official NatPierce core binary..."
python3 scripts/fetch_core.py

echo "Packaging NatPierce for KoolCenter..."
python3 pack.py
