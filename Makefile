.PHONY: build test run clean docker-deploy

DEPLOY_HOST ?= ssdnodes
DEPLOY_PORT ?= 127.0.0.1:3002
SSH ?= ssh
# Plausible analytics domain baked in at build time; set empty (PLAUSIBLE_DOMAIN=)
# to deploy without any analytics beacon.
PLAUSIBLE_DOMAIN ?= fwsresize.app
VERSION := $(shell git rev-parse --short HEAD 2>/dev/null || echo dev)-$(shell date +%s)

build: node_modules

node_modules: package.json
	npm install

test: build
	npx jest --coverage

run: build
	wslview index.html

clean:
	rm -rf node_modules coverage

docker-deploy:
	rsync -az --delete -e '$(SSH)' \
		--exclude='node_modules' \
		--exclude='coverage' \
		--exclude='.git' \
		--exclude='.codex' \
		./ $(DEPLOY_HOST):~/work/mom/
	$(SSH) $(DEPLOY_HOST) "VERSION='$(VERSION)' CF_ANALYTICS_TOKEN=$${CF_ANALYTICS_TOKEN:-} PLAUSIBLE_DOMAIN='$(PLAUSIBLE_DOMAIN)' DOCKER_BUILDKIT=1 docker compose -f ~/work/mom/docker-compose.yml build && PORT=$(DEPLOY_PORT) docker compose -f ~/work/mom/docker-compose.yml up -d"
