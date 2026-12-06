# Hyprland spec files

Copied from https://github.com/sdegler/hyprlandRPM at `2e718cf8bb10162b322c183ef41c3a1a63f270e0` (2026-12-06).

Changes from upstream:

- `hyprland/hyprland.spec`: from `hyprland-git/hyprland-git.spec` with `Name: hyprland` and the `%global bumpver` line removed (release tarball build instead of git snapshot). `Source5` (libxkbcommon) is only declared for Fedora < 43, where `%prep` uses it. On Fedora 43, `%prep` replaces `std::string::subview` (C++26, missing in GCC 15) in `src/ipc/s1/S1.cpp`.
- `hyprtoolkit/hyprtoolkit.spec`: removed the commented-out `Patch0` and a duplicate `BuildRequires: pkgconfig(hyprutils)`.
- `hyprland-guiutils/hyprland-guiutils.spec`: removed the commented-out Qt `BuildRequires`/`Requires` and versioned `Obsoletes: hyprland-qtutils`.
- `uwsm/uwsm.spec`: version 0.27.3 (sdegler has 0.24.3). Lists the new `%{_libexecdir}/uwsm/` helpers and the fumon preset; `-Dfumon-preset=disabled` keeps fumon off as before.
- `hyprpolkitagent/hyprpolkitagent.spec`: 0.2.0 is built on hyprtoolkit and sdbus-c++, so the Qt and polkit-qt `BuildRequires` and `Requires: hyprland-qt-support` are gone; requires `polkit` instead.

## Build generations

The playbook hashes every file in this directory. When the hash changes, it starts a new build generation (UTC timestamp) and puts it in `%dist`, e.g. `hyprutils-0.14.3-1.fc44.202611181530`. Every package then gets a new NVR and the whole chain is rebuilt in order, so dependents always link against the current libraries. No manual `Release:` bumps are needed.

mock uses ccache (`/var/cache/mock/<chroot>/ccache`, size `hyprland_local_ccache_size`), so when a new generation rebuilds the chain, unchanged sources are cache hits.

## VM builds

The `Vagrantfile` rsyncs the host's `/var/lib/hyprland-rpm` (results, SRPMs, sources and `generation.json`) into the VM on `vagrant up`/`reload`. With the same spec hash the VM picks the host's generation, finds every `success` marker and skips mock. Run `vagrant rsync` before `vagrant provision` to pick up newer host builds. If the specs differ from the host's last build, the VM starts its own generation and builds the chain itself.

## Updating

1. Edit the spec(s): change `Version:` for a new upstream release, or fix the spec.
2. Check the minimum library versions in the new Hyprland `CMakeLists.txt` (`*_MINIMUM_VERSION`) and bump those specs too.
3. Test in the VM: `TAGS=hyprland vagrant provision`.
4. Apply: `ansible-playbook converge.yml --tags hyprland`. The chain is rebuilt with mock and every package in `hyprland_local_install` is upgraded to the new generation.
5. Update the pinned commit above if changes were taken from sdegler's repo (`git log <pinned>..origin/master -- <dir>`).

Rollback: old generations stay in the local repo, so `sudo dnf downgrade <pkg>` works. Delete old result directories under `/var/lib/hyprland-rpm/repo/results/` to free space.

Until 2026-11 the build directory was `/var/cache/hyprland-rpm`. Move it once before the next run, or the chain is rebuilt from scratch. The repo file must follow right away: dnf fails on the missing path (`skip_if_unavailable=False`), and the role's first dnf task runs before the task that rewrites it.

```bash
sudo mv /var/cache/hyprland-rpm /var/lib/
sudo sed -i 's|/var/cache/hyprland-rpm|/var/lib/hyprland-rpm|' /etc/yum.repos.d/hyprland-local.repo
```

## Fedora release upgrade

Check the package lists, then build for the new release before running `dnf system-upgrade`:

```bash
scripts/check-packages.py 45
ansible-playbook converge.yml --tags hyprland -e hyprland_local_chroot=fedora-45-x86_64
```

The repo uses `$releasever` and `skip_if_unavailable=False`, so a missing build fails the upgrade instead of being skipped.
