# Workstation

Ansible-based provisioning for a Hyprland development workstation. Takes a minimal Fedora install to a fully working desktop environment with development tools, theming, and system services configured.

## Supported Distributions

Fedora 44+ only. The playbook stops on any other distribution or older release.

## Prerequisites

A minimal Fedora 44+ install with a user account and network access. `bootstrap.sh` installs Ansible from the Fedora repos; the playbook is tested with that version (ansible-core 2.20). DNF parallel downloads and fastest mirror are configured automatically by the playbook.

## Quick Start

1. **Get the repository**:

   ```bash
   sudo dnf install git
   git clone https://github.com/orjangj/workstation.git
   cd workstation
   ```

2. **Bootstrap** (installs Ansible, make and the lint tools, and enables the pre-commit hook):

   ```bash
   bash bootstrap.sh
   ```

3. **Run full provisioning**:

   ```bash
   make converge
   ```

   Asks for the sudo password once. The first run builds the Hyprland stack with mock, which takes a long time, and on NVIDIA hosts waits for the driver's kernel module to build. Repos (dotfiles, projects, wallpapers) are cloned over HTTPS and need no SSH key; pushes go over SSH (`pushurl`), so add a key before pushing, e.g. with `gh auth login`.

4. **Reboot** (the run ends with a reminder) to start SDDM and log into Hyprland.

## Usage

Run specific roles using tags:

```bash
ansible-playbook converge.yml --tags neovim
ansible-playbook converge.yml --tags network,audio,theming
```

Each role has a tag with its name. Other tags:

| Tag | Runs |
|-----|------|
| `package` | Base packages from `vars/packages.yml` |
| `projects` | Clone personal git projects (`projects` in `vars/configs.yml`) |
| `libvirt` | Same as `virtualization` |

## Project Structure

```
converge.yml              Main playbook
Makefile                  Shortcuts for the commands in this README
bootstrap.sh              First-time setup script
ansible.cfg               Ansible configuration
inventory                 Localhost inventory
Vagrantfile               VM testing configuration
scripts/check-packages.py Package list check for a Fedora release
vars/
  packages.yml            Base packages
  configs.yml             Pinned versions and configuration
roles/
  <role>/
    tasks/main.yml        Role tasks
    vars/main.yml         Role-internal variables (packages, etc.)
    defaults/main.yml     User-overridable defaults
```

## Roles

| Role | Description |
|------|-------------|
| hardware | Base hardware support (firmware, sensors, diagnostics) |
| network | NetworkManager |
| bluetooth | BlueZ bluetooth stack |
| audio | PipeWire audio stack with ALSA and PulseAudio compatibility |
| gpu | Auto-detect GPU vendor (Intel/AMD/NVIDIA) and install drivers |
| firewall | firewalld |
| storage | SSD TRIM timer and zram compressed swap |
| power | Power profile management (tuned) |
| hyprland | Hyprland compositor with ecosystem tools (hypridle, hyprlock, hyprpaper, waybar, wofi, etc.). Built locally with mock from `roles/hyprland/files/specs/`, see its README |
| terminal | Terminal emulators (kitty, foot) and shell configuration (bash/zsh) |
| virtualization | QEMU/KVM with virt-manager, Vagrant, Podman, quickemu |
| devtools | C/C++ and embedded development tools |
| neovim | Neovim and the external tools its config uses |
| nerdfonts | Nerd Font families |
| dotfiles | Deploy dotfiles via bare git repository (first run only; pull updates yourself) |
| theming | Nordic GTK theme, Nordzy icons and cursors, Rubik font, wallpapers |
| xdg | XDG desktop portals and user directories |
| sddm | SDDM display manager with Hyprland session, the nordlock theme (styled like hyprlock), and keyring unlock at login |

## Configuration

Global configuration lives in two files under `vars/`:

- **`vars/packages.yml`** — Base packages
- **`vars/configs.yml`** — Pinned tool versions, dotfiles repo URL, wallpaper sources, theme versions

Role defaults can be overridden in `vars/configs.yml`. For example:

```yaml
nerdfonts_version: "v3.4.0"
theming_nordzy_cursors_version: "v2.4.0"
```

Settings worth knowing:

| Variable | Default | Effect |
|----------|---------|--------|
| `hyprland_source` | `local` | `local` builds the Hyprland stack with mock; `copr` installs from `hyprland_copr_repo` |
| `terminal_shell` | `bash` | Login shell: `bash` or `zsh` |
| `nerdfonts_version`, `theming_nordzy_*_version` | `latest` | `latest` installs once and never updates; pin a tag to get upgrades |

## Make targets

The `Makefile` wraps the commands below. `make` lists the targets:

```bash
make check-diff TAGS=sddm         # what converge would change (asks for the sudo password)
make converge SKIP_TAGS=projects  # provision this machine
make lint                         # pre-commit hooks
make check-upgrade RELEASE=45     # before a release upgrade: all packages exist?
```

`TAGS`, `SKIP_TAGS` and `VERBOSE` (`v`, `vv`, ...) apply to `converge` and `check-diff`. Set `BECOME=` to skip the sudo prompt with passwordless sudo.

## Development

Lint, syntax check and shellcheck run as pre-commit hooks. `bootstrap.sh` installs the tools and enables the hook; run them by hand with `make lint`.

Before a Fedora release upgrade, check that every package in the playbook exists in the new release:

```bash
scripts/check-packages.py 45
```

## Testing

The project includes a Vagrantfile for testing in a VM using the libvirt provider.

```bash
# Spin up a Fedora VM
vagrant up

# Run specific roles
TAGS=gpu,theming,sddm vagrant provision

# Enable verbose output
VERBOSE=v vagrant up

# Launch graphical console
DISPLAY_CONSOLE=1 vagrant up

# Attach to the display of a running VM
virt-viewer --connect qemu:///system --attach workstation_fedora

# Copy newer host Hyprland builds into the VM before provisioning
vagrant rsync

# Tear down
vagrant destroy
```

The VM automatically uses half the host's RAM and CPU cores, with a 40GB disk and SPICE graphics. If the host has built the Hyprland stack (`/var/lib/hyprland-rpm`), the VM reuses those builds instead of running mock; see `roles/hyprland/files/specs/README.md`.
