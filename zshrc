umask 022
bindkey -v

# https://unix.stackexchange.com/questions/608842/zshrc-export-gpg-tty-tty-says-not-a-tty
export GPG_TTY=$(tty)

alias vi="nvim"
alias vim="nvim"
alias less="less -R"
alias bt="bluetoothctl"
command -v ncal >/dev/null 2>&1 && alias cal="ncal -C"
alias help="run-help"

case "$(uname -s)" in
    "Darwin")
        _dotfiles_path_prepend --move
        if [ -f "$(which gls)" ]; then
            alias ls="gls --color";
        else
            alias ls="ls -G";
        fi
        alias zcat="gunzip -c"
        ;;
    "Linux")
        alias ls="ls --color"
        alias diff="diff --color"
        ;;
esac

autoload history-search-end
zle -N history-beginning-search-backward-end history-search-end
zle -N history-beginning-search-forward-end history-search-end
bindkey "^P" history-beginning-search-backward-end
bindkey "^N" history-beginning-search-forward-end

HISTFILE=~/.zsh_histfile
HISTSIZE=100000
SAVEHIST=100000

setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_REDUCE_BLANKS
setopt HIST_IGNORE_SPACE
setopt HIST_VERIFY
setopt HIST_FIND_NO_DUPS
setopt share_history
setopt magic_equal_subst

export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

# .ssh/config to have `HashKnownHosts no` will help
# Load up to 200 hosts for SSH tab-completion in a single awk pass
[[ -f ~/.ssh/known_hosts ]] && \
    _cache_hosts=("${(f)$(awk -F'[, ]' 'NR<=200{print $1}' ~/.ssh/known_hosts)}")

# Not in the current directory: an untrusted mise config there would stop the
# shell at startup on the shim's trust prompt. Same in _dotfiles_tool_init below.
command -v fzf >/dev/null && source <(cd -q / && fzf --zsh)

for src in .luarocks.zsh .ai-agents.zsh; do
    [ -f "$HOME/$src" ] && source "$HOME/$src"
done

autoload -Uz compinit && compinit
autoload -U +X bashcompinit && bashcompinit
[ -f /usr/bin/terraform ] && complete -o nospace -C /usr/bin/terraform terraform

# Print the zsh init code of a mise tool. The code names the directory of the
# installed version, which mise may remove about a day after an upgrade, and every
# prompt of a shell still open would then fail. `latest` follows upgrades. Not the
# shim: direnv started through one exports mise's install directories to the shell.
function _dotfiles_tool_init() {
    (cd -q / && "$@") | sed "s|/mise/installs/$1/[^/]*/|/mise/installs/$1/latest/|g"
}

# start starship if available
which starship 1>/dev/null && eval "$(_dotfiles_tool_init starship init zsh)"

# enable direnv if available
which direnv 1>/dev/null && eval "$(_dotfiles_tool_init direnv hook zsh)"

function colorlist() {
    for color in {000..015}; do
        print -nP "%F{$color}$color %f"
    done
    printf "\n"
    for color in {016..255}; do
        print -nP "%F{$color}$color %f"
        if [ $(($((color-16))%6)) -eq 5 ]; then
            printf "\n"
        fi
    done
}

function aws-ec2() {
    if [ "$AWS_PROFILE" = "" ]; then
        echo '$AWS_PROFILE is required';
        return;
    fi
    aws-vault exec $AWS_PROFILE -- \
        aws ec2 describe-instances \
            --output=json \
            --filters "Name=tag:Name,Values=$1" "Name=instance-state-name,Values=running" \
            --query "Reservations[].Instances[] | sort_by(@, &LaunchTime)" \
            | jq '.[] | [
                .InstanceId,
                .PrivateIpAddress,
                .PublicIpAddress,
                .LaunchTime,
                .State.Name,
                (.Tags | map(select(.Key | test("^[A-Z]")) | [.Key, .Value] | join(":")) | join(","))
            ] | @tsv' -r
}

function aws-session() {
    if [ "$AWS_PROFILE" = "" ]
    then
        echo '$AWS_PROFILE is required'
        return
    fi

    aws-vault exec $AWS_PROFILE -- \
        aws ssm start-session --target $1
}

function aws-exec () {
    if [ "$AWS_PROFILE" = "" ]
    then
        echo '$AWS_PROFILE is required'
        return
    fi

    # 引数チェック: インスタンスIDと実行コマンドが必要
    if [ $# -lt 2 ]; then
        echo "Usage: aws-exec <instance-id> <command>"
        echo "Example: aws-exec i-xxxxxx 'vmstat 1 5'"
        return
    fi

    local target=$1
    shift
    local cmd="$*"

    # SSMの非対話実行（AWS-StartInteractiveCommand）を利用
    aws-vault exec $AWS_PROFILE -- aws ssm start-session \
        --target "$target" \
        --document-name AWS-StartInteractiveCommand \
        --parameters "command=[\"$cmd\"]"
}

function ssh-proxy() {
    if [ "$SSH_PROXY_HOST" = "" ]; then
        echo '$SSH_PROXY_HOST is required';
        return;
    fi
    if [ "$SSH_REMOTE_USER" = "" ]; then
        echo '$SSH_REMOTE_USER is required';
        return;
    fi
    # Policy (#279): ephemeral cloud targets rotate host keys, so prompts are
    # unworkable; accept-new keeps changed-key detection within this file's
    # lifetime instead of disabling checks entirely (StrictHostKeyChecking=no).
    # Reset with: rm ~/.ssh/known_hosts_ephemeral
    SSH_PROXY_OPTIONS=(
        -o ProxyCommand="ssh -W %h:%p $SSH_PROXY_HOST"
        -o StrictHostKeyChecking=accept-new
        -o UserKnownHostsFile=~/.ssh/known_hosts_ephemeral
        -o TCPKeepAlive=yes
    );
    ssh-copy-id "${SSH_PROXY_OPTIONS[@]}" $SSH_REMOTE_USER@$1 2>/dev/null;
    ssh "${SSH_PROXY_OPTIONS[@]}" -t -t $SSH_REMOTE_USER@$1;
}

function cert-check() {
    echo \
        | openssl s_client -showcerts -servername $1 -connect $1:${2:-443} 2>/dev/null \
        | openssl x509 -inform pem -noout -text
}

function git-url() {
    if [[ $# -ne 2 || -z "$1" || -z "$2" ]]; then
        echo "usage: git-url <remote> <commit>" >&2
        return 1
    fi
    local raw url
    raw=$(git remote get-url -- "$1") || return $?
    url=$(printf '%s\n' "$raw" | sed -e 's/\.git$//' -e 's|^ssh://[^@]*@|https://|' -e 's|^ssh://|https://|' -e 's/^git@\([^:]*\):/https:\/\/\1\//' -e 's|^http://|https://|' -e 's|^\(https://\)[^/]*@|\1|' -e 's|^\(https://[^/:]*\):[0-9][0-9]*/|\1/|')
    case "$url" in
        https://*) echo "${url}/commit/${2}" ;;
        *) echo "git-url: unsupported remote URL: $raw" >&2; return 1 ;;
    esac
}

# Remove local branches merged into the branch origin/HEAD points at, and their
# linked worktrees. Dry-run unless --force; see --help.
function git-branch-clean() {
  local apply=0 arg
  for arg in "$@"; do
    case "$arg" in
      --force|-f) apply=1 ;;
      --dry-run|-n) apply=0 ;;
      -h|--help)
        cat <<'HELP'
Usage: git-branch-clean [--force|-f] [--dry-run|-n]

Remove local branches merged into the local copy of the branch origin/HEAD
points at, and the linked worktrees that check them out. Each worktree goes
through git worktree remove and each branch through git branch -d, so git's
own checks apply: a worktree with changes or initialized submodules, a locked
worktree, the main checkout, and a branch git does not consider merged are left
in place with git's message. Ignored files (e.g. .env) are not changes to
git and are deleted along with the worktree. Does not detect squash merges.

Default is dry-run; pass --force to delete.
HELP
        return 0
        ;;
      *)
        echo "Unknown option: $arg" >&2
        return 1
        ;;
    esac
  done

  local base
  if ! base="$(git symbolic-ref -q refs/remotes/origin/HEAD)"; then
    echo "Error: origin/HEAD is not set (run: git remote set-head origin --auto)" >&2
    return 1
  fi
  base="${base#refs/remotes/origin/}"
  if ! git show-ref --verify --quiet "refs/heads/$base"; then
    echo "Error: local branch not found: $base" >&2
    return 1
  fi
  echo "Base: $base"

  # git lists the main checkout first. Commands run there because the current
  # directory may be a worktree removed below.
  local -A wt_for_branch
  local main_wt="" wt_path="" line
  while IFS= read -r line; do
    case "$line" in
      worktree\ *)
        wt_path="${line#worktree }"
        [[ -z "$main_wt" ]] && main_wt="$wt_path"
        ;;
      branch\ refs/heads/*)
        # The main checkout stays out of the map: git refuses to remove it
        # anyway, and dry-run would otherwise announce removing it.
        [[ "$wt_path" != "$main_wt" ]] && wt_for_branch[${line#branch refs/heads/}]="$wt_path"
        ;;
    esac
  done < <(git worktree list --porcelain)

  local branch
  while IFS= read -r branch; do
    [[ "$branch" == "$base" ]] && continue
    wt_path="${wt_for_branch[$branch]:-}"
    if [[ "$apply" -eq 0 ]]; then
      [[ -n "$wt_path" ]] && echo "Would remove worktree: $wt_path ($branch)"
      echo "Would remove branch: $branch"
      continue
    fi
    if [[ -n "$wt_path" ]]; then
      echo "Removing worktree: $wt_path ($branch)"
      git -C "$main_wt" worktree remove "$wt_path" || continue
    fi
    echo "Removing branch: $branch"
    git -C "$main_wt" branch -d "$branch"
  done < <(git for-each-ref --merged "refs/heads/$base" --format='%(refname:lstrip=2)' refs/heads/)
}

function pin() {
    for pin in $(shuf --random-source=/dev/urandom -i0-9999 -n5); do printf '%04d\n' $pin; done
}

function ssh-agent-start() {
    local _sock
    if [ ! -z "$(which ssh-agent)" ]; then
        if [ -z "$(pgrep -U $(whoami) ssh-agent)" ]; then
            # update/create symlink so that I can find the path easily later on
            eval $(ssh-agent) && \
                ln -nsf $SSH_AUTH_SOCK /tmp/ssh-auth.sock
        else
            # some environment ssh-agent starts automatically
            [ -z $SSH_AGENT_PID ] && \
                export SSH_AGENT_PID=$(pgrep -U $(whoami) ssh-agent | head -n1);
            # find the path to sock and and restore the env
            # /tmp/ssh-auth.sock is a symlink here ([ -L ] guard); absolutize
            # a relative target so SSH_AUTH_SOCK never ends up relative.
            # Anything that fails (dead link, or a socket/dir not owned by this
            # user) clears the var rather than leaving a stale export.
            # /tmp is shared: resolve fully and require our ownership so another
            # user can't swap the path after the check.
            if [ -L /tmp/ssh-auth.sock ]; then
                _sock=$(readlink /tmp/ssh-auth.sock) && \
                [ -n "$_sock" ] && \
                case "$_sock" in /*) ;; *) _sock="/tmp/$_sock";; esac && \
                _sock=${_sock:A} && \
                [ -S "$_sock" ] && [ -O "$_sock" ] && [ -O "${_sock:h}" ] && \
                export SSH_AUTH_SOCK="$_sock" || unset SSH_AUTH_SOCK;
            fi; unset _sock;
        fi
        for key in $HOME/.ssh/id_rsa $HOME/.ssh/id_ed25519; do \
            # add a key if its fingerprint is not in the agent
            [ -f $key ] \
            && [ -z "$(ssh-add -l | grep $(ssh-keygen -lf $key | cut -d' ' -f2))" ] \
            && ssh-add $key; \
        done;
    fi
}

function ssh-agent-stop() {
    if [ ! -z "$(which ssh-agent)" ]; then
        if [ ! -z "$(pgrep -U $(whoami) ssh-agent)" ]; then
            pgrep -U $(whoami) ssh-agent | xargs kill -HUP;
            unset SSH_AGENT_PID;
            unset SSH_AUTH_SOCK;
        fi
    fi
}

function gpg-reload() {
    # drop cached passphrases, then sign a dummy message to trigger pinentry again
    gpg-connect-agent reloadagent /bye >/dev/null && \
        echo | gpg --clearsign >/dev/null && \
        echo "gpg: re-authenticated"
}

# Run a command with secrets from pass exported only for its lifetime, in the
# spirit of `aws-vault exec`. Each NAME's value is the first line of
# `pass show env/NAME`. Values are exported only in a subshell (never to this
# shell's environment or argv); any lookup failure, empty value, or special/typed
# NAME aborts before the command runs.
#
# Usage: xs [NAME...] -- cmd [args...]    e.g. xs SPLUNK_TOKEN -- claude
# cmd may be a command or a shell function; aliases are not expanded.
function xs() {
    setopt local_options no_xtrace    # keep secrets out of `set -x` traces
    # Validate argument syntax before decrypting anything. Locals are prefixed
    # _xs_ so a NAME does not resolve to one of them via ${(P)...}.
    local _xs_sep=${@[(i)--]}
    if (( _xs_sep >= $# )); then
        echo "usage: xs [NAME...] -- cmd [args...]" >&2
        return 2
    fi
    local -a _xs_names=("${@[1,_xs_sep-1]}") _xs_kv
    shift $_xs_sep
    local _xs_name _xs_val
    for _xs_name in "${_xs_names[@]}"; do
        # Keep in sync with the name filter in _xs.
        if [[ ! "$_xs_name" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]]; then
            echo "xs: invalid variable name: $_xs_name" >&2
            return 2
        fi
        # Special or typed parameters (USERNAME, SECONDS, integers, ...) would
        # not pass the value through to the command unchanged.
        if [[ ${(tP)_xs_name:-scalar} != (scalar|scalar-export) ]]; then
            echo "xs: cannot export $_xs_name (zsh ${(tP)_xs_name} parameter)" >&2
            return 2
        fi
    done
    for _xs_name in "${_xs_names[@]}"; do
        _xs_val=$(pass show "env/$_xs_name") || return
        _xs_val=${_xs_val%%$'\n'*}
        # pass lists a directory env/NAME/ (exit 0, first line "env/NAME")
        # when env/NAME.gpg is absent.
        if [[ "$_xs_val" == "env/$_xs_name" ]]; then
            echo "xs: env/$_xs_name is a directory, not a secret" >&2
            return 1
        fi
        if [[ -z "$_xs_val" ]]; then
            echo "xs: env/$_xs_name: first line is empty" >&2
            return 1
        fi
        _xs_kv+=("$_xs_name=$_xs_val")
    done
    ( (( ${#_xs_kv} )) && export "${_xs_kv[@]}"; "$@" )
}

# Completion: names under pass env/ before `--`, a normal command line after it.
function _xs() {
    local i=${words[(i)--]}
    if (( CURRENT > i )); then
        shift i words
        (( CURRENT -= i ))
        _normal
    else
        local expl
        local -a names=(${PASSWORD_STORE_DIR:-$HOME/.password-store}/env/*.gpg(N:t:r))
        # Same identifier rule as the regex in xs; keep the two in sync. xs still
        # rejects special/typed names.
        names=(${names:#(*[^A-Za-z0-9_]*|[0-9]*)})
        _wanted names expl 'pass env/ name' compadd -a names
    fi
}
(( $+functions[compdef] )) && compdef _xs xs

ssh-agent-start

[ -f "$HOME/.local.zsh" ] && source "$HOME/.local.zsh"
