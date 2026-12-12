#!/bin/bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
/usr/lib/qt6/bin/qsb --qt6 -o "$HERE/plugin/corner.frag.qsb" "$HERE/plugin/corner.frag"
