#!/bin/bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
tmp=$(mktemp -d)
trap '/bin/rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home"
for command in dirname mkdir ln readlink grep jq mktemp mv rm realpath; do
  ln -s "$(command -v "$command")" "$tmp/bin/$command"
done

export HOME="$tmp/home" PATH="$tmp/bin"
unset REX_CONFIG XDG_CONFIG_HOME ZDOTDIR REX_SESSION

/bin/bash "$repo_dir/install.sh" all
[[ $(readlink "$HOME/.config/rex/init.lua") == "$repo_dir/rex/init.lua" ]]
[[ $(readlink "$HOME/.zsh/selection.zsh") == "$repo_dir/zsh/selection.zsh" ]]
/bin/zsh -fc 'source "$HOME/.zshrc"; bindkey "^[[1;2D"' | grep -q dotfiles-select-backward-char
/bin/cp "$HOME/.zshrc" "$tmp/first.zshrc"
/bin/bash "$repo_dir/install.sh" all
/usr/bin/cmp "$tmp/first.zshrc" "$HOME/.zshrc"

printf '%s\n' 'if [[ -n "$REX_SESSION" ]]; then' '  source "$HOME/.zsh/selection.zsh"' 'fi' > "$HOME/.zshrc"
/bin/bash "$repo_dir/install.sh" zsh
/bin/zsh -fc 'source "$HOME/.zshrc"; bindkey "^[[1;2D"' | grep -q dotfiles-select-backward-char

for component in zsh rex; do
  export HOME="$tmp/only-$component"
  /bin/mkdir -p "$HOME"
  if [[ "$component" == zsh ]]; then
    /bin/mkdir -p "$HOME/.config/rex"
    printf 'keep rex\n' > "$HOME/.config/rex/init.lua"
  else
    /bin/mkdir -p "$HOME/.zsh"
    printf 'keep selection\n' > "$HOME/.zsh/selection.zsh"
    /bin/mkdir "$HOME/.zshrc"
  fi
  /bin/bash "$repo_dir/install.sh" "$component"
  if [[ "$component" == zsh ]]; then
    [[ -L "$HOME/.zsh/selection.zsh" && -f "$HOME/.zshrc" ]]
    [[ $(<"$HOME/.config/rex/init.lua") == 'keep rex' ]]
  else
    [[ -L "$HOME/.config/rex/init.lua" && -d "$HOME/.zshrc" ]]
    [[ $(<"$HOME/.zsh/selection.zsh") == 'keep selection' ]]
  fi
done

export HOME="$tmp/invalid"
/bin/mkdir -p "$HOME"
for args in '' unknown 'all extra'; do
  set -- $args
  status=0
  /bin/bash "$repo_dir/install.sh" "$@" || status=$?
  [[ $status == 2 && ! -e "$HOME/.zshrc" && ! -e "$HOME/.config" && ! -e "$HOME/.zsh" ]]
done

# Neither destination may be changed if the other conflicts.
for conflict in rex selection dangling; do
  export HOME="$tmp/$conflict"
  /bin/mkdir -p "$HOME/.zsh" "$HOME/.config/rex"
  case "$conflict" in
    rex) printf 'keep rex\n' > "$HOME/.config/rex/init.lua" ;;
    selection) printf 'keep selection\n' > "$HOME/.zsh/selection.zsh" ;;
    dangling) /bin/ln -s "$HOME/missing" "$HOME/.zsh/selection.zsh" ;;
  esac
  if /bin/bash "$repo_dir/install.sh" all; then
    printf 'Installer accepted conflicting %s destination\n' "$conflict" >&2
    exit 1
  fi
  [[ ! -e "$HOME/.zshrc" ]]
  if [[ "$conflict" == rex ]]; then
    [[ $(<"$HOME/.config/rex/init.lua") == 'keep rex' ]]
    [[ ! -L "$HOME/.zsh/selection.zsh" ]]
  else
    [[ ! -L "$HOME/.config/rex/init.lua" ]]
    if [[ "$conflict" == selection ]]; then
      [[ $(<"$HOME/.zsh/selection.zsh") == 'keep selection' ]]
    else
      [[ $(readlink "$HOME/.zsh/selection.zsh") == "$HOME/missing" ]]
    fi
  fi
done

export HOME="$tmp/custom home" XDG_CONFIG_HOME="$tmp/xdg config" ZDOTDIR="$tmp/zsh config"
/bin/mkdir -p "$ZDOTDIR"
printf 'export KEEP_ME=yes' > "$ZDOTDIR/.zshrc"
/bin/bash "$repo_dir/install.sh" all
[[ $(readlink "$XDG_CONFIG_HOME/rex/init.lua") == "$repo_dir/rex/init.lua" ]]
/usr/bin/grep -Fxq 'export KEEP_ME=yes' "$ZDOTDIR/.zshrc"
[[ ! -e "$HOME/.zshrc" ]]

export REX_CONFIG="$tmp/explicit config/init.lua"
/bin/bash "$repo_dir/install.sh" all
[[ $(readlink "$REX_CONFIG") == "$repo_dir/rex/init.lua" ]]

# Verify CLI validation and reload without contacting a real server.
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "$HOME/rex.calls"\nif [[ $1 == config ]]; then exit "${CHECK_EXIT:-0}"; fi\nexit 1\n' > "$tmp/bin/rex"
/bin/chmod +x "$tmp/bin/rex"
export HOME="$tmp/cli" REX_CONFIG="$tmp/cli/rex.lua" ZDOTDIR="$tmp/cli"
/bin/mkdir -p "$HOME"
export CHECK_EXIT=1
if /bin/bash "$repo_dir/install.sh" all; then
  printf 'Installer ignored failed config validation\n' >&2
  exit 1
fi
[[ ! -L "$REX_CONFIG" && ! -L "$HOME/.zsh/selection.zsh" && ! -e "$HOME/.zshrc" ]]
export CHECK_EXIT=0
/bin/bash "$repo_dir/install.sh" all
/usr/bin/grep -Fxq "config check $repo_dir/rex/init.lua" "$HOME/rex.calls"
/usr/bin/grep -Fxq -- '--autostart=false config reload' "$HOME/rex.calls"
[[ -L "$REX_CONFIG" ]]
export HOME="$tmp/zsh-no-cli" ZDOTDIR="$tmp/zsh-no-cli"
/bin/mkdir -p "$HOME"
/bin/bash "$repo_dir/install.sh" zsh
[[ ! -e "$HOME/rex.calls" && ! -e "$HOME/.config" ]]
# Exercise Tern without touching the live plugin directory or window.
export HOME="$tmp/tern only" ZDOTDIR="$tmp/tern only"
/bin/mkdir -p "$HOME/plugins"
printf '%s\n' '#!/bin/bash' 'set -eu' '
case "$*" in
  "plugin dir") echo "$HOME/plugins" ;;
  "plugin link "*) printf "%s\n" "$3" > "$HOME/plugins/pi-paste.path" ;;
  "ctl plugins run reload_config") echo reload >> "$HOME/reloads" ;;
  *) exit 1 ;;
esac' > "$tmp/bin/tern"
/bin/chmod +x "$tmp/bin/tern"
printf '%s\n' '{"theme":"Dark","keybinds":{"cmd+k":"clear"}}' > "$HOME/settings.json"
/bin/bash "$repo_dir/install.sh" tern
[[ $(<"$HOME/plugins/pi-paste.path") == "$repo_dir/tern" ]]
[[ ! -e "$HOME/.zshrc" && ! -e "$HOME/.zsh" && ! -e "$HOME/rex.calls" ]]
jq -e '.theme == "Dark" and .keybinds == {"cmd+k":"clear","cmd+v":"plugin.pi-paste.paste"}' "$HOME/settings.json"
/bin/cp "$HOME/settings.json" "$tmp/first.json"
/bin/bash "$repo_dir/install.sh" tern
/usr/bin/cmp "$tmp/first.json" "$HOME/settings.json"
[[ $(<"$HOME/reloads") == $'reload\nreload' ]]

export HOME="$tmp/tern-all" ZDOTDIR="$tmp/tern-all" REX_CONFIG="$tmp/tern-all/rex.lua"
/bin/mkdir -p "$HOME/plugins"
for config in '{"keybinds":{"cmd+v":"unbind"}}' '{"keybinds":{"super+v":"paste"}}' \
              '{"plugins":false}' '{"plugins_disabled":["pi-paste"]}'; do
  printf '%s\n' "$config" > "$HOME/settings.json"
  if /bin/bash "$repo_dir/install.sh" all; then exit 1; fi
  [[ ! -e "$HOME/plugins/pi-paste.path" && ! -e "$HOME/.zshrc" && ! -L "$REX_CONFIG" ]]
  [[ $(<"$HOME/settings.json") == "$config" ]]
done
rm "$HOME/settings.json"
printf '%s\n' "$tmp" > "$HOME/plugins/pi-paste.path"
if /bin/bash "$repo_dir/install.sh" tern; then exit 1; fi
[[ $(<"$HOME/plugins/pi-paste.path") == "$tmp" && ! -e "$HOME/settings.json" ]]
rm "$HOME/plugins/pi-paste.path"
/bin/bash "$repo_dir/install.sh" all
[[ -L "$REX_CONFIG" && -f "$HOME/.zshrc" && -f "$HOME/plugins/pi-paste.path" ]]
jq -e '.keybinds["cmd+v"] == "plugin.pi-paste.paste"' "$HOME/settings.json"
printf 'Installer tests passed.\n'
