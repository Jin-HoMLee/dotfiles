#!/usr/bin/env bash

link_dotfiles() {
  local repo=$1 target="${HOME:?}/.dotfiles"
  if [[ "$target" -ef "$repo" ]]; then
    return 0
  fi

  # Only force replacement of a symlink. ln -sfn can overwrite a regular file
  # or place a link inside a real directory, leaving the switch on another flake.
  if [[ -L "$target" ]]; then
    ln -sfn "$repo" "$target"
  elif [[ -e "$target" ]]; then
    printf 'Cannot link %s: move the existing file or directory aside first.\n' "$target" >&2
    return 1
  else
    ln -s "$repo" "$target"
  fi
}
