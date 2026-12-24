install/docker: DOCKER_IMAGES := \
	mcp/aws-documentation \
	mcp/fetch \
	mcp/github \
	mcp/time \
	mcp/wikipedia-mcp
install/docker:
	@if command -v docker >/dev/null; then \
		echo "Pulling Docker images..."; \
		for image in $(DOCKER_IMAGES); do \
			docker pull $$image; \
		done; \
	fi

update/docker: install/docker
	@if command -v docker >/dev/null; then \
		echo "Cleaning up Docker..."; \
		docker system prune -f; \
		docker volume prune -f; \
	fi

.PHONY: install/docker update/docker
