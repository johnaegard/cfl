#!/usr/bin/env bash
# Install the Godot editor version this project uses (Linux x86_64, standard
# GDScript build) into ~/.local/opt/godot and link it as ~/.local/bin/godot.
#
# Usage: bin/install-godot.sh
# Override locations with GODOT_INSTALL_DIR / GODOT_BIN_DIR.
set -euo pipefail

GODOT_VERSION="4.7.2-stable"
INSTALL_DIR="${GODOT_INSTALL_DIR:-$HOME/.local/opt/godot}"
BIN_DIR="${GODOT_BIN_DIR:-$HOME/.local/bin}"

case "$(uname -s)-$(uname -m)" in
	Linux-x86_64) ;;
	*)
		echo "This script supports Linux x86_64 only." >&2
		echo "On Windows, download Godot $GODOT_VERSION from https://godotengine.org/download/archive/" >&2
		exit 1
		;;
esac

ZIP="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
BINARY="Godot_v${GODOT_VERSION}_linux.x86_64"
BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}"

if [[ -x "$INSTALL_DIR/$BINARY" ]]; then
	echo "Godot $GODOT_VERSION is already installed at $INSTALL_DIR/$BINARY"
else
	for tool in curl unzip sha512sum; do
		command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
	done

	tmp="$(mktemp -d)"
	trap 'rm -rf "$tmp"' EXIT

	echo "Downloading Godot $GODOT_VERSION..."
	curl -fsSL -o "$tmp/$ZIP" "$BASE_URL/$ZIP"
	curl -fsSL -o "$tmp/SHA512-SUMS.txt" "$BASE_URL/SHA512-SUMS.txt"

	echo "Verifying checksum..."
	(cd "$tmp" && grep " ${ZIP}\$" SHA512-SUMS.txt | sha512sum -c -)

	mkdir -p "$INSTALL_DIR"
	unzip -o -q "$tmp/$ZIP" -d "$INSTALL_DIR"
	chmod +x "$INSTALL_DIR/$BINARY"
fi

mkdir -p "$BIN_DIR"
ln -sf "$INSTALL_DIR/$BINARY" "$BIN_DIR/godot"
echo "Linked $BIN_DIR/godot -> $INSTALL_DIR/$BINARY"

case ":$PATH:" in
	*":$BIN_DIR:"*) ;;
	*) echo "Note: $BIN_DIR is not on your PATH." ;;
esac

"$BIN_DIR/godot" --version
