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
	gitconfig \
	gitignore_global \
	gnupg/gpg-agent.conf \
	gnupg/gpg.conf \
	ai-agents.zsh \
	local/bin/osc52copy \
	local/bin/update-env \
	local/bin/vacuum \
	luarocks.zsh \
	ocamlinit \
	perltidyrc \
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

# TARGETS is symlinks only.
TARGETS := $(addprefix $(HOME)/.,$(SOURCES)) $(AI_TARGETS)

# Not in TARGETS: it can be the machine's own file, which `make clean` must keep.
ZPROFILE := $(if $(wildcard /usr/share/omarchy/default/bash/env-bootstrap),$(HOME)/.zprofile)

ALACRITTY_THEME := _modules/github.com/alacritty/alacritty-theme

GIT_MODULES := $(ALACRITTY_THEME)

ifeq ($(shell make -v | head -1 | rev | cut -d' ' -f1 | rev | cut -d'.' -f1),3)
MAKE := make -j4
else
MAKE := make -j4 -O
endif

include mk/modules.mk mk/update.mk mk/mise.mk

##
## Top-level targets
##
all:
	$(MAKE) install

install: $(TARGETS) $(ZPROFILE) install/tools

# GIT_MODULES pulls are listed first so a serial `make update` pulls before it
# installs. docker is reinstall-type: update/docker lists install/docker as a
# prerequisite, then prunes.
# With two goals (`make install update`) goal order wins when serial:
# `install/tools` runs before the pulls. Under `-j` that does
# not hold — the goals' prerequisite graphs run concurrently, so pulls may
# interleave with the installers; the only guarantee is that each `install/X`
# runs once per invocation.
# Under `-j`, install/tools and update/tools can overlap too, and both use
# mise.lock, so run `make install update` serially.
update: $(addprefix update/,$(GIT_MODULES)) update/tools update/docker

clean:
	rm -f $(TARGETS) $(DOCKER_PLUGINS) $(LINKED_TOOLS)
	if [ "$$(readlink $(HOME)/.zprofile)" = "$(abspath zprofile)" ]; then rm -f $(HOME)/.zprofile; fi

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

# Not the default fallback, which would replace the machine's own file.
$(HOME)/.zprofile: zprofile FORCE
	@if [ ! -e $@ ] && [ ! -L $@ ]; then \
		ln -s $(abspath $<) $@; \
	elif [ ! -e $@ ]; then \
		echo "$@ is a broken link, so it was not replaced. Remove it, then run make again." >&2; \
	elif ! grep -qs '^[[:space:]]*_dotfiles_path_prepend' $@; then \
		echo "$@ already exists, so it was not linked. Add this line at its end: _dotfiles_path_prepend" >&2; \
	fi

# Not the default fallback: gpg warns on every run unless ~/.gnupg is 700.
$(HOME)/.gnupg/%: gnupg/%
	mkdir -p -m 700 $(@D)
	ln -sfn `pwd`/$< $@

ifeq ($(shell uname),Darwin)
$(HOME)/.gnupg/gpg-agent.conf: gnupg/gpg-agent.darwin.conf
	mkdir -p -m 700 $(@D)
	ln -sfn `pwd`/$< $@
endif

##
## Default fallback
##
$(HOME)/.%: %
	mkdir -p $(@D)
	ln -sfn `pwd`/$* $@

FORCE:

.PHONY: all install update clean realclean
