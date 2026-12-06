# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Ansible-based Linux workstation provisioning. Automates setup of a complete Hyprland development and desktop environment on Fedora.

## Commands

`make` lists `Makefile` targets that wrap the commands below (`make check-diff`, `make converge`, `make lint`, `make check-upgrade`; variables `TAGS`, `SKIP_TAGS`, `VERBOSE`, `BECOME`, `RELEASE`).

**Bootstrap (bare system first-time setup):**
```bash
bash bootstrap.sh
```

**Run full provisioning:**
```bash
ansible-playbook converge.yml
```

**Run specific roles using tags:**
```bash
ansible-playbook converge.yml --tags neovim
ansible-playbook converge.yml --tags network,audio,terminal
```

**Lint (pre-commit hooks: ansible-lint, syntax check, shellcheck):**
```bash
pre-commit run --all-files
```

**Check package lists against a Fedora release (before upgrading):**
```bash
scripts/check-packages.py 45
```

**Test in a VM (Vagrant + libvirt):**
```bash
vagrant up                            # Fedora VM
TAGS=neovim VERBOSE=v vagrant provision  # specific tags, verbose
DISPLAY_CONSOLE=1 vagrant up          # graphical console
vagrant destroy                       # tear down
```

## Architecture

### Playbook Structure

`converge.yml` is the main playbook. It:
1. Gathers system facts (`min` subset)
2. Asserts the host is Fedora 44+
3. Executes roles in sequence (each role has a tag matching its name), from `base` (DNF settings, base packages) to `projects` (personal git clones)
4. Defines the `Reboot required` handler

### Global Variables

- `group_vars/all.yml` — Personal configuration that overrides role defaults: dotfiles repo URL, projects, wallpaper sources, pinned versions

### Roles

Each role lives in `roles/<name>/` with standard Ansible structure (`tasks/main.yml`, optional `defaults/` and `vars/`). Active roles in the playbook: base, hardware, network, bluetooth, audio, gpu, firewall, ssh, auth, boot, storage, power, hyprland, terminal, virtualization, gaming, devtools, neovim, nerdfonts, dotfiles, theming, xdg, sddm, projects. Pulled in as a dependency: rpmfusion (by gpu, gaming).

### Key Patterns

- **Fedora only**: `converge.yml` asserts Fedora 44+ (`ansible_facts['distribution']`, `distribution_major_version`). Ansible comes from the Fedora repos via `bootstrap.sh`. Tasks use `ansible.builtin.dnf`; role package lists are flat lists in `vars/main.yml`
- **Self-contained roles**: Each role owns all its packages and dependencies
- **Shared roles**: a role that others need (`rpmfusion`) is not listed in `converge.yml`; dependants pull it in through `meta/main.yml` `dependencies`, so it runs once, before the first dependant, and with that dependant's tags
- **Hyprland**: Fedora does not ship Hyprland. The hyprland role builds the stack with mock from vendored spec files in `roles/hyprland/files/specs/` into a local dnf repo
- **User-aware paths**: Uses `ansible_facts['user_dir']` and `ansible_facts['user_id']` (`inject_facts_as_vars = false`, so bare `ansible_*` facts are undefined)
- **Git clones**: clone GitHub repos over HTTPS (no key needed) and set `remote.origin.pushurl` to SSH on first clone only; later runs leave existing checkouts alone (`update: false`)
- **Reboot notice**: tasks whose effect needs a reboot or new login notify the play-level `Reboot required` handler
- **Idempotent tasks**: All tasks designed to be safely re-run
- **Variable namespacing**: Role variables are prefixed with `<role_name>_`

### Ansible Configuration

`ansible.cfg` sets roles path to `roles`, inventory to `inventory` (localhost), and enables SSH pipelining.

### VM Testing

The `Vagrantfile` uses the libvirt provider with half host RAM/CPUs, 40GB disk, and SPICE graphics. Set `DISPLAY_CONSOLE=1` to launch virt-viewer. Set `TAGS` to run specific roles. Set `VM_RESOLUTION` (default `1920x1080`) for the guest display size; it applies on the next `vagrant up` or `vagrant reload`. The host's dotfiles checkout (`DOTFILES_DIR`, default `~/projects/git/dotfiles`) is rsynced into the VM on up/reload and `vagrant rsync`; `DOTFILES_FROM_GIT=1` clones from `dotfiles_repo` instead.
