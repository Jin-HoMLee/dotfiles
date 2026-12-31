#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=link-dotfiles.sh
. "$DIR/link-dotfiles.sh"
link_dotfiles "$DIR"
exec sudo darwin-rebuild switch --flake ~/.dotfiles#mac
