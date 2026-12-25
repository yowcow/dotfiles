##
## mise: https://mise.jdx.dev
## install/mise and update/mise handle mise itself; install/tools, update/tools,
## and prune/tools handle the tools listed in config/mise/config.toml.
## install/packages handles the OS packages listed there; it is not part of
## `make install` because it needs sudo.
##

# Appended, not prepended, so that the order already on PATH decides which mise
# is used; ~/.local/bin is only a fallback for when it is not on PATH yet.
mise-path = export PATH="$$PATH:$(HOME)/.local/bin"

DOCKER_PLUGIN_DIR     := $(HOME)/.docker/cli-plugins
DOCKER_PLUGIN_SOURCES := $(addprefix $(HOME)/.local/share/mise/installs/, \
		github-docker-buildx/global/docker-buildx \
		github-docker-mcp-gateway/global/docker-mcp)
DOCKER_PLUGINS        := $(addprefix $(DOCKER_PLUGIN_DIR)/,$(notdir $(DOCKER_PLUGIN_SOURCES)))

# The tools without a shim; keep in sync with shims.exclude in config.toml.
LINKED_TOOL_SOURCES := $(addprefix $(HOME)/.local/share/mise/installs/, \
		claude/global/claude \
		codex/global/bin/codex \
		github-burnt-sushi-ripgrep/global/rg \
		github-neovim-neovim/global/bin/nvim \
		http-grok/global/grok \
		muse/global/muse)
LINKED_TOOLS        := $(addprefix $(HOME)/.local/bin/,$(notdir $(LINKED_TOOL_SOURCES)))

GROK_COMPLETIONS := $(HOME)/.grok/completions/zsh

# Run after mise, not as prerequisites: a failed install must not replace
# working files with dangling links. `mise install` points
# installs/<tool>/global at the locked version. Not the shims: they fail in a
# directory with an untrusted mise config, and `docker build` then falls back to
# the legacy builder; for LINKED_TOOLS, see shims.exclude in config.toml. Not
# installs/<tool>/latest: it is the newest installed version, not the locked one.
# Codex has no environment variable to turn off the daemon, which keeps a second,
# self-updating copy in ~/.codex/packages; if the setting fails, so must make.
define post-install
mkdir -p $(DOCKER_PLUGIN_DIR) $(HOME)/.local/bin $(GROK_COMPLETIONS)
ln -sf $(DOCKER_PLUGIN_SOURCES) $(DOCKER_PLUGIN_DIR)/
ln -sf $(LINKED_TOOL_SOURCES) $(HOME)/.local/bin/
$(HOME)/.local/bin/grok completions zsh > $(GROK_COMPLETIONS)/.grok.tmp && mv -f $(GROK_COMPLETIONS)/.grok.tmp $(GROK_COMPLETIONS)/_grok || { rm -f $(GROK_COMPLETIONS)/.grok.tmp; echo "Could not write the zsh completion of Grok, skipping." >&2; }
$(HOME)/.local/bin/codex features disable daemon_auto_start
endef

install/mise:
	@$(mise-path); if ! command -v mise >/dev/null; then \
		echo "Installing mise..."; \
		installer=$$(mktemp) || exit 1; \
		trap 'rm -f "$$installer"' EXIT; \
		curl -fsSL https://mise.run -o "$$installer" && test -s "$$installer" \
			|| { echo "mise: failed to fetch a non-empty install script from https://mise.run" >&2; exit 1; }; \
		MISE_INSTALL_HELP=0 sh "$$installer"; \
	fi

install/tools: install/mise $(HOME)/.config/mise
	$(mise-path); mise install --locked
	$(post-install)

install/packages: install/mise $(HOME)/.config/mise
	$(mise-path); mise bootstrap packages apply

update/mise: install/mise
	@$(mise-path); if [ "$$(command -v mise)" = "$(HOME)/.local/bin/mise" ]; then \
		echo "Updating mise..."; \
		mise self-update -y; \
	else \
		echo "$$(command -v mise) is not $(HOME)/.local/bin/mise, skipping self-update. Update it the way it was installed."; \
	fi

# Does not list install/tools as a prerequisite, unlike update/docker: --locked
# would fail on a config change that the upgrade is about to lock. The install
# after the upgrade is not redundant: the upgrade leaves installs/<tool>/global,
# which the links use, on the old version or missing. So it also runs when the
# upgrade fails, and make then still fails.
# Prunes only Rust, whose versions take more than 1 GB each: mise removes the
# other tools' replaced versions about a day after an upgrade, except where
# upgrade.auto_prune is false, as on Omarchy; there, `make prune/tools` does.
update/tools: update/mise $(HOME)/.config/mise
	$(mise-path); mise upgrade; status=$$?; mise install --locked && exit $$status
	$(post-install)
	$(mise-path); mise prune -y --tools rust

prune/tools: $(HOME)/.config/mise
	$(mise-path); mise prune -y

.PHONY: install/mise install/tools install/packages update/mise update/tools prune/tools
