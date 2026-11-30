# Convenience frontend for the playbook and linting. VM tests use vagrant directly.
# Run `make` for the targets, variables and examples.

PLAYBOOK  ?= converge.yml
# Comma-separated role/tag lists
TAGS      ?=
SKIP_TAGS ?=
# Ansible verbosity: v, vv, vvv
VERBOSE   ?=
# Ask for the sudo password; set BECOME= with passwordless sudo
BECOME    ?= -K
# Fedora release for the package check
RELEASE   ?= $(shell expr $$(rpm -E %fedora) + 1)

ANSIBLE_ARGS = $(BECOME) \
	$(if $(TAGS),--tags $(TAGS)) \
	$(if $(SKIP_TAGS),--skip-tags $(SKIP_TAGS)) \
	$(if $(VERBOSE),-$(VERBOSE))

.DEFAULT_GOAL := help

.PHONY: bootstrap
bootstrap: ## Install Ansible and the lint tools, enable the pre-commit hook
	bash bootstrap.sh

.PHONY: converge
converge: ## Provision this machine (TAGS, SKIP_TAGS, VERBOSE)
	ansible-playbook $(PLAYBOOK) $(ANSIBLE_ARGS)

.PHONY: check-diff
check-diff: ## Show what converge would change (--check --diff)
	ansible-playbook $(PLAYBOOK) $(ANSIBLE_ARGS) --check --diff

.PHONY: check-upgrade
check-upgrade: ## Before a release upgrade: check every package exists in RELEASE (default next)
	scripts/check-packages.py $(RELEASE)

.PHONY: lint
lint: ## Run the pre-commit hooks (ansible-lint, syntax check, shellcheck)
	pre-commit run --all-files

.PHONY: tags
tags: ## List the playbook's tags
	ansible-playbook $(PLAYBOOK) --list-tags

# Colors only on a terminal and without NO_COLOR, so piped output stays plain
.PHONY: help
help: ## Show this help
	@if [ -t 1 ] && [ -z "$$NO_COLOR" ]; then c='\033[36m' b='\033[1m' r='\033[0m'; else c= b= r=; fi; \
	printf "\n$$b%s$$r\n\n" "Fedora Hyprland workstation, provisioned with Ansible"; \
	printf "$${b}Usage:$$r make <target> [VAR=value ...]\n\n$${b}Targets:$$r\n"; \
	awk -v c="$$c" -v r="$$r" 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %s%-14s%s %s\n", c, $$1, r, $$2}' $(MAKEFILE_LIST); \
	printf "\n$${b}Variables:$$r\n"; \
	printf "  $$c%-14s$$r %s\n" \
		"TAGS" "Comma-separated tags to run (converge, check-diff)" \
		"SKIP_TAGS" "Comma-separated tags to skip" \
		"VERBOSE" "Ansible verbosity: v, vv, vvv" \
		"BECOME" "Default -K (ask for the sudo password); BECOME= with passwordless sudo" \
		"RELEASE" "Fedora release for check-upgrade (default: $(RELEASE))"; \
	printf "\n$${b}Examples:$$r\n  make check-diff TAGS=sddm\n  make converge SKIP_TAGS=projects\n  make check-upgrade RELEASE=46\n\n"
