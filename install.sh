#!/bin/bash
# mullscale one-line installer:
#   curl -fsSL https://raw.githubusercontent.com/wiztek-llc/mullscale/main/install.sh | bash
# Downloads the source tarball and runs `mullscale install`. Asks for your admin password once.
set -euo pipefail
REPO="wiztek-llc/mullscale"
REF="${MULLSCALE_REF:-main}"
[ "$(uname -s)" = Darwin ] || { echo "mullscale is for macOS only." >&2; exit 1; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
echo "Downloading mullscale ($REF)..."
curl -fsSL "https://codeload.github.com/$REPO/tar.gz/$REF" | tar -xz -C "$tmp" --strip-components 1
/bin/bash "$tmp/bin/mullscale" install
