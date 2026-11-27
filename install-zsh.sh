#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LOCAL_BIN="${LOCAL_BIN:-$HOME/.local/bin}"
ZSH_PREFIX="${ZSH_PREFIX:-$HOME/.local/opt/zsh}"
export PATH="$LOCAL_BIN:$PATH"

ensure_uv() {
  if ! command -v uv >/dev/null 2>&1; then
    echo "Installing uv into $LOCAL_BIN"
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$LOCAL_BIN:$PATH"
  fi

  uv --version

  local uv_config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/uv"
  local uv_config_file="$uv_config_dir/uv.toml"
  mkdir -p "$uv_config_dir"
  touch "$uv_config_file"

  if ! grep -Eq '^[[:space:]]*python-install-mirror[[:space:]]*=' "$uv_config_file"; then
    printf '%s\n' \
      'python-install-mirror = "https://gh-proxy.com/https://github.com/astral-sh/python-build-standalone/releases/download"' \
      >>"$uv_config_file"
  fi
  if ! grep -Eq '^[[:space:]]*index-url[[:space:]]*=' "$uv_config_file"; then
    printf '%s\n' \
      'index-url = "https://pypi.tuna.tsinghua.edu.cn/simple"' \
      >>"$uv_config_file"
  fi

  uv python install 3.11
}

install_zsh() {
  if command -v zsh >/dev/null 2>&1; then
    echo "zsh already available: $(command -v zsh)"
    zsh --version
    return
  fi

  if ! command -v apt-get >/dev/null 2>&1 ||
     ! command -v dpkg-deb >/dev/null 2>&1; then
    echo "No supported no-sudo zsh installer found." >&2
    echo "This script currently supports Ubuntu/Debian package downloads." >&2
    exit 1
  fi

  local work_dir
  work_dir="$(mktemp -d)"
  (
    trap 'rm -rf -- "$work_dir"' EXIT

    echo "Downloading the Ubuntu zsh package"
    (
      cd "$work_dir"
      apt-get download zsh zsh-common
    )

    mkdir -p "$work_dir/root" "$ZSH_PREFIX" "$LOCAL_BIN"
    for deb in "$work_dir"/*.deb; do
      dpkg-deb -x "$deb" "$work_dir/root"
    done

    cp -a "$work_dir/root/." "$ZSH_PREFIX/"
    ln -sfn "$ZSH_PREFIX/bin/zsh" "$LOCAL_BIN/zsh"
    ln -sfn "$ZSH_PREFIX/bin/zsh" "$LOCAL_BIN/zsh5"
  )

  hash -r
  zsh --version
}

clone_repo() {
  local repo_url="$1"
  local dest="$2"

  if [[ -d "$dest/.git" ]]; then
    echo "Already installed: $dest"
    return
  fi

  rm -rf -- "$dest"
  mkdir -p "$(dirname -- "$dest")"
  echo "Cloning $repo_url"
  git clone --depth=1 "$repo_url" "$dest"
}

install_omz() {
  if ! command -v git >/dev/null 2>&1; then
    echo "git is required to install oh-my-zsh." >&2
    exit 1
  fi

  local zsh_dir="${ZSH:-$HOME/.oh-my-zsh}"
  local zsh_custom_dir="${ZSH_CUSTOM:-$zsh_dir/custom}"

  clone_repo "https://github.com/ohmyzsh/ohmyzsh.git" "$zsh_dir"
  clone_repo \
    "https://github.com/zsh-users/zsh-autosuggestions.git" \
    "$zsh_custom_dir/plugins/zsh-autosuggestions"
  clone_repo \
    "https://github.com/zsh-users/zsh-syntax-highlighting.git" \
    "$zsh_custom_dir/plugins/zsh-syntax-highlighting"
  clone_repo \
    "https://github.com/romkatv/powerlevel10k.git" \
    "$zsh_custom_dir/themes/powerlevel10k"
}

backup_target() {
  local target="$1"

  if [[ -e "$target" || -L "$target" ]]; then
    local backup="${target}.backup.$(date +%Y%m%d-%H%M%S)"
    cp -a -- "$target" "$backup"
    echo "Backed up $target to $backup"
  fi
}

link_dotfiles() {
  local zshrc_source="$SCRIPT_DIR/.zshrc"
  local zshrc_target="$HOME/.zshrc"
  local zshenv_source="$SCRIPT_DIR/.zshenv"
  local zshenv_target="$HOME/.zshenv"
  local p10k_source="$SCRIPT_DIR/.p10k.zsh"
  local p10k_target="$HOME/.p10k.zsh"

  if [[ -L "$zshrc_target" ]] &&
     [[ "$(readlink -f -- "$zshrc_target")" == "$(readlink -f -- "$zshrc_source")" ]]; then
    echo "Already linked: $zshrc_target"
  else
    backup_target "$zshrc_target"
    rm -f -- "$zshrc_target"
    ln -s -- "$zshrc_source" "$zshrc_target"
    echo "Linked $zshrc_target -> $zshrc_source"
  fi

  if [[ -L "$zshenv_target" ]] &&
     [[ "$(readlink -f -- "$zshenv_target")" == "$(readlink -f -- "$zshenv_source")" ]]; then
    echo "Already linked: $zshenv_target"
  else
    backup_target "$zshenv_target"
    rm -f -- "$zshenv_target"
    ln -s -- "$zshenv_source" "$zshenv_target"
    echo "Linked $zshenv_target -> $zshenv_source"
  fi

  if [[ -f "$p10k_target" ]] && cmp -s -- "$p10k_source" "$p10k_target"; then
    echo "Already copied: $p10k_target"
  else
    backup_target "$p10k_target"
    install -m 0644 -- "$p10k_source" "$p10k_target"
    echo "Copied $p10k_source -> $p10k_target"
  fi
}

configure_default_shell() {
  local bashrc="$HOME/.bashrc"
  local marker="# dot-files: interactive zsh"

  if grep -Fq "$marker" "$bashrc" 2>/dev/null; then
    echo "Interactive zsh already configured in $bashrc"
    return
  fi

  if [[ -f "$bashrc" ]]; then
    cp -a -- "$bashrc" "$bashrc.backup.$(date +%Y%m%d-%H%M%S)"
  fi

  cat >>"$bashrc" <<'EOF'

# dot-files: interactive zsh
if [[ $- == *i* && -x "$HOME/.local/bin/zsh" ]]; then
  exec "$HOME/.local/bin/zsh" -l
fi
EOF
  echo "Configured interactive shells to start zsh"
}

ensure_uv
install_zsh
install_omz
link_dotfiles
configure_default_shell

echo
echo "zsh setup complete. Run 'exec zsh' to start it."
