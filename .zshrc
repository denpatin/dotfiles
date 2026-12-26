export DOTFILES_DIR="$HOME/dotfiles"
export EDITOR="nvim"
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME=""
plugins=(git zsh-autosuggestions zsh-syntax-highlighting)
source "$ZSH/oh-my-zsh.sh"

if [[ -d /opt/homebrew/opt/llvm ]]; then
  export CC="/opt/homebrew/opt/llvm/bin/clang"
  export CPPFLAGS="-I/opt/homebrew/opt/llvm/include $CPPFLAGS"
  export CXX="/opt/homebrew/opt/llvm/bin/clang++"
  export LDFLAGS="-L/opt/homebrew/opt/llvm/lib $LDFLAGS"
  export PATH="/opt/homebrew/opt/llvm/bin:$PATH"
elif command -v clang >/dev/null 2>&1; then
  export CC="clang"
  export CXX="clang++"
fi

for ccache_dir in /opt/homebrew/opt/ccache/libexec /usr/lib/ccache/bin /usr/lib/ccache /usr/lib64/ccache; do
  if [[ -d "$ccache_dir" ]]; then
    export PATH="$ccache_dir:$PATH"
    break
  fi
done
unset ccache_dir

if command -v ccache >/dev/null 2>&1; then
  export CCACHE_MAXSIZE=50G
  export CCACHE_COMPRESS=1
fi

if command -v sccache >/dev/null 2>&1; then
  export RUSTC_WRAPPER=sccache
  export SCCACHE_CACHE_SIZE=50G
fi

if [[ -r /etc/os-release ]] && grep -q '^ID=cachyos' /etc/os-release; then
  export RUBY_CFLAGS="-march=native"
  export GOAMD64=v3
  export MAKEFLAGS="-j$(nproc)"
  if command -v ninja >/dev/null 2>&1; then
    export CMAKE_GENERATOR=Ninja
  fi
fi

if [[ -d /ram/tmp ]]; then
  export TMPDIR=/ram/tmp
fi

if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

command -v bat >/dev/null 2>&1 && alias cat="bat"
command -v duf >/dev/null 2>&1 && alias df="duf"
command -v dust >/dev/null 2>&1 && alias du="dust"
command -v fd >/dev/null 2>&1 && alias find="fd"
command -v jaq >/dev/null 2>&1 && alias jq="jaq"

if command -v eza >/dev/null 2>&1; then
  alias la="eza -lah --icons=auto --git"
  alias ll="eza -lh --icons=auto --git"
  alias ls="eza --icons=auto"
  alias tree="eza --tree --icons=auto"
fi

if command -v bun >/dev/null 2>&1; then
  alias node="bun run"
  alias npm="bun"
  alias npx="bunx"
fi

command -v procs >/dev/null 2>&1 && alias ps="procs"
command -v ugrep >/dev/null 2>&1 && alias grep="ugrep -G"
command -v syswatch >/dev/null 2>&1 && alias top="syswatch"

if command -v brew >/dev/null 2>&1; then
  alias bs="brew search"
  alias upd="brew update && brew upgrade --cask --greedy && brew upgrade && brew autoremove && brew cleanup -s && brew doctor; mise upgrade; mise doctor | tail -n 1"
elif command -v paru >/dev/null 2>&1 || command -v apt-get >/dev/null 2>&1; then
  alias upd="upd_linux"
fi

upd_linux() {
  if command -v paru >/dev/null 2>&1; then
    echo "==> Updating system packages (repos + AUR)..."
    paru -Syu || return 1
  elif command -v apt-get >/dev/null 2>&1; then
    echo "==> Updating apt..."
    sudo apt-get update || return 1
    echo "==> Outdated packages"
    apt list --upgradable 2>/dev/null | tail -n +2
    sudo apt-get upgrade || return 1
    sudo apt-get autoremove
  fi

  if command -v mise >/dev/null 2>&1; then
    echo "==> Outdated mise tools"
    mise outdated
    mise upgrade
  fi

  if command -v uv >/dev/null 2>&1; then
    echo "==> Upgrading uv tools"
    uv tool upgrade --all
  fi

  if command -v mise >/dev/null 2>&1; then
    mise doctor | tail -n 1
  fi
}

if command -v brew >/dev/null 2>&1; then
  bi() {
    check_github_auth || return 1
    brew update &>/dev/null && brew install "$@" && sync_dots "Install $*"
  }

  bu() {
    check_github_auth || return 1
    brew uninstall "$@" && sync_dots "Uninstall $*"
  }
fi

check_github_auth() {
  if [[ ! -f "$HOME/.ssh/id_ed25519" ]]; then
    echo "error: ssh key missing at ~/.ssh/id_ed25519" >&2
    return 1
  fi
  if ! ssh -q -o BatchMode=yes -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
    echo "error: github authentication failed" >&2
    return 1
  fi
  return 0
}

ze() {
  local pre_hash
  pre_hash=$(cksum "$DOTFILES_DIR/.zshrc")
  $EDITOR "$DOTFILES_DIR/.zshrc"
  if [[ "$pre_hash" != "$(cksum "$DOTFILES_DIR/.zshrc")" ]]; then
    source "$DOTFILES_DIR/.zshrc"
    check_github_auth && sync_dots "Update .zshrc"
  fi
}

yy() {
  local tmp cwd
  tmp="$(mktemp -t yazi-cwd.XXXXXX)"
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    builtin cd -- "$cwd"
  fi
  rm -f -- "$tmp"
}

unalias gcl 2>/dev/null
unalias gclb 2>/dev/null

gcl() {
  local url="$1"
  local path="${url#git@github.com:}"
  path="${path#https://github.com/}"
  local account="${path%%/*}"
  local repo="${path##*/}"
  repo="${repo%.git}"
  mkdir -p "$HOME/Repos/$account"
  git clone "$url" "$HOME/Repos/$account/$repo" || return 1
  cd "$HOME/Repos/$account/$repo" || return 2
}

gclb() {
  local url="$1"
  local path="${url#git@github.com:}"
  path="${path#https://github.com/}"
  local account="${path%%/*}"
  local repo="${path##*/}"
  repo="${repo%.git}"
  mkdir -p "$HOME/Repos/$account"
  git clone "$url" "$HOME/Repos/$account/$repo"
}

sync_dots() {
  local msg="${1:-"Update dotfiles"}"
  pushd "$DOTFILES_DIR" >/dev/null || return 1
  if command -v brew >/dev/null 2>&1; then
    brew bundle dump --force --file="Brewfile" >/dev/null 2>&1
  fi

  git add -A

  if ! git diff --cached --quiet; then
    git commit -q -m "$msg"
    git push -q -u origin main
    echo ""
    git --no-pager show --oneline --color HEAD
  fi
  popd >/dev/null || return 1
}

vois() {
  cd "$HOME/Repos/voisapp/backend" || return 1
  ruby -v
  git status -sb
  git fetch origin --quiet
}

if command -v ramctl >/dev/null 2>&1; then
  ram() {
    ramctl load "$@" && builtin cd "$PWD"
  }

  unram() {
    ramctl unload "$@" && builtin cd "$PWD"
  }

  ramsync() {
    ramctl sync "$@"
  }

  rams() {
    ramctl list
  }
fi

source "$HOME/.orbstack/shell/init.zsh" 2>/dev/null || :

if command -v broot >/dev/null 2>&1; then
  source <(broot --print-shell-function zsh)
fi

if command -v pixi >/dev/null 2>&1; then
  eval "$(pixi completion --shell zsh)"
fi

if command -v fzf >/dev/null 2>&1; then
  eval "$(fzf --zsh)"
fi

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh --cmd cd)"
fi

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

if command -v mise >/dev/null 2>&1; then
  eval "$(mise activate zsh)"
fi

export PATH="/Users/denpatin/.local/bin:$PATH"
