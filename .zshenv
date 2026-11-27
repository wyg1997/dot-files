# User-local zsh installed without sudo.
local_zsh_prefix="$HOME/.local/opt/zsh"
if [[ -d "$local_zsh_prefix" ]]; then
  typeset -ga module_path
  module_path=("$local_zsh_prefix"/usr/lib/*/zsh/*(N/) $module_path)

  local_zsh_functions="$local_zsh_prefix/usr/share/zsh/functions"
  if [[ -d "$local_zsh_functions" ]]; then
    typeset -ga fpath
    fpath=(
      "$local_zsh_functions"
      "$local_zsh_functions"/*(N/)
      "$local_zsh_functions"/**/*(N/)
      $fpath
    )
  fi
fi

export SHELL="$HOME/.local/bin/zsh"
