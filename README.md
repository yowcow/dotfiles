# My Dotfiles

These are my personal configuration files for my development environment, meticulously managed using `make` for consistency and ease of setup across different machines.

## Features

*   **Automated Setup:** Set up a consistent development environment on new machines with a few `make` commands and a short list of manual steps.
*   **Modular Organization:** Configuration files are logically grouped, making it easy to find and manage settings for various applications.
*   **Version Controlled:** All configurations are tracked with Git, allowing for easy rollback, history tracking, and synchronization.
*   **Language Tool Management:** Installs Go, Node.js, Python, Rust, and CLI tools at locked versions through [mise](https://mise.jdx.dev).
*   **Custom Scripts:** A dedicated directory for personal scripts and binaries to extend functionality.

## Installation

These steps set up a new Ubuntu, Omarchy, or macOS (Apple Silicon) machine.

1.  **Install what the next steps need:**

    *   Ubuntu: `sudo apt update && sudo apt install git make curl`
    *   Omarchy: `sudo pacman -S --needed git make curl openssh`. If pacman cannot download a package, here or in step 5, run `omarchy update` and try again.
    *   macOS: install [Homebrew](https://brew.sh), and run the commands it prints under "Next steps", which put it on `PATH`. Its installer also installs Apple's Command Line Tools, which include git, make, curl, and a C compiler.

2.  **Set up SSH access to GitHub:**
    Create a key if the machine has none, and add the public key to [your GitHub account](https://github.com/settings/keys). The last command must greet you by name.

    ```bash
    ssh-keygen -t ed25519
    cat ~/.ssh/id_ed25519.pub
    ssh -T git@github.com
    ```

    `make` needs this access too: it clones `alacritty-theme` over SSH, and `gitconfig` makes git use SSH for GitHub, which also applies when mise fetches Serena. If the key has a passphrase, load it first with `eval "$(ssh-agent)" && ssh-add`.

3.  **Clone the repository:**
    If you have existing dotfiles, back them up first.

    ```bash
    git clone git@github.com:yowcow/dotfiles.git ~/dotfiles
    cd ~/dotfiles
    ```

4.  **Check `~/.tool-versions`:**
    mise also reads this file, and `make install` fails when it names a tool or version that this repository does not lock. If it exists, remove the old entries (or the whole file) before `make install`:

    ```bash
    cat ~/.tool-versions
    ```

5.  **Install the OS packages:**
    This installs mise if it is missing, then the packages in `[bootstrap.packages]` of `config/mise/config.toml`. It shows the list and asks before it installs, and it needs sudo. If it stops because `~/.config/mise` is a real directory, run the `mv` command it prints, then try again.

    On Ubuntu, if the old `google-cloud-sdk` snap is installed, first run `sudo snap remove google-cloud-sdk`. `google-cloud-cli` replaces it, and the two cannot be installed together.

    ```bash
    make install/packages
    ```

    `aws-session` and `aws-exec` in `zshrc` also need the Session Manager plugin. If you use them on Linux, install it [from AWS](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) on Ubuntu, or with `yay -S aws-session-manager-plugin` on Omarchy. On Ubuntu, `apt` does not update it, and AWS stops supporting old versions; to update it, install it again the same way.

    On Ubuntu, `zshrc` also needs the `en_US.UTF-8` locale. If `locale -a` does not list `en_US.utf8`, run `sudo locale-gen en_US.UTF-8`.

6.  **Install the dotfiles:**

    `make install` links `SOURCES` plus the AI targets into `$HOME` and installs the mise tools, including Neovim, starship, ripgrep, direnv, and the coding agents Claude Code, Codex, Grok, and Muse Code (`install/tools`, see [Tools managed by mise](#tools-managed-by-mise)).

    *   tmux is linked at `~/.config/tmux/tmux.conf`, the path Omarchy also uses for reloading. If an earlier install left `~/.tmux.conf` pointing to this repo's old `tmux.conf`, remove that stale symlink.
    *   **`~/.zshenv`** is linked like `~/.zshrc`: an existing file older than the tracked `zshenv` is replaced without a backup, and a newer one is left in place. The tracked `zshenv` sets `skip_global_compinit=1` so that Ubuntu's `/etc/zsh/zshrc` skips its own `compinit` and only the one in `zshrc` runs; a `~/.zshenv` left in place keeps both. The tracked `zshenv` also sets the static environment variables and `PATH`, so a `~/.zshenv` left in place lacks those too.
    *   **`install/docker`** is an opt-in entry point: `make install` does not run it; `make update` does, before the `update/docker` cleanup. To pull the images at setup time instead, run `make install/docker`.

    On a new Omarchy machine, first move its own Neovim config away. It is a real directory, so `make install` cannot replace it with the link, and does not report that:

    ```bash
    mv ~/.config/nvim ~/.config/nvim.bak
    ```

    Then, on every machine:

    ```bash
    make install
    ```

7.  **Make zsh the login shell** (macOS already does):

    ```bash
    chsh -s "$(command -v zsh)"
    ```

    Then log out and back in. On macOS, open a new terminal.

8.  **Update to the newest versions,** now or whenever you like. This also prunes Docker; see [Updating](#updating).

    ```bash
    cd ~/dotfiles
    make update
    ```

9.  **Restore your GPG key and password store:**
    Import your GPG secret key, and copy your password store to `~/.password-store`. Until then, `git commit` fails, because `gitconfig` signs every commit, and so does `claude` in zsh, which reads a token from `pass`.

    Then mark the key as your own: run the command below and choose `5` (ultimate). An imported key is not trusted, so without this, `pass` fails or asks for confirmation each time it saves an entry, and so does `aws-vault`, which saves its sessions there.

    ```bash
    gpg --edit-key <key ID> trust quit
    ```

## Usage

### Updating

The `Makefile` includes a powerful `update` command designed to keep your environment current (in a serial run, in this order):

*   Pulls the latest changes for all external dependencies under `_modules/` (`alacritty-theme`).
*   Updates mise itself (`update/mise`, only when it is the copy in `~/.local/bin`), then upgrades the mise tools, rewrites the lock, and removes unused Rust versions (`update/tools`).
*   Pulls Docker images (`install/docker`), then prunes (`update/docker`: `docker system prune -f`, `docker volume prune -f`).

*   **`make update` runs the Docker install recipe first.** `update/docker` lists `install/docker` as a prerequisite, then prunes. `update/tools` does not run `install/tools`; `mise upgrade` also installs the tools that are missing. `make install update` still runs each `install/X` exactly once.
*   **`make update` alone links more than it updates.** It links `~/.config/mise`, the two Docker plugins, Neovim, ripgrep, and the four agents, and does the agent setup described below. It also links `~/.gitconfig`, as a prerequisite of each `_modules` pull.
*   **Failures abort before the later updates.** A failure in `update/tools` or in a `_modules` clone/pull (offline, a failed clone) aborts a serial run before the Docker update (under `make -j` it may already be running, so the abort is not a rollback).

To run the update:

```bash
make update
```

### OS packages

`[bootstrap.packages]` in `config/mise/config.toml` lists the packages for all three systems. `make install` does not install them; `make install/packages` does. To see first what is missing and what would change on a machine that is already set up:

```bash
mise bootstrap packages status
mise bootstrap packages apply --dry-run
```

*   On macOS, mise installs the packages itself, without running `brew`. Those that Homebrew installed count as installed and stay as they are, but installing a missing package can upgrade an outdated formula that it depends on. `brew outdated` lists the ones this can affect.
*   The system's package updates keep the packages current. The exception is Google Cloud CLI on macOS, which `brew upgrade` skips: run `gcloud components update`.
*   mise hands the casks it installs over to Homebrew, so that `brew upgrade` sees them. This needs Homebrew 6.0.22 or newer: on a Mac that already has Homebrew, run `brew update` before `make install/packages`.

### Tools managed by mise

`config/mise/config.toml` lists the tools and `config/mise/mise.lock` records the version, URL, and checksum of each for linux-x64, linux-arm64, and macos-arm64. For the `go:` tools, which are built from source, and for Rust, it records only the version. For the `npm:` and `pypi:` tools, `config/mise/locks/` records the version and checksum of the package and all of its dependencies. The exception is Serena, which is installed from a commit of its GitHub repository: the lock records only that commit, so a new installation can get newer dependencies. The directory is linked to `~/.config/mise`.

*   `make install` uses the `mise` already on `PATH`, or installs it to `~/.local/bin/mise`, then runs `mise install --locked`. It fails when the lock does not match.
*   `make update` runs `mise upgrade`, which rewrites the lock, then `mise install --locked` and `mise prune --tools rust`. `omarchy update` also upgrades mise tools, so it leaves the same kind of lock change.
*   To keep a lock change, commit `config/mise/mise.lock` and `config/mise/locks/` on one machine. On the others, first drop any local lock change with the two `git` commands in the next item, because `git pull` stops when it would overwrite one. Then run `git pull` and `make install`.
*   To drop an unwanted lock change, run `git restore config/mise/mise.lock config/mise/locks`, `git clean -fd config/mise/locks`, and `make install`. The second command deletes the directories that an upgrade added.
*   `make prune/tools` runs `mise prune`, which removes every tool version that no config known to mise uses, including those that `mise exec` installed; `mise exec` installs them again when needed. mise knows a project's config if it has run there in the last 90 days. `make update` does this only for Rust; for the other tools, a later mise command removes the versions that an upgrade replaced after about a day. If the disk is too full for `make update`, run `make prune/tools` first.
*   In a directory with a `.go-version`, `go` runs that version, and mise installs it on first use. Until it is installed, each prompt there is slow and starship prints a timeout warning; run `go version` once to install it. mise does not select a version from the `go` or `toolchain` line in `go.mod` or `go.work`, but Go itself downloads and runs a newer version when either line names one. `mise.lock` does not record the versions from `.go-version`, except with mise before 2026.12.8, or when the program that starts `go` did not get its environment from zsh; drop such a change as described above. The setting for this, `MISE_LOCKFILE_IDIOMATIC_VERSION_FILES=false` in `zshenv`, applies to every project and overrides the project's own mise config. If a project's `mise.lock` pins tools from such version files, mise ignores those entries and a full `mise lock` removes them; run mise with `MISE_LOCKFILE_IDIOMATIC_VERSION_FILES=true` there.
*   `go install` puts commands in `~/go/bin`. `make` does not update them, and it does not clean Go's caches; to free the space, run `go clean -cache -modcache`.
*   Upgrading Go does not rebuild the `go:` tools; each one is rebuilt only when its own version changes. If one of them fails on code that needs a newer Go than the one it was built with, rebuild it, e.g. `mise install --force "go:golang.org/x/tools/gopls"`.
*   `staticcheck` is a prebuilt binary, so it cannot be rebuilt this way. If it reports `package requires newer Go version`, use `go run honnef.co/go/tools/cmd/staticcheck@latest ./...` until a release built with that Go is out. The `go` on `PATH` must itself be that version or newer.
*   mise ignores `.nvmrc` and `.node-version`, so `node` runs the version in `config.toml` unless the project has a `mise.toml` or `.tool-versions` that names another. To run a project's own version, name it: `mise exec node@22 -- npm test` for one command, or `mise use node@22` to write it to a `mise.toml` in the project. If a project already names a version that is not installed, prompts there can be slow, with a starship timeout warning; run `node -v` once to install it.
*   In a directory where a `mise.toml` or `.tool-versions` names a Node.js version, the `npm:` tools also run on that version. They can fail there if the version is older than they support; `dbhub`, for example, requires Node.js 22.5 or later. For such a project, use `mise exec` instead of `mise use`.
*   Install other global packages with `pnpm add -g`. `npm install -g` puts them in the directory of the current Node.js version, so an upgrade of Node.js loses them, and they take the place of a mise tool with the same command name. `make` does not update packages installed either way, and it does not clean the caches; to free the space, run `npm cache clean --force` and `pnpm store prune`.
*   `make update` does not update the dependencies of an `npm:` or `pypi:` tool until the tool's own version changes. For `dbhub`, which is pinned, that means not until the pin changes. To update them sooner, e.g. for a security fix, run `mise lock --global --bump "npm:@bytebase/dbhub"`, then `make install`. This does not help for Serena, whose dependencies are not in the lock: they are picked again each time it is reinstalled. `make update` reinstalls it when it upgrades `python`; to do it yourself, run `mise install --force "pypi:oraios/serena"`. For a tool set to `latest`, the `mise lock` command also moves the tool to its newest version.
*   By default, Gemini CLI updates itself with `npm install -g`, and `gemini` then runs that copy instead of the locked version. To prevent this, add this setting to `~/.gemini/settings.json`, which this repository does not manage. If it has already happened, also run `npm uninstall -g @google/gemini-cli`.

    ```json
    { "general": { "enableAutoUpdate": false } }
    ```

*   `typescript-language-server` needs `tsserver.js`, which TypeScript 7 does not include, and it does not use the `typescript` that mise installs. It works in projects that have TypeScript 6 or earlier in `node_modules`. For other projects, install TypeScript 6 or earlier somewhere and set `tsserver.fallbackPath` to its `lib/tsserver.js` in the editor's initialization options for the server.
*   In a directory with a `.python-version`, `python` runs that version, and mise installs it on first use. Run `python -V` there once to install it; until then, prompts can be slow. What the `.go-version` item says about `mise.lock` and `MISE_LOCKFILE_IDIOMATIC_VERSION_FILES` applies here too. `python` fails with `no precompiled python found` in two cases:
    *   The file names a version that has no prebuilt binary, such as 3.6.15. Name a newer one, or build it once with `MISE_PYTHON_COMPILE=true mise install python@3.6.15`.
    *   The file holds the name of a pyenv virtualenv. Write a version there instead, and create the environment with `uv venv`.
*   The `pypi:` tools do not follow `.python-version`. Each one runs on the Python named by its `python` option in `config.toml`, and `make update` does not move that Python to a new patch release, even when it upgrades `python` itself. To move it, e.g. for a security fix, run `mise lock --global --bump python`, then `make install`. This reinstalls the tools at the same versions. To move to another minor version, edit the `python` options in `config.toml`, then run `mise lock --global` and `make install`.
*   Install other Python commands with `uv tool install`, and update them with `uv tool upgrade --all`; `make` does not update them. Packages installed with `pip install` outside a virtualenv go into the directory of the current Python version, so an upgrade of Python loses them, and their commands are not on `PATH` until you run `mise reshim`.
*   A virtualenv created from a Python that mise installed points to that exact version, e.g. 3.15.3, and stops working when that version is removed. For the default `python`, this happens after an upgrade; recreate the virtualenv then. This also applies to `uv tool install` and to the Python tools that Mason installs for neovim. For any other version, name it in the project's `.python-version`, so that `make prune/tools` keeps it.
*   `make` does not clean the caches of uv and pip; to free the space, run `uv cache clean` and `pip cache purge`.
*   mise installs Rust through the rustup in `~/.cargo/bin`, and installs that rustup if it is missing, even when an OS package provides another one. Both mise and rustup use `~/.rustup` and `~/.cargo`; mise sets `CARGO_HOME` to the latter, so a `CARGO_HOME` you export yourself is ignored. In a directory with a `rust-toolchain.toml`, `cargo` and `rustc` use the toolchain in its `channel`, and mise installs it on first use. Run `rustc -V` there once to install it; until then, prompts can be slow. What the `.go-version` item says about `mise.lock` and `MISE_LOCKFILE_IDIOMATIC_VERSION_FILES` applies here too.
    *   Everywhere else, the version in `mise.lock` is used, because mise sets `RUSTUP_TOOLCHAIN`. This overrides a `RUSTUP_TOOLCHAIN` you set yourself, `rustup default`, `rustup override`, a `rust-toolchain` file without the `.toml` extension, and a `rust-toolchain.toml` that has `path` instead of `channel`. Rename a `rust-toolchain` file to `rust-toolchain.toml`, in the TOML format. In the other cases, name the toolchain on the command line, e.g. `cargo +nightly build`; for a `path`, first give it a name with `rustup toolchain link <name> <path>`.
    *   The prompt does not always show the version in use: outside a project with a `rust-toolchain.toml`, starship can show another version, such as the `rustup default` one, or none. `rustc -V` prints the version in use.
    *   The components in `config.toml` are installed only for the version in `mise.lock`. If `rust-analyzer` fails with `infinite recursion detected`, the project's toolchain does not have it: add it to `components` in `rust-toolchain.toml` and run `mise install` there, or run only `rustup component add rust-analyzer` there.
    *   What you add with `rustup target add` or `rustup component add` goes into one toolchain only, so an upgrade of Rust loses it, and what you added to `stable` is not in the version in `mise.lock`. To keep it for a project, list it in `targets` or `components` in the project's `rust-toolchain.toml`, which must also have a `channel`, and run `mise install` there. To have it everywhere, add it to the `rust` entry in `config.toml`, then run `mise lock --global` and `make install`.
    *   `make update` does not update other toolchains, such as `stable`; run `rustup update` for those. It can remove one, though: after mise has used a toolchain for a project, `make update` and `make prune/tools` delete it from `~/.rustup` once no project uses it, even if you had installed it with rustup. To get it back, run e.g. `rustup toolchain install stable`.
    *   The toolchain that an upgrade replaces takes more than 1 GB. `make update` removes it at once. After an upgrade outside make, such as `omarchy update`, a later mise command removes it after about a day; after `git pull` and `make install`, it stays. In both cases, `make prune/tools` removes it at once. The exception is when a program from `~/.cargo/bin` is running: mise then keeps the toolchain and prints `is kept: still running`. Quit the program and run `make prune/tools`.
    *   `cargo install` puts commands in `~/.cargo/bin`. `make` does not update them; run `cargo install <crate>` again to update one. mise also makes shims for these commands, so remove a leftover shim with `mise reshim` after `cargo uninstall`.
    *   `make` does not clean cargo's cache; to free the space, run `rm -rf ~/.cargo/registry/cache`.
*   In a directory whose mise config needs trust and has none (e.g. one with `[env]`), the shims ask whether to trust it, and fail when they cannot ask, such as when an editor or a script starts the tool. This also applies to the tools in `config.toml`, except those without shims (see below), and to commands installed with `cargo install`. Review the config, then run `mise trust` there.
*   `zshenv` puts the mise shims ahead of the other `PATH` entries it adds, so interactive and non-interactive shells resolve the tools in `config.toml`, except Neovim, ripgrep, and the coding agents, to the same shims. The exception is a shell opened from a program that was itself started through a shim, e.g. `aws-vault exec <profile>`: mise puts the install directories of the selected versions ahead of the shims for that program, and `zshenv` keeps them there. In such a shell, `go`, `node`, and `python` stay at the versions selected when the program started, whatever the files in the current directory say; run e.g. `mise exec -- node` there instead. On macOS this affects only non-interactive shells, because `zshrc` moves the shims back to the front in interactive ones. The shells that a tmux server starts are not affected on either system: `zshenv` removes those directories there. A shell opened from a program that tmux starts without a shell, e.g. `tmux new-window nvim <file>`, can still have them. `mise activate` is not used.
*   Docker reads its plugins from `~/.docker/cli-plugins`, so `make install` and `make update` link `docker-buildx` and `docker-mcp` there to the locked versions that mise installed, replacing any file already at those two paths. After an upgrade outside make, such as `omarchy update`, docker can keep using the old versions until you run either command.
*   Neovim, ripgrep, and the coding agents have no shims. For Neovim and the agents, this is so that the commands they run, such as a language server, use the versions of the project they run in. For ripgrep, it is so that `rg` also works in a directory whose mise config is not trusted, when an editor or a script starts it. Instead, `make install` and `make update` link `nvim`, `rg`, `claude`, `codex`, `grok`, and `muse` in `~/.local/bin` to the locked versions, replacing any file already there. `zshenv` puts `~/.local/bin` right after the shims, so these links win over an OS package such as `neovim`. After an upgrade outside make, such as `omarchy update`, or a `make update` that failed, the links can point to the old version, or to nothing once mise removes it, until you run either command. Both commands also:
    *   run `codex features disable daemon_auto_start`, which writes to `~/.codex/config.toml`. Otherwise Codex starts a daemon that keeps its own copy in `~/.codex/packages` and updates it.
    *   write Grok's zsh completion to `~/.grok/completions/zsh/_grok`.
*   `zshrc` makes the starship prompt and the direnv hook call `~/.local/share/mise/installs/<tool>/latest`, so shells that are already open keep working after an upgrade removes the old version. `latest` is the newest installed version, so after you drop an upgrade, they stay on the newer one until you run `make prune/tools`.
*   `make` does not lock Neovim's plugins, or the language servers that Mason installs.
*   If mise reports that a newer mise is required, run `make update/mise`. It updates only the copy in `~/.local/bin`; update any other one the way it was installed: on Omarchy, update the system; with Homebrew, run `brew upgrade mise`.

### Migrating an existing machine to mise

1.  Before you pull this change, check `~/.tool-versions` as in the installation steps, and remove the old entries. `~/.zshenv` links to this repository, so new shells put the mise shims first as soon as you pull. If an earlier use of mise left shims such as `node` or `go` in `~/.local/share/mise/shims`, those commands switch to the versions named in `~/.tool-versions`; without the entries, they run the same commands as before. The exceptions are Go, Node.js, Python, and Grok: new shells no longer set up goenv, nvm, pyenv, and `~/.grok/bin`, so `go`, `node`, `python`, `grok`, and the tools that run on Node.js, such as `dbhub`, may be missing, fail, or be the system's version until you finish step 3. If you installed starship with cargo and `~/.config/mise` already links to this repository, the first use after the pull installs the locked version. Offline, it prints an error and leaves a plain prompt until you finish step 3.
2.  If `~/.config/mise` is a real directory, `make install` stops. Move it away; the tools listed only there are no longer active afterwards:

    ```bash
    mv ~/.config/mise ~/.config/mise.bak
    ```

3.  Quit all running agents. Codex also leaves a daemon running: run `codex app-server daemon stop`, then `pgrep -fl 'codex app-server daemon'`, and `kill` any process it still lists. Then run `make install`, and log out and back in. An agent or daemon still running from an old copy keeps updating itself, and can point `~/.local/bin` back to that copy. If a tmux server is still running, save your work and end it with `tmux kill-server`. Shells started from the old session inherit its goenv `PATH`, `GOPATH`, and `GOROOT`, and its nvm and pyenv `PATH`, so they can keep using the old Go, Node.js, and Python, and `go` can fail there once goenv is removed.
4.  Check that each tool resolves to `~/.local/share/mise/shims`, e.g. `command -v tmux`. Neovim, ripgrep, and the agents resolve to `~/.local/bin` instead, and `readlink ~/.local/bin/{nvim,rg,claude,codex,grok,muse}` must print six paths that contain `/mise/installs/`. If it does not, repeat step 3 before you continue. If a tool still resolves to another directory, look in your own shell files, such as `~/.local.zsh`, for a line that puts that directory first on `PATH`, and remove it.
5.  Then remove the files the old recipes left behind. They are never removed automatically. Until you remove them, reverting the change in this repository brings the old setup back. The Docker plugins, an `nvim` or `rg` in `~/.local/bin`, and the agents are the exceptions, because `make install` replaces the old files: after a revert, run `rm -f ~/.docker/cli-plugins/docker-buildx ~/.docker/cli-plugins/docker-mcp ~/.local/bin/{nvim,rg,claude,codex,grok,muse}`, reinstall Neovim and ripgrep the way you did before if they were in `~/.local/bin`, then run `make install install/codex install/grok install/muse install/claude` and `codex features enable daemon_auto_start`.

    *   aws-vault: `rm -f ~/.local/bin/aws-vault`
    *   tmux: `rm -f ~/.local/bin/tmux ~/.local/share/man/man1/tmux.1`. The mise tmux has no man page, so `man tmux` then works only if an OS package provides one. A tmux server that is already running stays on the old version until it exits. `tmux kill-server` ends it together with all of its sessions, so save your work first.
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

### Cleaning

*   **`make clean`**: This command removes the symlinks created by `make install` from your home directory, effectively deactivating the dotfiles. It leaves in place:
    *   mise and the tools it installed (`~/.local/bin/mise`, `~/.local/share/mise`, and, for Rust, `~/.rustup` and `~/.cargo`; `~/.cargo/bin` also holds the commands you installed with `cargo install`);
    *   the OS packages;
    *   the agents' settings and logins.
*   **`make realclean`**: Performs everything `make clean` does, and additionally removes the `_modules` directory, which contains the cloned external dependencies.

## Structure

*   `config/`: Houses configuration files for a wide array of applications, including a terminal emulator (`alacritty`), text editors (`nvim`), OpenCode (`opencode/opencode.jsonc`), and more.
*   `config/mise/`: The tools managed by mise and the OS packages (`config.toml`), and the tools' locked versions (`mise.lock`, and `locks/` for the dependencies of the `npm:` and `pypi:` tools).
*   `ai/`: Shared AI assistant guidelines (`GUIDELINES.md`).
    *   Skills are not here: they come from [`yowcow/dude`](https://github.com/yowcow/dude) through each agent's own plugin mechanism, with the install steps in that repository's README.
    *   On install, the shared guideline is applied to Claude, Gemini, Codex, Grok, OpenCode, and Muse (`~/.claude/CLAUDE.md`, `~/.gemini/GEMINI.md`, `~/.codex/AGENTS.md`, `~/.grok/AGENTS.md`, `~/.config/opencode/AGENTS.md`, `~/.muse/AGENTS.md`).
    *   Every target is a symlink to the shared file.
    *   Since `~/.grok/AGENTS.md` and `~/.claude/CLAUDE.md` (which Grok also reads for Claude compatibility) are symlinks to the same source, Grok typically loads only the native `~/.grok/AGENTS.md`.
    *   `ai/tools/` holds tooling for measuring how the assistants are used (e.g. `measure-claude-code.py`, which aggregates Claude Code session cost); it is not an install target, since it runs from this repository rather than being symlinked into `$HOME`.
*   `local/bin/`: A dedicated location for your custom shell scripts and personal binaries, which are typically added to your system's PATH.
*   `_modules/`: Contains third-party tools and plugins cloned via SSH by the Makefile (not Git submodules — there is no `.gitmodules`), such as `alacritty-theme`.
*   `Makefile`: The central script that orchestrates the entire dotfile management process, handling installation, updates, and cleanup operations.
