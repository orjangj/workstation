# Workstation

Ansible provisioning for a Hyprland development workstation on Fedora 44+. It takes a minimal Fedora install to a working desktop: Hyprland (built locally with mock), SDDM with a hyprlock-style login screen, PipeWire, GPU drivers, development tools, theming and your dotfiles. The playbook stops on any other distribution or older release.

## Install

### 1. Install Fedora

Use the **Fedora Everything netinstall ISO** (Fedora 44 or newer; on the Fedora download site under "Everything", network installer). In the installer:

- **Software Selection:** "Minimal Install". No add-ons needed; the playbook installs the rest.
- **User Creation:** create your user and tick **"Add administrative privileges to this user account"** (wheel group). The playbook needs sudo.
- **Installation Destination:** the default btrfs layout works; disk encryption is optional.

Installing from another ISO, or running on an existing Fedora system? See [Other flavors](#other-flavors).

After the first boot, use **Ethernet** (a dock's port works): the minimal system may lack the Wi-Fi plugin and firmware until the playbook adds them.

### 2. Get the repository and bootstrap

```bash
sudo dnf install git
git clone https://github.com/orjangj/workstation.git
cd workstation
bash bootstrap.sh
```

`bootstrap.sh` installs Ansible (ansible-core from the Fedora repos), make and the lint tools, and enables the pre-commit hook.

Using your own dotfiles or a fork? Edit `group_vars/all.yml` first, see [Customize](#customize).

### 3. Provision

```bash
make converge
```

Asks for the sudo password once. The first run takes a long time: it builds the Hyprland stack with mock, and on NVIDIA hosts waits for the driver's kernel module to build. Repos (dotfiles, projects, wallpapers) are cloned over HTTPS, so no SSH key is needed yet.

### 4. Reboot and log in

Reboot when the run ends with "Reboot to load new drivers, start the login manager and apply group changes". Then:

1. In SDDM, pick the **Hyprland** session (not "Hyprland (uwsm-managed)": the dotfiles start their services themselves) and log in. The login also unlocks the GNOME keyring. The login screen works from the keyboard: F1 power menu, F2 session list, F3 user list; Up/Down and Enter pick an entry, Esc closes the list. The weston-based greeter may show no mouse pointer (seen on an Intel/NVIDIA ThinkPad and in the Vagrant VM).
2. Connect to Wi-Fi with `nmtui` if needed.
3. Set up GitHub for pushing: `gh auth login` (can create and upload an SSH key). Clones push over SSH (`pushurl`) and pull over HTTPS.
4. Optional: update firmware with `fwupdmgr update`.

## Other flavors

The playbook also runs on other Fedora 44+ editions and spins, fresh or long installed. It adds Hyprland next to the existing desktop and removes nothing. Check what it would change first:

```bash
make check-diff
```

| Flavor | How it works with this project |
|--------|--------------------------------|
| Workstation (GNOME) | Works. SDDM replaces GDM on the next boot; GNOME stays installed and selectable as a session. To go back: `sudo systemctl enable gdm --force && sudo reboot` |
| KDE Plasma | Works; already uses SDDM. The playbook sets the nordlock theme in `/etc/sddm.conf.d/10-nordlock.conf`; SDDM settings changed in Plasma's System Settings (`kde_settings.conf`) sort after it and win. Unverified on a Plasma install |
| Other desktop spins (Xfce, Cinnamon, Sway, ...) | Works. Their login manager is replaced by SDDM; the desktop stays selectable as a session |
| Server | Works, but brings Cockpit and other server defaults you do not need |
| Atomic desktops (Silverblue, Kinoite, Sway Atomic, ...) | Not supported: the system is read-only and installs software with rpm-ostree, while the playbook uses dnf |

On every flavor, existing checkouts (dotfiles, projects, wallpapers) are left as they are; the playbook only clones what is missing. Dotfiles are linked into `$HOME` with GNU Stow; unedited `/etc/skel` copies of `.bashrc` and `.bash_profile` are removed first, any other file in the way stops the run without changes.

## Customize

Personal settings live in `group_vars/all.yml` and override the role defaults:

| Variable | Purpose |
|----------|---------|
| `dotfiles_repo` | Git repo of GNU Stow packages, cloned to `~/projects/git/dotfiles` on the first run and linked into `$HOME`. The Hyprland, waybar and terminal configs come from here |
| `projects_repos` | GitHub repos (`owner/name.git`) cloned into `~/projects/git` |
| `theming_wallpaper_sources` | Git repos cloned into `~/.local/share/backgrounds` |
| `nerdfonts_version`, `nerdfonts_families` | Nerd Font release and families |
| `theming_nordzy_cursors_version`, `theming_nordzy_icon_version` | Icon and cursor theme releases. A role default of `latest` installs once and never updates; pin a tag to get upgrades |

Package lists live in each role's `vars/main.yml`; base CLI packages are in `roles/base/vars/main.yml`.

## Day to day

| Command | Does |
|---------|------|
| `make converge` | Provision this machine |
| `make check-diff` | Show what `converge` would change (`--check --diff`) |
| `make check-upgrade` | Before a Fedora release upgrade: check every package exists in the next release (`RELEASE=46` for another) |
| `make lint` | Run the pre-commit hooks (ansible-lint, syntax check, shellcheck) |
| `make tags` | List the playbook's tags |

`TAGS`, `SKIP_TAGS` and `VERBOSE` (`v`, `vv`, ...) apply to `converge` and `check-diff`:

```bash
make converge TAGS=neovim,theming
make check-diff TAGS=sddm VERBOSE=v
```

Each role has a tag with its name; `libvirt` is an alias for `virtualization`. Set `BECOME=` to skip the sudo prompt with passwordless sudo.

**Updates.** Re-running the playbook is safe. It installs missing packages and pinned versions, but does not upgrade the system (`sudo dnf upgrade`) and does not pull the dotfiles or other cloned repos; pull those yourself. Hyprland updates go through the vendored spec files, see `roles/hyprland/files/specs/README.md`.

## Fedora release upgrade

The package lists and the Vagrant box follow one Fedora release. Move them to the new release first, test in the VM, then upgrade the laptop. The examples below upgrade to Fedora 46.

### Before

1. Run `make check-upgrade`, which checks the next release by default. It lists the packages the new release no longer has; drop or replace them in the role's `vars/main.yml`.
2. Build Hyprland for the new release, as described in `roles/hyprland/files/specs/README.md`. Fedora does not ship Hyprland, and the upgrade fails while the local repo has no build for the new release.
3. Point the `Vagrantfile` at the new release's cloud box, then `vagrant destroy` and `vagrant up`. Check that the login screen, a Hyprland login and waybar work.
4. Leave room in `/boot` for the new kernel. Remove the oldest kernels with `sudo dnf remove $(dnf repoquery --installonly --latest-limit=-1 -q)`.
5. Run `sudo dnf upgrade --refresh` and reboot, so the upgrade starts from an up-to-date system with a working NVIDIA module.

### Upgrade

```bash
sudo dnf system-upgrade download --releasever=46
sudo dnf offline reboot
```

The machine reboots into the upgrade, and once more into the new release. Have the disk passphrase ready.

### After

1. Run `make converge`.
2. Run `sudo remove-retired-packages` to remove packages the new release dropped, and `sudo rpmconf -a` to merge `.rpmnew` config files.
3. Check the NVIDIA module with `modinfo -F version nvidia`; akmods builds it in the background on the first boot.
4. If the release moves Python to a new version (for example 3.14 to 3.15), reinstall every tool installed with uv with `uv tool upgrade --all --reinstall`. Recreate project virtualenvs the same way (`uv venv` or `uv sync`).

A tool's virtualenv runs `/usr/bin/python`, which now starts the new Python, while its packages are still installed for the old one. Python tools such as mypy then fail with `No module named 'mypy'`. A tool that ships a binary, such as ruff, still runs, but `uv tool list` and `uv tool upgrade` can no longer find its package.

## Roles

| Role | Description |
|------|-------------|
| base | DNF settings and base CLI packages |
| hardware | Firmware (`@hardware-support`), sensors, diagnostics |
| network | NetworkManager with Wi-Fi/Bluetooth/WWAN plugins and nmtui |
| bluetooth | BlueZ bluetooth stack |
| audio | PipeWire audio stack with ALSA and PulseAudio compatibility |
| rpmfusion | RPM Fusion free and nonfree repositories; a dependency of gpu and gaming |
| gpu | Auto-detect GPU vendor (Intel/AMD/NVIDIA), install drivers and media codecs |
| firewall | firewalld on the `public` zone, without ssh (kept in the Vagrant VM) |
| ssh | ssh client; sshd installed but masked (`ssh_server_enabled`, on in the Vagrant VM) |
| auth | authselect `local` profile; fingerprint login with `auth_fingerprint` |
| boot | Plymouth boot splash (also the LUKS passphrase prompt) |
| storage | SSD TRIM timer, zram compressed swap and compsize |
| power | Power profile management (tuned with tuned-ppd) |
| hyprland | Hyprland and its tools (hypridle, hyprlock, hyprpaper, waybar, rofi, ...), built locally with mock from `roles/hyprland/files/specs/` |
| terminal | Terminal emulators (kitty, foot) and bash as login shell |
| virtualization | QEMU/KVM with virt-manager, Vagrant, Podman, quickemu |
| gaming | Steam (RPM Fusion nonfree) |
| devtools | C/C++ and embedded development tools |
| neovim | Neovim and the external tools its config uses |
| nerdfonts | Nerd Font families |
| dotfiles | Dotfiles cloned once and linked with GNU Stow |
| theming | Nordic GTK theme, Nordzy icons and cursors, Rubik and fallback fonts (emoji, math, CJK), wallpapers |
| xdg | XDG desktop portals and user directories |
| sddm | SDDM with the nordlock theme (styled like hyprlock) and keyring unlock at login |
| projects | Personal GitHub projects in `~/projects/git` |

## Testing

The `Vagrantfile` provisions a Fedora 44 VM with the libvirt provider:

```bash
vagrant up                                # create and provision
TAGS=gpu,theming,sddm vagrant provision   # re-run specific roles
VERBOSE=v vagrant provision               # verbose output
DISPLAY_CONSOLE=1 vagrant up              # open the graphical console
VM_RESOLUTION=1920x1200 vagrant reload    # guest display size (default 1920x1080)
virt-viewer --connect qemu:///system --attach workstation_fedora  # attach to a running VM
vagrant rsync                             # copy newer host Hyprland builds and dotfiles into the VM
DOTFILES_FROM_GIT=1 vagrant up            # clone dotfiles from GitHub instead of copying the host checkout
vagrant destroy                           # tear down
```

The VM gets half the host's RAM and CPU cores, a 40 GB disk and SPICE graphics. If the host has built the Hyprland stack (`/var/lib/hyprland-rpm`), the VM reuses those builds instead of running mock.

## Development

```
converge.yml              Main playbook: facts, Fedora check, roles, reboot handler
group_vars/all.yml        Personal configuration
roles/<role>/             tasks/, vars/ (packages), defaults/ (overridable)
scripts/check-packages.py Package check behind make check-upgrade
Makefile, bootstrap.sh    Entry points
Vagrantfile               VM tests
```

The pre-commit hooks (ansible-lint, syntax check, shellcheck) run on every commit; `make lint` runs them by hand.
