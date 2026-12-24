# Migrating an existing machine to mise

For a machine set up before this repository installed its tools through mise. Read it before you pull, because step 1 comes first. Delete this file, and the sentence in the README that links to it, once every machine is migrated.

1.  Before you pull this change, check `~/.tool-versions` as in the [installation steps](../README.md#installation), and remove the old entries. `~/.zshenv` links to this repository, so new shells put the mise shims first as soon as you pull. If an earlier use of mise left shims such as `node` or `go` in `~/.local/share/mise/shims`, those commands switch to the versions named in `~/.tool-versions`; without the entries, they run the same commands as before. The exceptions are Go, Node.js, Python, and Grok: new shells no longer set up goenv, nvm, pyenv, and `~/.grok/bin`, so `go`, `node`, `python`, `grok`, and the tools that run on Node.js, such as `dbhub`, may be missing, fail, or be the system's version until you finish step 3. If you installed starship with cargo and `~/.config/mise` already links to this repository, the first use after the pull installs the locked version. Offline, it prints an error and leaves a plain prompt until you finish step 3.
2.  If `~/.config/mise` is a real directory, `make install` stops. Move it away; the tools listed only there are no longer active afterwards:

    ```bash
    mv ~/.config/mise ~/.config/mise.bak
    ```

    On Ubuntu, if the old `google-cloud-sdk` snap is installed, run `sudo snap remove google-cloud-sdk` before `make install/packages`. `google-cloud-cli` replaces it, and the two cannot be installed together.

3.  Quit all running agents. Codex also leaves a daemon running: run `codex app-server daemon stop`, then `pgrep -fl 'codex app-server daemon'`, and `kill` any process it still lists. Then run `make install`, and log out and back in. An agent or daemon still running from an old copy keeps updating itself, and can point `~/.local/bin` back to that copy. If a tmux server is still running, save your work and end it with `tmux kill-server`. Shells started from the old session inherit its goenv `PATH`, `GOPATH`, and `GOROOT`, and its nvm and pyenv `PATH`, so they can keep using the old Go, Node.js, and Python, and `go` can fail there once goenv is removed.
4.  Check that each tool resolves to `~/.local/share/mise/shims`, e.g. `command -v tmux`. Neovim, ripgrep, and the agents resolve to `~/.local/bin` instead, and `readlink ~/.local/bin/{nvim,rg,claude,codex,grok,muse}` must print six paths that contain `/mise/installs/`. If it does not, repeat step 3 before you continue. If a tool still resolves to another directory, look in your own shell files, such as `~/.local.zsh`, for a line that puts that directory first on `PATH`, and remove it.
5.  Then remove the files the old recipes left behind. They are never removed automatically. Until you remove them, reverting the change in this repository brings the old setup back. The Docker plugins, an `nvim` or `rg` in `~/.local/bin`, and the agents are the exceptions, because `make install` replaces the old files: after a revert, run `rm -f ~/.docker/cli-plugins/docker-buildx ~/.docker/cli-plugins/docker-mcp ~/.local/bin/{nvim,rg,claude,codex,grok,muse}`, reinstall Neovim and ripgrep the way you did before if they were in `~/.local/bin`, then run `make install install/codex install/grok install/muse install/claude` and `codex features enable daemon_auto_start`.

    *   aws-vault: `rm -f ~/.local/bin/aws-vault`
    *   tmux: if `~/.tmux.conf` still points to this repository's old `tmux.conf`, remove that link. Then `rm -f ~/.local/bin/tmux ~/.local/share/man/man1/tmux.1`. The mise tmux has no man page, so `man tmux` then works only if an OS package provides one. A tmux server that is already running stays on the old version until it exits. `tmux kill-server` ends it together with all of its sessions, so save your work first.
    *   fzf: `rm -f ~/.fzf ~/.fzf.zsh`, and in this repository `rm -rf _modules/github.com/junegunn`. The mise fzf does not include the `fzf-tmux` and `fzf-preview.sh` commands; use `fzf --tmux` instead of `fzf-tmux`. If your own config sets `FZF_TMUX` or `FZF_TMUX_OPTS`, remove it, because the key bindings then call `fzf-tmux`. If your `~/.zshrc` is not the symlink to this repository, also replace its `~/.fzf.zsh` line with the `fzf --zsh` line from this repository's `zshrc`.
    *   docker-buildx and docker-mcp: nothing to remove; `make install` replaced the old files with links.
    *   Go:
        *   goenv: `rm -rf ~/.goenv ~/.goenv.zsh`, and in this repository `rm -rf _modules/github.com/go-nv`. This also deletes the Go versions it installed.
        *   Go commands installed by the old recipe: `rm -f ~/go/bin/{buf,ezserve,goimports,gopls,pinact,protoc-gen-go,protoc-gen-go-grpc,staticcheck,yamlfmt}`
        *   goenv kept a separate `GOPATH` for each Go version, such as `~/go/1.27.3`:
            1.  Run `ls -d ~/go/[0-9]*` and look in each `bin` and `src` for anything you still need.
            2.  Reinstall other commands with `go install`.
            3.  Run `chmod -R u+w ~/go/[0-9]* && rm -rf ~/go/[0-9]*`. The `chmod` is needed because Go makes downloaded modules read-only.
    *   Node.js:
        *   Packages installed by the old recipe. An error that a package is not found can be ignored. Do not delete `~/.local/share/pnpm` itself, because it also holds the package store that your projects use:

            ```bash
            for p in @bytebase/dbhub @google/gemini-cli @modelcontextprotocol/inspector @opencode/cli aws-cdk intelephense neovim npm-check-updates prettier sql-formatter sql-formatter-cli typescript typescript-language-server; do pnpm remove -g "$p"; done
            ```

            `sql-formatter-cli` is no longer installed; use `sql-formatter`. The `neovim` package is no longer installed either, because Neovim did not find it. The mise OpenCode does not include the `opencode2` command; use `opencode`.
        *   nvm:
            1.  Run `ls ~/.nvm/versions/node/*/lib/node_modules` and reinstall anything you still need with `pnpm add -g`.
            2.  Run `rm -rf ~/.nvm ~/.nvm.zsh`, and in this repository `rm -rf _modules/github.com/nvm-sh`. This also deletes the Node.js versions it installed.
    *   Python. Follow this order, because removing pyenv breaks everything that still runs on its Python:
        1.  Run `pipx list --include-injected`. If `pipx` is not found, it may be installed in pyenv's Python; use `~/.pyenv/versions/<version>/bin/pipx` here and in the next steps. If you added packages to one of these tools with `pipx inject`, the mise version does not have them; add them to the tool's `with` option in `config.toml`, then run `mise lock --global` and `make install`. If you use the developer mode of `qmk`, do the same for the packages in `requirements-dev.txt` of `qmk_firmware`: `qmk` installed them with pip, so this list does not show them, and the mise version has no pip.
        2.  Remove the packages installed by the old recipe. An error that a package is not installed can be ignored:

            ```bash
            for p in ansible ninja pre-commit qmk shandy-sqlfmt uv; do pipx uninstall "$p"; done
            uv tool uninstall serena-agent
            ```

            *   If `uv tool list` still shows one of these packages, remove it with `uv tool uninstall`.
            *   If `~/.local/bin/uv` still exists, it came from uv's own installer: `rm -f ~/.local/bin/uv ~/.local/bin/uvx`.
            *   Do not delete `~/.local/share/uv`, because other tools and your projects' virtualenvs can use the Python versions in it.
            *   This repository no longer uses pipx; keep it if `pipx list` still shows packages you need.
            *   The old recipe also installed the commands of the tools' dependencies, such as `virtualenv` and `nodeenv` (from `pre-commit`) and `pygmentize` (from `qmk`). The mise versions do not include them; reinstall those you need with `uv tool install <package>`, e.g. `uv tool install pygments` for `pygmentize`.
        3.  List what still runs on pyenv's Python. Errors about missing directories can be ignored:

            ```bash
            grep -lsI pyenv ~/.local/bin/*
            find ~/.local/share/pipx ~/.local/pipx ~/Library/Application\ Support/pipx ~/.local/share/uv/tools ~/.local/share/nvim/mason -name pyvenv.cfg -exec grep -l pyenv {} +
            for p in ~/.pyenv/versions/*/bin/pip; do echo "$p"; "$p" list --not-required; done
            ```

            *   Files in `~/.local/bin`: of the ones that `grep` listed, delete only those whose first line runs pyenv's Python. The others only mention pyenv.
            *   Environments under `pipx` or `uv/tools`: run `pipx uninstall <name>` or `uv tool uninstall <name>`. Ignore `pipx/shared`: it is pipx's own environment, and pipx rebuilds it when needed.
            *   Packages under `nvim/mason`: run `:MasonUninstall <name>` and `:MasonInstall <name>` in neovim.
            *   Then reinstall the commands you still need, including those in the `pip` lists, with `uv tool install`. It does not overwrite existing files, so delete the old ones first.
            *   The virtualenvs of your projects are not listed; recreate those made with pyenv's Python.
        4.  Run `rm -rf ~/.pyenv ~/.pyenv.zsh`, and in this repository `rm -rf _modules/github.com/pyenv`. This also deletes the Python versions it installed.
    *   Rust: `cargo uninstall stylua cargo-update`, then `mise reshim`. An error that a package is not installed can be ignored. Until you remove the old `stylua`, it runs instead of the locked version in directories with a `rust-toolchain.toml`. Keep `~/.rustup` and `~/.cargo`, including the rustup in `~/.cargo/bin`, because mise uses them.
    *   Neovim, starship, ripgrep, and direnv, which you installed yourself before:
        *   Neovim and ripgrep: nothing to remove in `~/.local/bin`; `make install` replaced an `nvim` or `rg` there with the link. Quit any running Neovim, because it stays on the old version.
        *   Copies installed with cargo: `cargo uninstall starship ripgrep`, then `mise reshim`. An error that a package is not installed can be ignored. Until you remove starship, it can run instead of the locked version in directories with a `rust-toolchain.toml`.
        *   Copies in `~/.local/bin` or `/usr/local/bin`, e.g. from starship's own installer: `rm -f ~/.local/bin/{starship,direnv}` and `sudo rm -f /usr/local/bin/{nvim,starship,rg,direnv}`. Do not remove `~/.local/bin/nvim` or `~/.local/bin/rg`: they are the new links.
        *   Neovim unpacked from a release archive, or built from source, into `~/.local` or `/usr/local` also left files outside `bin`: `rm -rf ~/.local/{lib/nvim,share/nvim/runtime,share/man/man1/nvim.1}` and `sudo rm -rf /usr/local/{lib/nvim,share/nvim/runtime,share/man/man1/nvim.1}`. A launcher entry (except on macOS), an icon, and translation files remain in the other directories under `share`; they can stay. Do not delete `~/.local/share/nvim` itself, because it also holds the plugins and the tools that Mason installed.
        *   OS packages: they can stay, because the mise versions come first on `PATH`. Programs that do not get their `PATH` from zsh still use them. To remove them on Ubuntu, run `sudo apt remove neovim ripgrep direnv`. With Homebrew, run `brew uninstall neovim starship ripgrep direnv`. This also removes their man pages and, with Homebrew, the zsh completions of `rg` and `starship`; `make install` does not provide either, so keep the packages if you use them. On Ubuntu, `man nvim` works until `neovim-runtime` is removed too, e.g. by `sudo apt autoremove`. On Omarchy, keep those that are part of its standard packages.
        *   Copies anywhere else, e.g. a Neovim archive unpacked into `/opt`: after the items above, run `type -a nvim starship rg direnv` in a new shell. Apart from the mise shims, the `nvim` and `rg` links in `~/.local/bin`, and any OS packages you keep, remove what it lists the way you installed it, together with any `PATH` line you added for it.
    *   Agents. Run these after `make install`, in a new login session. They keep your settings and logins; do not delete `~/.claude`, `~/.codex`, `~/.grok`, or `~/.muse` themselves. Do not remove `claude`, `codex`, `grok`, or `muse` from `~/.local/bin`: they are the new links.
        *   Claude Code: `rm -rf ~/.local/share/claude/versions ~/.cache/claude/staging ~/.local/state/claude/locks`
        *   Codex: `rm -rf ~/.codex/packages/standalone ~/.codex/packages/app-server-daemon`. On macOS, also `rm -f ~/.local/bin/codex-code-mode-host`.
        *   Grok: `rm -rf ~/.grok/bin ~/.grok/downloads ~/.grok/completions/bash`, then `rm -f ~/.grok/completions/zsh/_gork ~/.config/fish/completions/{grok,gork}.fish`. If `ls -l ~/.local/bin/{agent,gork}` shows links into `~/.grok`, remove them too. The mise Grok does not include the `agent` and `gork` commands; use `grok`.
        *   Muse Code: `find ~/.local/bin -maxdepth 1 \( -name 'muse-bin-*' -o -name '.muse-*' \) -delete`
        *   The installers may have added lines to `zshrc` in this repository (check `git diff zshrc`) or, for Codex on macOS, to `~/.zprofile`. Delete those lines, and any `zshrc.bak.*` file that Grok left in this repository.
    *   Erlang: this repository no longer installs its tools, because Erlang projects run in Docker. Skip this item if you still want Erlang on the machine.
        *   Erlang built with kerl:
            1.  Remove the line that sources its `activate` script from your shell files (e.g. `~/.local.zsh`).
            2.  Run `unset _KERL_ACTIVE_DIR` in the shell you use for the next commands, because kerl does not delete the active installation, and even a new tmux pane can inherit that variable.
            3.  Run `kerl list installations`.
            4.  Delete each one with `kerl delete installation <directory>`.
        *   kerl, only after the item above: `rm -rf ~/.local/bin/kerl ~/.kerl`
        *   rebar3: `rm -rf ~/.local/bin/rebar3 ~/.cache/rebar3`
        *   efmt: `cargo uninstall efmt`, then `mise reshim`
        *   Erlang language servers installed by neovim: in neovim, open `:Mason`, then run `:MasonUninstall <name>` for each of `erlang-ls` and `elp` that is under Installed. Until then, neovim still starts `elp` for Erlang files.
    *   buf.pl: `rm -f ~/.local/bin/buf.pl`
