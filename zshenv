# Read by every zsh, before /etc/zsh/zshrc. Keep it cheap and silent.

# Ubuntu's /etc/zsh/zshrc runs compinit unless this is set; zshrc runs its own
# after fpath is complete, so the global one only rewrites ~/.zcompdump.
skip_global_compinit=1

# Static defaults, so non-interactive shells see them too. ${X:-default} keeps
# any non-empty value the caller already passed.
export EDITOR="${EDITOR:-nvim}"
export VISUAL="${VISUAL:-nvim}"
export PAGER="${PAGER:-less}"
export RIPGREP_CONFIG_PATH="${RIPGREP_CONFIG_PATH:-$HOME/.ripgreprc}"
export CARGO_NET_GIT_FETCH_WITH_CLI="${CARGO_NET_GIT_FETCH_WITH_CLI:-true}"
export AWS_REGION="${AWS_REGION:-ap-northeast-1}"
export AWS_VAULT_BACKEND="${AWS_VAULT_BACKEND:-pass}"
export AWS_VAULT_PASS_PREFIX="${AWS_VAULT_PASS_PREFIX:-aws-vault}"
export AWS_SESSION_TOKEN_TTL="${AWS_SESSION_TOKEN_TTL:-12h}"
export AWS_ASSUME_ROLE_TTL="${AWS_ASSUME_ROLE_TTL:-12h}"
export AWS_FEDERATION_TOKEN_TTL="${AWS_FEDERATION_TOKEN_TTL:-12h}"
export GOPATH="${GOPATH:-$HOME/go}"
export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
# mise updates Grok; its own updater would update a copy left in ~/.grok/bin.
export GROK_DISABLE_AUTOUPDATER="${GROK_DISABLE_AUTOUPDATER:-1}"
# Keep the versions that projects name in .go-version, .python-version, and
# rust-toolchain.toml out of config/mise/mise.lock.
# Not in config/mise/config.toml: mise before 2026.12.8 does not know the setting
# and would print a warning every time a shim runs.
export MISE_LOCKFILE_IDIOMATIC_VERSION_FILES="${MISE_LOCKFILE_IDIOMATIC_VERSION_FILES:-false}"

# PATH is a set: a later duplicate is dropped, the first position wins.
typeset -U path

# Put the static PATH entries in front, in this order.
#   (no argument) put the mise shims, ~/.local/bin, and /usr/local/sbin together,
#                 then add the entries not in $path yet. ~/.local/bin holds the
#                 links to the mise tools that have no shim and must win over an
#                 OS package such as neovim.
#                 What the caller put before the shims (venv, direnv, ...) stays
#                 there, except the entries listed here
#   --move        move every entry to the front, e.g. after macOS path_helper
#                 reordered PATH
function _dotfiles_path_prepend() {
    emulate -L zsh
    local shims=$HOME/.local/share/mise/shims
    # /usr/local/sbin comes this early because Omarchy's login profile moves the
    # other two to just before the first system directory in PATH.
    local -a front=($shims $HOME/.local/bin /usr/local/sbin)
    local -a dirs=(
        $front
        $PNPM_HOME/bin
        $HOME/go/bin
        $HOME/.rye/shims
        /opt/homebrew/opt/coreutils/libexec/gnubin(N/)
        $HOME/.cargo/bin
        /usr/local/bin
        /usr/sbin
        /usr/lib/cargo/bin
    )
    if [[ $1 == --move ]]; then
        path=($dirs $path)
    else
        local -a before=()
        local -i i=${path[(Ie)$shims]}
        (( i )) && before=(${path[1,i-1]})
        path=(${before:|dirs} $front ${dirs:|path} $path)
    fi
}

# A tmux server started through a mise shim passes mise's install directories to
# its panes, ahead of the shims. It also passes RUSTUP_TOOLCHAIN, which makes
# starship show the wrong Rust version in a project with a rust-toolchain.toml.
# Not on $TMUX alone: `mise exec go@<version> -- zsh` typed in a pane sets these
# on purpose, and its parent is not the server.
if [[ ${${TMUX%,*}##*,} == $PPID ]]; then
    path=(${path:#$HOME/.local/share/mise/installs/*})
    unset RUSTUP_TOOLCHAIN
fi
_dotfiles_path_prepend
