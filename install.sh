#!/bin/bash
set -euo pipefail

component=${1:-}
install_zsh=false
install_rex=false
install_tern=false
case "$#:$component" in
  1:zsh) install_zsh=true ;;
  1:rex) install_rex=true ;;
  1:tern) install_tern=true ;;
  1:all)
    install_zsh=true
    install_rex=true
    if command -v tern >/dev/null; then install_tern=true; fi
    ;;
  *)
    printf 'Usage: %s {all|zsh|rex|tern}\n' "$0" >&2
    exit 2
    ;;
esac

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
rex_config=${REX_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/rex/init.lua}
zshrc=${ZDOTDIR:-$HOME}/.zshrc
sources=()
targets=()
if $install_rex; then
  sources+=("$repo_dir/rex/init.lua")
  targets+=("$rex_config")
fi
if $install_zsh; then
  sources+=("$repo_dir/zsh/selection.zsh")
  targets+=("$HOME/.zsh/selection.zsh")
fi
source_line='source "$HOME/.zsh/selection.zsh"'

# Check every destination before making any changes.
for i in "${!targets[@]}"; do
  target=${targets[$i]}
  if [[ -L "$target" ]] && [[ $(readlink "$target") == "${sources[$i]}" ]]; then
    continue
  fi
  if [[ -e "$target" || -L "$target" ]]; then
    printf 'Refusing to overwrite %s. Move it aside and rerun.\n' "$target" >&2
    exit 1
  fi
done
if $install_zsh && [[ ( -e "$zshrc" || -L "$zshrc" ) && ! -f "$zshrc" ]]; then
  printf 'Not a regular file: %s\n' "$zshrc" >&2
  exit 1
fi

if $install_rex && command -v rex >/dev/null 2>&1; then
  rex config check "$repo_dir/rex/init.lua"
fi

if $install_tern; then
  plugins=$(tern plugin dir)
  settings="${plugins%/*}/settings.json"
  link="$plugins/pi-paste.path"
  if [[ -f "$link" && ! $(<"$link") -ef "$repo_dir/tern" ]]; then
    printf 'Refusing to replace another pi-paste link: %s\n' "$link" >&2
    exit 1
  fi
  if [[ -L "$settings" ]]; then
    settings=$(realpath "$settings")
  fi
  config='{}'
  if [[ -e "$settings" ]]; then
    config=$(<"$settings")
  fi
  updated=$(jq -s '
    if length != 1 or (.[0] | type) != "object" then error("Invalid Tern settings") else .[0] end
    | if .plugins == false or ((.plugins_disabled // []) | index("pi-paste")) then
        error("Enable pi-paste in Tern before installing its shortcut")
      else . end
    | "plugin.pi-paste.paste" as $action
    | [(.keybinds // {} | to_entries[])
       | select(.key | ascii_downcase | . == "cmd+v" or . == "super+v")
       | .value] as $bindings
    | if $bindings == [] then .keybinds["cmd+v"] = $action
      elif all($bindings[]; . == $action) then empty
      else error("Tern already has a custom cmd+v binding") end
  ' <<< "$config")
  tern plugin link "$repo_dir/tern"
  if [[ -n "$updated" ]]; then
    tmp=$(mktemp "$settings.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    printf '%s\n' "$updated" > "$tmp"
    mv "$tmp" "$settings"
  fi
  if ! tern ctl plugins run reload_config; then
    printf 'Run Reload settings in Tern or restart it to activate Cmd+V.\n' >&2
  fi
fi

for i in "${!targets[@]}"; do
  target=${targets[$i]}
  if [[ ! -L "$target" ]]; then
    mkdir -p -- "$(dirname -- "$target")"
    ln -s -- "${sources[$i]}" "$target"
  fi
done

if $install_zsh; then
  # Match the whole line so an older, indented conditional source doesn't count.
  if [[ ! -f "$zshrc" ]] || ! grep -Fxq "$source_line" "$zshrc"; then
    mkdir -p -- "$(dirname -- "$zshrc")"
    printf '\n%s\n' "$source_line" >> "$zshrc"
  fi
fi

if $install_rex && command -v rex >/dev/null 2>&1; then
  if ! rex --autostart=false config reload; then
    printf 'Config installed, but Rex could not reload. Run rex config reload when the local server is available.\n' >&2
  fi
fi

printf 'Installed %s configuration from %s\n' "$component" "$repo_dir"
if $install_zsh; then
  printf 'Open a new zsh session, or run: source "$HOME/.zsh/selection.zsh"\n'
fi
