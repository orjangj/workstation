#!/bin/bash
set -euo pipefail

# shellcheck source=/dev/null
distro=$(. /etc/os-release && echo "$ID")

if [[ $distro != fedora ]]; then
  echo "Only Fedora is supported, found '$distro'" >&2
  exit 1
fi

sudo dnf install ansible gh git python3
