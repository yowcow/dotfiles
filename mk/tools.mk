VERSIONED_TARGETS := \
		$(HOME)/.local/bin/rebar3 \
		$(HOME)/.local/bin/kerl

install/versioned: $(VERSIONED_TARGETS)

clean/versioned: FORCE
	rm -f $(VERSIONED_TARGETS)

##
## https://github.com/kerl/kerl/releases
##
$(HOME)/.local/bin/kerl:
	mkdir -p $(@D)
	curl -fL https://raw.githubusercontent.com/kerl/kerl/master/kerl -o $@ || { rm -f $@; exit 1; }
	chmod a+x $@

##
## https://github.com/erlang/rebar3/releases
##
$(HOME)/.local/bin/rebar3:
	@url="$(call github-asset-url,erlang/rebar3,rebar3,)"; test -n "$$url" || { echo "rebar3: GitHub API lookup failed (empty asset URL); retry online" >&2; exit 1; }; \
	mkdir -p $(@D); \
	curl -fL "$$url" -o $@ || { rm -f $@; exit 1; }
	chmod a+x $@

update/versioned: FORCE
	$(MAKE) clean/versioned
	$(MAKE) install/versioned

.PHONY: install/versioned clean/versioned update/versioned
