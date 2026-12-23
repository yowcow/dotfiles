##
## mise: https://mise.jdx.dev
## install/mise and update/mise handle mise itself; install/tools and
## update/tools handle the tools listed in config/mise/config.toml.
##

# Appended, not prepended, so that the order already on PATH decides which mise
# is used; ~/.local/bin is only a fallback for when it is not on PATH yet.
mise-path = export PATH="$$PATH:$(HOME)/.local/bin"

install/mise:
	@$(mise-path); if ! command -v mise >/dev/null; then \
		echo "Installing mise..."; \
		$(call agent-install,mise,https://mise.run,MISE_INSTALL_HELP=0 sh); \
	fi

install/tools: install/mise $(HOME)/.config/mise
	$(mise-path); mise install --locked

update/mise: install/mise
	@$(mise-path); if [ "$$(command -v mise)" = "$(HOME)/.local/bin/mise" ]; then \
		echo "Updating mise..."; \
		mise self-update -y; \
	else \
		echo "$$(command -v mise) is not $(HOME)/.local/bin/mise, skipping self-update. Update it the way it was installed."; \
	fi

# Does not list install/tools as a prerequisite, unlike update/lang/* and
# update/docker: --locked would fail on a config change that the upgrade is
# about to lock.
update/tools: update/mise $(HOME)/.config/mise
	$(mise-path); mise upgrade

.PHONY: install/mise install/tools update/mise update/tools
