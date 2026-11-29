#!/usr/bin/python3
"""Check that every package in the playbook's package lists exists in a Fedora release.

Usage: scripts/check-packages.py [RELEASEVER]   (default: the running release)

Run before `dnf system-upgrade` with the target release to find renamed or
retired packages. Reads vars/packages.yml and roles/*/vars/main.yml. Packages
built locally by the hyprland role and @groups are skipped. Queries the repos
enabled on this host, so RPM Fusion packages only resolve where it is enabled.
"""
import pathlib
import subprocess
import sys

import yaml

root = pathlib.Path(__file__).resolve().parent.parent
releasever = sys.argv[1] if len(sys.argv) > 1 else None


def lists_in(path):
    data = yaml.safe_load(path.read_text()) or {}
    for key, value in data.items():
        if isinstance(value, list) and all(isinstance(v, str) for v in value):
            yield key, value


hyprland = yaml.safe_load((root / "roles/hyprland/defaults/main.yml").read_text())
local = set(hyprland["hyprland_local_specs"]) | set(hyprland["hyprland_local_install"])

wanted = {}  # package -> source list
files = [root / "vars/packages.yml", *sorted(root.glob("roles/*/vars/main.yml"))]
for path in files:
    for key, packages in lists_in(path):
        for pkg in packages:
            wanted.setdefault(pkg, f"{path.relative_to(root)}:{key}")

skipped = sorted(p for p in wanted if p.startswith("@") or p in local)
query = sorted(p for p in wanted if p not in skipped)


def repoquery(*args):
    # hyprland-local has skip_if_unavailable=False and no builds for a new release yet
    cmd = ["dnf", "repoquery", "-q", "--disablerepo=hyprland-local", "--queryformat", "%{name}\n", *args]
    if releasever:
        cmd.insert(2, f"--releasever={releasever}")
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f"dnf repoquery failed:\n{result.stderr}")
    return set(result.stdout.split())


found = repoquery(*query)
missing = [p for p in query if p not in found]
# Entries can name a capability instead of a package (e.g. foot-terminfo)
missing = [p for p in missing if not repoquery("--whatprovides", p)]

print(f"Fedora {releasever or 'current'}: {len(query) - len(missing)}/{len(query)} packages found, "
      f"{len(skipped)} skipped ({', '.join(skipped)})")
for pkg in missing:
    print(f"MISSING  {pkg:30} {wanted[pkg]}")
sys.exit(1 if missing else 0)
