# My Dotfiles

My development environment on Ubuntu, Omarchy, and macOS, managed with `make` and [mise](https://mise.jdx.dev).

## Installation

These steps set up a new Ubuntu, Omarchy, or macOS (Apple Silicon) machine. For a machine that used this repository before it moved to mise, read [Migrating an existing machine to mise](docs/migrating-to-mise.md) before you pull.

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
    Back up any existing dotfiles first. `make install` links the files of this repository into your home directory. It replaces files there without a backup, but silently keeps some that are newer than this repository's copy.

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
    This installs mise if it is missing, then the packages in `[bootstrap.packages]` of `config/mise/config.toml`. It shows the list and asks before it installs, and it needs sudo.

    ```bash
    make install/packages
    ```

    `aws-session` and `aws-exec` in `zshrc` also need the Session Manager plugin. If you use them on Linux, install it [from AWS](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) on Ubuntu, or with `yay -S aws-session-manager-plugin` on Omarchy. On Ubuntu, `apt` does not update it, and AWS stops supporting old versions; to update it, install it again the same way.

    On Ubuntu, `zshrc` also needs the `en_US.UTF-8` locale. If `locale -a` does not list `en_US.utf8`, run `sudo locale-gen en_US.UTF-8`.

6.  **Install the dotfiles and the tools:**
    If `~/.config/nvim` is a real directory, as on a new Omarchy machine, move it away first. `make install` cannot replace it with the link, and does not report that:

    ```bash
    mv ~/.config/nvim ~/.config/nvim.bak
    ```

    Then, on every machine:

    ```bash
    make install
    ```

    Check with `ls -l ~/.zshenv ~/.zshrc` that both are links; if not, remove the file and run `make install` again. Without the linked `~/.zshenv`, shells lack this setup's `PATH` and environment variables.

    On Omarchy, this also links `~/.zprofile`, so that login shells run the same versions of the mise tools as other shells. `claude` and `codex` still run through Omarchy's wrappers there. If the machine already has a `~/.zprofile`, `make install` leaves it as it is and prints the line to add.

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

    Then mark the key as your own: run the command below and choose `5` (ultimate). Without this, `pass` and `aws-vault` fail or ask for confirmation each time they save an entry.

    ```bash
    gpg --edit-key <key ID> trust quit
    ```

## Updating

```bash
make update
```

This pulls `_modules/`, upgrades the mise tools (and mise itself, if it is in `~/.local/bin`), and pulls the Docker images. **It also runs `docker system prune -f` and `docker volume prune -f`.** `update-env` updates the operating system first, then runs `make install update`.

An upgrade changes the lock, `config/mise/mise.lock` and `config/mise/locks/`. So does `omarchy update`.

*   To keep the change, commit both paths on one machine. On the others, drop their own lock changes, then run `git pull` and `make install`.
*   To drop the change:

    ```bash
    git restore config/mise/mise.lock config/mise/locks
    git clean -fd config/mise/locks
    make install
    ```

    The starship prompt and the direnv hook stay on the newer version until you run `make prune/tools`.

After an upgrade outside make, such as `omarchy update`, or a failed `make update`, run `make install`. Until then, `nvim`, `rg`, `claude`, `codex`, `grok`, `muse`, and the Docker plugins can stay on the old version or be missing.

### OS packages

`make install/packages` installs what is missing from `[bootstrap.packages]` in `config/mise/config.toml`. To preview it:

```bash
mise bootstrap packages apply --dry-run
```

On Ubuntu, if the old `google-cloud-sdk` snap is installed, run `sudo snap remove google-cloud-sdk` before `make install/packages`. `google-cloud-cli` replaces it, and the two cannot be installed together.

The system's package updates keep the packages current, except Google Cloud CLI on macOS, which `brew upgrade` skips: run `gcloud components update`.

On macOS, mise installs the packages without running `brew`:

*   On a Mac that already has Homebrew, run `brew update` before `make install/packages`. mise needs Homebrew 6.0.22 or newer to hand over the casks it installs, so that `brew upgrade` sees them.
*   Installing a missing package can also upgrade an outdated formula that it depends on. `brew outdated` lists the ones this can affect.

## Tools

`config/mise/config.toml` lists the tools, and the lock pins their versions on every machine. The comments in `config.toml`, `mk/mise.mk`, and `zshenv` give the reasons behind the setup.

### Versions in a project

*   Go, Python, and Rust follow `.go-version`, `.python-version`, and `rust-toolchain.toml`. mise installs the version on first use; run e.g. `go version` there once, because prompts are slow until then.
*   Node.js ignores `.nvmrc` and `.node-version`. Run `mise exec node@22 -- npm test`, or `mise use node@22` to write a `mise.toml`. With a version in `mise.toml` or `.tool-versions`, the `npm:` tools run on it too, and can fail if it is old.
*   For Rust, mise overrides `RUSTUP_TOOLCHAIN`, `rustup default`, `rustup override`, a `rust-toolchain` file without `.toml`, and a `rust-toolchain.toml` with a `path`. Use `rust-toolchain.toml` with a `channel`, or `cargo +nightly`.
*   In a shell opened from a program that mise started, such as `aws-vault exec`, version files may have no effect. If so, run e.g. `mise exec -- node`.
*   mise ignores the entries in a project's own `mise.lock` that come from version files, and `mise lock` removes them, because `zshenv` sets `MISE_LOCKFILE_IDIOMATIC_VERSION_FILES=false`. Set it to `true` when you run mise there.

### Things you install yourself

`make` does not update these, and an upgrade of the language can remove them if you use the wrong command.

| For | Use | Not |
| --- | --- | --- |
| Node.js | `pnpm add -g` | `npm install -g`: lost on an upgrade, and hides a mise tool of the same name |
| Python | `uv tool install` | `pip install` outside a virtualenv: lost on an upgrade |
| Rust targets and components | `rust-toolchain.toml` with a `channel`, then `mise install` there; or the `rust` entry in `config.toml`, then `mise lock --global` and `make install` | `rustup target add`, `rustup component add`: lost on an upgrade |

*   A virtualenv, a `uv tool`, or a Python tool from Mason stops working when an upgrade or `make prune/tools` removes its Python. Recreate it. To keep a non-default version, name it in the project's `.python-version`.
*   `make update` and `make prune/tools` can delete a Rust toolchain that no project uses any more, even one you installed with rustup.
*   `make prune/tools` frees disk space: it removes every tool version that no config known to mise uses. mise knows a project's config if it has run there in the last 90 days.

### Security updates

`make update` misses the following. Run the command given, then `make install`.

*   Dependencies of an `npm:` or `pypi:` tool whose own version did not change: e.g. `mise lock --global --bump "npm:@bytebase/dbhub"`. The lock does not cover Serena's dependencies, so they can differ between machines; to update them, run `mise install --force "pypi:oraios/serena"` instead.
*   Patch releases of the Python that the `pypi:` tools run on: `mise lock --global --bump python`.
*   Rust toolchains that projects name by channel, such as `stable`: `rustup update`.
*   The Go standard library built into the `go:` tools: after a Go upgrade, rebuild each one, e.g. `mise install --force "go:github.com/yowcow/ezserve"`.
*   dbhub and Serena themselves, which are pinned: change the version in `config.toml`, then run `mise lock --global`.

Gemini CLI replaces the locked version with its own update. To prevent this, add `{ "general": { "enableAutoUpdate": false } }` to `~/.gemini/settings.json`. If it already happened, run `npm uninstall -g @google/gemini-cli`.

### Troubleshooting

*   **A tool fails in one directory only:** its mise config may not be trusted. Review it, then run `mise trust` there.
*   **A `go:` tool fails on code for a newer Go:** rebuild it, e.g. `mise install --force "go:golang.org/x/tools/gopls"`.
*   **staticcheck reports `package requires newer Go version`:** `go run honnef.co/go/tools/cmd/staticcheck@latest ./...`
*   **`no precompiled python found`:** `.python-version` names a pyenv virtualenv or a version without a prebuilt binary. Name another version, or run e.g. `MISE_PYTHON_COMPILE=true mise install python@3.6.15`.
*   **rust-analyzer fails with `infinite recursion detected`:** add it to `components` in the project's `rust-toolchain.toml` and run `mise install` there, or run only `rustup component add rust-analyzer` there.
*   **`typescript-language-server` does not find `tsserver.js`:** it needs TypeScript 6 or earlier, in the project or through `tsserver.fallbackPath`.
*   **A newer mise is required:** `make update/mise`, or update it the way it was installed.

## Cleaning

*   `make clean` deletes the files at the linked paths, including one of your own that `make install` kept, e.g. `~/.config/opencode/opencode.jsonc`. The installed tools, the OS packages, and the agents' logins and other settings stay.
*   `make clean` keeps a `~/.zprofile` of your own. Remove the `_dotfiles_path_prepend` line from it yourself, because every login shell prints an error without the linked `~/.zshenv`.
*   `make realclean` also deletes `_modules/`.

## AI assistants

`ai/GUIDELINES.md` is linked as the global instructions of Claude, Gemini, Codex, Grok, OpenCode, and Muse. `make install` always replaces the existing file. `make` does not install the skills; follow the README of [`yowcow/dude`](https://github.com/yowcow/dude).
