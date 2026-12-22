DOTFILES_TMPDIR = /tmp/dotfiles-tmp

MACHINE := $(shell uname -m)
ifeq ($(MACHINE),arm64)
MACHINE = aarch64
endif

SOURCES := \
	config/alacritty/alacritty.toml \
	config/alacritty-theme \
	config/mise \
	config/muse/settings.json \
	config/nvim \
	config/opencode/cli.json \
	config/opencode/opencode.jsonc \
	config/sql-formatter/config.json \
	config/starship.toml \
	config/tmux/tmux.conf \
	fzf \
	gitconfig \
	gitignore_global \
	gnupg/gpg-agent.conf \
	gnupg/gpg.conf \
	goenv \
	goenv.zsh \
	ai-agents.zsh \
	local/bin/osc52copy \
	local/bin/update-env \
	local/bin/vacuum \
	luarocks.zsh \
	nvm \
	nvm.zsh \
	ocamlinit \
	perltidyrc \
	pyenv \
	pyenv.zsh \
	ripgreprc \
	zshenv \
	zshrc

# Shared AI assistant guidelines — one source file, multiple install targets.
# Each target is a symlink to the shared file.
AI_GUIDELINES      := ai/GUIDELINES.md
AI_CLAUDE_TARGET   := $(HOME)/.claude/CLAUDE.md
AI_GEMINI_TARGET   := $(HOME)/.gemini/GEMINI.md
AI_CODEX_TARGET    := $(HOME)/.codex/AGENTS.md
AI_GROK_TARGET     := $(HOME)/.grok/AGENTS.md
AI_OPENCODE_TARGET := $(HOME)/.config/opencode/AGENTS.md
AI_MUSE_TARGET     := $(HOME)/.muse/AGENTS.md
AI_TARGETS         := $(AI_CLAUDE_TARGET) $(AI_GEMINI_TARGET) $(AI_CODEX_TARGET) $(AI_GROK_TARGET) $(AI_OPENCODE_TARGET) $(AI_MUSE_TARGET)
AI_GUIDELINES_ABS  := $(abspath $(AI_GUIDELINES))

# TARGETS is symlinks only. Downloaded binaries live in
# VERSIONED_TARGETS (mk/tools.mk) and are never removed by `clean`.
TARGETS := $(addprefix $(HOME)/.,$(SOURCES)) $(AI_TARGETS)

ALACRITTY_THEME := _modules/github.com/alacritty/alacritty-theme
FZF             := _modules/github.com/junegunn/fzf
GOENV           := _modules/github.com/go-nv/goenv
NVM             := _modules/github.com/nvm-sh/nvm
PYENV           := _modules/github.com/pyenv/pyenv

GIT_MODULES := $(ALACRITTY_THEME) \
			   $(FZF) \
			   $(GOENV) \
			   $(NVM) \
			   $(PYENV)

ifeq ($(shell make -v | head -1 | rev | cut -d' ' -f1 | rev | cut -d'.' -f1),3)
MAKE := make -j4
else
MAKE := make -j4 -O
endif

# Latest non-prerelease tag of a repo (used where we need the version string itself).
github-latest = $(shell curl -fsSL "https://api.github.com/repos/$(1)/releases/latest" | jq -r '.tag_name // empty')

# Resolve a release asset's real download URL straight from the GitHub API, instead of
# hand-building URLs that break when a project's tag/asset naming drifts.
#   $(1)=owner/repo  $(2)=asset-name prefix  $(3)=asset-name suffix
github-asset-url = $(shell curl -fsSL "https://api.github.com/repos/$(1)/releases/latest" | jq -r '[.assets[]? | select((.name|startswith("$(2)")) and (.name|endswith("$(3)")))][0].browser_download_url // empty')

# Same, but for repos that publish only pre-releases (no /releases/latest), e.g. docker/mcp-gateway.
github-prerelease-asset-url = $(shell curl -fsSL "https://api.github.com/repos/$(1)/releases" | jq -r '[.[0]?.assets[]? | select((.name|startswith("$(2)")) and (.name|endswith("$(3)")))][0].browser_download_url // empty')

ifndef TMUX_VERSION
TMUX_VERSION := $(call github-latest,tmux/tmux)
endif

include mk/tools.mk mk/modules.mk mk/update.mk mk/mise.mk

##
## Top-level targets
##
all:
	$(MAKE) install

install: $(TARGETS) install/fzf install/tools
	$(MAKE) install/versioned

# GIT_MODULES pulls are listed first so a serial `make update` pulls before it
# installs. lang tools and docker are reinstall-type: update/lang/* and
# update/docker list install/X as a prerequisite, then clean caches / prune.
# With two goals (`make install update`) goal order wins when serial:
# `install/fzf` runs before the pulls. Under `-j` that does
# not hold — the goals' prerequisite graphs run concurrently, so pulls may
# interleave with the installers; the only guarantee is that each `install/X`
# runs once per invocation. `update/lang/*` and `update/docker` are
# prerequisites too, so `-j` also lets them run while a `_modules/*` pull is in
# progress; they are sequenced after the pulls only in a serial run. Don't use
# `-j` if your toolchains come from those trees.
# Under `-j`, install/tools and update/tools can overlap too, and both use
# mise.lock, so run `make install update` serially.
update: $(addprefix update/,$(GIT_MODULES)) install/fzf update/tools \
		$(addprefix update/lang/,golang nodejs python3 rust) \
		update/docker
	$(MAKE) update/codex
	$(MAKE) update/grok
	$(MAKE) update/muse
	$(MAKE) update/claude

clean:
	rm -f $(TARGETS)

realclean: clean
	rm -rf _modules

##
## Symlink rules
##
$(AI_TARGETS): FORCE $(AI_GUIDELINES)
	mkdir -p $(@D)
	ln -sfn $(AI_GUIDELINES_ABS) $@

$(HOME)/.config/alacritty-theme: $(ALACRITTY_THEME)
	mkdir -p $(@D)
	ln -sfn `pwd`/$< $@

# FORCE, not the default fallback: a real directory newer than config/mise would
# count as up to date, and an older one would get the symlink created inside it.
$(HOME)/.config/mise: config/mise FORCE
	@if [ -d $@ ] && [ ! -L $@ ]; then \
		echo "$@ is a real directory, so it cannot be linked to this repository." >&2; \
		echo "Move it away, then run make again: mv $@ $@.bak" >&2; \
		exit 1; \
	fi
	mkdir -p $(@D)
	ln -sfn `pwd`/$< $@

$(HOME)/.fzf: $(FZF)
	ln -sfn `pwd`/$< $@

# Reinstall-type tools keep their only recipe here; update lists install/X as a
# prerequisite so a combined `make install update` runs each installer once.
# Order-only: the installer appends to ~/.zshrc, so the symlinks must exist first.
install/fzf: | $(HOME)/.fzf $(HOME)/.zshrc
	$(HOME)/.fzf/install --no-bash --no-fish --completion --key-bindings --update-rc

$(HOME)/.goenv: $(GOENV)
	ln -sfn `pwd`/$< $@

$(HOME)/.nvm: $(NVM)
	ln -sfn `pwd`/$< $@

$(HOME)/.pyenv: $(PYENV)
	ln -sfn `pwd`/$< $@

ifeq ($(shell uname),Darwin)
$(HOME)/.gnupg/gpg-agent.conf: gnupg/gpg-agent.darwin.conf
	mkdir -p $(@D)
	ln -sfn `pwd`/$< $@
endif

##
## Default fallback
##
$(HOME)/.%: %
	mkdir -p $(@D)
	ln -sfn `pwd`/$* $@

FORCE:

.PHONY: all install update clean realclean install/fzf
