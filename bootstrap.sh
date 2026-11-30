#!/bin/bash
set -euo pipefail

# shellcheck source=/dev/null
distro=$(. /etc/os-release && echo "$ID")

if [[ $distro != fedora ]]; then
  echo "Only Fedora is supported, found '$distro'" >&2
  exit 1
fi

# ansible runs the playbook, make the Makefile; the rest are for the pre-commit hooks
sudo dnf install ansible gh git make python3 pre-commit python3-ansible-lint ShellCheck

# Lint hooks on commit
cd "$(dirname "$0")"
pre-commit install
