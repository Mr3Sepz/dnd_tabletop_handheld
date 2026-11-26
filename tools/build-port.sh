#!/bin/bash
# Baut dist/dndtabletop.love und das muOS/PortMaster-Paket dist/DnD-Tabletop-<version>-PortMaster.zip
set -e
cd "$(dirname "$0")/.."
VER=$(grep -oP 'VERSION = "\K[^"]+' client/main.lua)
rm -rf dist && mkdir -p dist/pkg/dndtabletop/licenses
(cd client && zip -q -9 -r ../dist/dndtabletop.love .)
cp "port/DnD Tabletop.sh" dist/pkg/
chmod +x "dist/pkg/DnD Tabletop.sh"
cp dist/dndtabletop.love port/port.json port/gameinfo.xml dist/pkg/dndtabletop/
cp README.md dist/pkg/dndtabletop/README.md
cp LICENSE dist/pkg/dndtabletop/licenses/LICENSE.txt
cp client/fonts/DejaVu-LICENSE.txt dist/pkg/dndtabletop/licenses/
[ -f port/screenshot.png ] && cp port/screenshot.png dist/pkg/dndtabletop/
[ -f port/cover.png ] && cp port/cover.png dist/pkg/dndtabletop/
(cd dist/pkg && zip -q -9 -r "../DnD-Tabletop-$VER-PortMaster.zip" .)
echo "dist/DnD-Tabletop-$VER-PortMaster.zip"
