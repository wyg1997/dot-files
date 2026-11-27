#!/usr/bin/env bash
set -Eeuo pipefail

DOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"

backup_target() {
  local target="$1"

  if [[ -e "$target" || -L "$target" ]]; then
    local backup="${target}.backup.${TIMESTAMP}"
    cp -a -- "$target" "$backup"
    echo "Backed up $target to $backup"
  fi
}

link_zshrc() {
  local source_file="$DOT_DIR/.zshrc"
  local target="$HOME/.zshrc"

  if [[ -L "$target" ]] &&
     [[ "$(readlink -f -- "$target")" == "$(readlink -f -- "$source_file")" ]]; then
    echo "Already linked: $target"
    return
  fi

  backup_target "$target"
  rm -f -- "$target"
  ln -s -- "$source_file" "$target"
  echo "Linked $target -> $source_file"
}

link_zshenv() {
  local source_file="$DOT_DIR/.zshenv"
  local target="$HOME/.zshenv"

  if [[ -L "$target" ]] &&
     [[ "$(readlink -f -- "$target")" == "$(readlink -f -- "$source_file")" ]]; then
    echo "Already linked: $target"
    return
  fi

  backup_target "$target"
  rm -f -- "$target"
  ln -s -- "$source_file" "$target"
  echo "Linked $target -> $source_file"
}

copy_p10k() {
  local source_file="$DOT_DIR/.p10k.zsh"
  local target="$HOME/.p10k.zsh"

  if [[ -f "$target" ]] && cmp -s -- "$source_file" "$target"; then
    echo "Already copied: $target"
    return
  fi

  backup_target "$target"
  install -m 0644 -- "$source_file" "$target"
  echo "Copied $source_file -> $target"
}

link_zshrc
link_zshenv
copy_p10k
