# Workstation

Ansible-based provisioning for a Hyprland development workstation. Takes a minimal Fedora install to a fully working desktop environment with development tools, theming, and system services configured.

## Supported Distributions

Fedora 44+ only. The playbook stops on any other distribution or older release.

## Prerequisites

A minimal Fedora 44+ install with a user account and network access. `bootstrap.sh` installs Ansible from the Fedora repos; the playbook is tested with that version (ansible-core 2.20). DNF parallel downloads and fastest mirror are configured automatically by the playbook.

## Quick Start

1. **Bootstrap** (installs Ansible and minimal dependencies):

   ```bash
   bash bootstrap.sh
   ```

2. **Run full provisioning**:

   ```bash
   ansible-playbook converge.yml
   ```

3. **Reboot** to start SDDM and log into Hyprland.

## Usage

Run specific roles using tags:

```bash
ansible-playbook converge.yml --tags neovim
ansible-playbook converge.yml --tags network,audio,theming
```

## Project Structure

```
converge.yml              Main playbook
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
| network | NetworkManager and applet |
| bluetooth | BlueZ bluetooth stack |
| audio | PipeWire audio stack with ALSA, PulseAudio compatibility, and media controls |
| gpu | Auto-detect GPU vendor (Intel/AMD/NVIDIA) and install drivers |
| firewall | firewalld |
| storage | SSD TRIM timer and zram compressed swap |
| power | Power profile management (tuned) |
| hyprland | Hyprland compositor with ecosystem tools (hypridle, hyprlock, hyprpaper, waybar, wofi, etc.) |
| terminal | Terminal emulators (kitty, foot) and shell configuration (bash/zsh) |
| virtualization | QEMU/KVM with virt-manager, Vagrant, Podman, quickemu |
| devtools | C/C++ and embedded development tools |
| neovim | Neovim (package or source install) |
| nerdfonts | Nerd Font families |
| lazygit | Build lazygit from source |
| dotfiles | Deploy dotfiles via bare git repository |
| theming | Nordic GTK/Qt themes, Nordzy icons and cursors, Breeze SDDM theme, wallpapers |
| polkit | polkit authentication agent |
| xdg | XDG desktop portals and user directories |
| sddm | SDDM display manager with Hyprland session |
| renode | Renode hardware simulation framework |

## Configuration

Global configuration lives in two files under `vars/`:

- **`vars/packages.yml`** — Base packages
- **`vars/configs.yml`** — Pinned tool versions, dotfiles repo URL, wallpaper sources, theme versions

Role defaults can be overridden in `vars/configs.yml`. For example:

```yaml
lazygit_version: "v0.59.0"
nerdfonts_version: "v3.4.0"
theming_nordzy_cursors_version: "v2.4.0"
```

## Development

Lint, syntax check and shellcheck run as pre-commit hooks:

```bash
sudo dnf install pre-commit python3-ansible-lint ShellCheck
pre-commit install
pre-commit run --all-files   # run once by hand
```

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

The VM automatically uses half the host's RAM and CPU cores, with a 40GB disk and SPICE graphics. If the host has built the Hyprland stack (`/var/cache/hyprland-rpm`), the VM reuses those builds instead of running mock; see `roles/hyprland/files/specs/README.md`.
