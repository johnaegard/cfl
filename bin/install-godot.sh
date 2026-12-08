#!/usr/bin/env bash
# Install the Godot editor version this project uses (Linux x86_64, standard
# GDScript build) into ~/.local/opt/godot and link it as ~/.local/bin/godot.
#
# Usage: bin/install-godot.sh [--web-templates]
#   --web-templates  also install the web (no-threads) export templates,
#                    needed to export the game for browsers. This downloads
#                    the full 1.2 GB template archive but keeps only the web files.
# Override locations with GODOT_INSTALL_DIR / GODOT_BIN_DIR.
set -euo pipefail

GODOT_VERSION="4.7.2-stable"
INSTALL_DIR="${GODOT_INSTALL_DIR:-$HOME/.local/opt/godot}"
BIN_DIR="${GODOT_BIN_DIR:-$HOME/.local/bin}"
TEMPLATES_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION/-/.}"

WEB_TEMPLATES=false
for arg in "$@"; do
	case "$arg" in
		--web-templates) WEB_TEMPLATES=true ;;
		-h|--help) sed -n '2,10p' "$0"; exit 0 ;;
		*) echo "Unknown option: $arg" >&2; exit 1 ;;
	esac
done

case "$(uname -s)-$(uname -m)" in
	Linux-x86_64) ;;
	*)
		echo "This script supports Linux x86_64 only." >&2
		echo "On Windows, download Godot $GODOT_VERSION from https://godotengine.org/download/archive/" >&2
		exit 1
		;;
esac

for tool in curl unzip sha512sum; do
	command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done

BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Download a release asset into $tmp and verify it against the release checksums.
fetch_verified() {
	local name="$1"
	[[ -f "$tmp/SHA512-SUMS.txt" ]] || curl -fsSL -o "$tmp/SHA512-SUMS.txt" "$BASE_URL/SHA512-SUMS.txt"
	echo "Downloading $name..."
	curl -fsSL -o "$tmp/$name" "$BASE_URL/$name"
	(cd "$tmp" && grep " ${name}\$" SHA512-SUMS.txt | sha512sum -c -)
}

ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
BINARY="Godot_v${GODOT_VERSION}_linux.x86_64"

if [[ -x "$INSTALL_DIR/$BINARY" ]]; then
	echo "Godot $GODOT_VERSION is already installed at $INSTALL_DIR/$BINARY"
else
	fetch_verified "$ZIP"
	mkdir -p "$INSTALL_DIR"
	unzip -o -q "$tmp/$ZIP" -d "$INSTALL_DIR"
	chmod +x "$INSTALL_DIR/$BINARY"
fi

mkdir -p "$BIN_DIR"
ln -sf "$INSTALL_DIR/$BINARY" "$BIN_DIR/godot"
echo "Linked $BIN_DIR/godot -> $INSTALL_DIR/$BINARY"

if $WEB_TEMPLATES; then
	if [[ -f "$TEMPLATES_DIR/web_nothreads_release.zip" ]]; then
		echo "Web export templates already installed in $TEMPLATES_DIR"
	else
		TPZ="Godot_v${GODOT_VERSION}_export_templates.tpz"
		fetch_verified "$TPZ"
		mkdir -p "$TEMPLATES_DIR"
		unzip -o -q -j "$tmp/$TPZ" \
			templates/version.txt \
			templates/web_nothreads_release.zip \
			templates/web_nothreads_debug.zip \
			-d "$TEMPLATES_DIR"
		echo "Installed web export templates in $TEMPLATES_DIR"
	fi
fi

case ":$PATH:" in
	*":$BIN_DIR:"*) ;;
	*) echo "Note: $BIN_DIR is not on your PATH." ;;
esac

"$BIN_DIR/godot" --version
