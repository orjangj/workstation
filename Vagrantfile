# -*- mode: ruby -*-
# vi: set ft=ruby :

VAGRANTFILE_API_VERSION = "2"

vm_name = "fedora"
playbook = ENV['PLAYBOOK'] || "converge.yml"
tags = ENV['TAGS']  # unset: run everything
display = %w[1 true yes].include?(ENV['DISPLAY_CONSOLE'].to_s.downcase)
vm_width, vm_height = (ENV['VM_RESOLUTION'] || "1920x1080").split("x").map(&:to_i)

host_memory = `grep MemTotal /proc/meminfo`.split[1].to_i / 1024
# MemTotal shifts by a few MiB between host kernels. A changed v.memory makes
# vagrant-libvirt call virDomainSetMemory on the shut-off domain, which fails.
# Whole GiB keeps the value stable across host reboots.
vm_memory = host_memory / 2 / 1024 * 1024
host_cpus = `nproc`.to_i

# 3D acceleration (SPICE GL) needs a render node QEMU can use. Without one set,
# libvirt takes the first /dev/dri/renderD* it finds; on hybrid laptops that can
# be the NVIDIA GPU, whose EGL fails inside the libvirt sandbox (EGL_NOT_INITIALIZED).
# Pick the first render node not driven by nvidia (Intel/AMD, Mesa).
render_node = Dir.glob("/sys/class/drm/renderD*").sort.map { |n|
  driver = File.join(n, "device", "driver")
  [File.basename(n), File.exist?(driver) ? File.basename(File.realpath(driver)) : nil]
}.find { |_, driver| driver && driver != "nvidia" }&.first
render_node &&= "/dev/dri/#{render_node}"

Vagrant.configure(VAGRANTFILE_API_VERSION) do |config|
  #config.vagrant.plugins = "vagrant-libvirt"
  config.ssh.insert_key = false
  config.vm.synced_folder ".", "/vagrant", disabled: true

  # Reuse the host's Hyprland mock builds (hyprland_local_dir). generation.json
  # comes along, so the VM resolves the same NVRs and skips every build that
  # has a success marker. Synced on up/reload; run `vagrant rsync` before
  # `vagrant provision` to pick up newer host builds.
  hyprland_rpm_dir = "/var/lib/hyprland-rpm"
  if File.directory?(hyprland_rpm_dir)
    config.vm.synced_folder hyprland_rpm_dir, hyprland_rpm_dir, type: "rsync",
      owner: "vagrant", group: "vagrant",
      rsync__args: ["--archive", "--delete", "--copy-links"]  # no -z: RPMs are compressed
  end

  # Test the host's dotfiles, uncommitted edits included; the dotfiles role skips cloning
  dotfiles_dir = ENV['DOTFILES_DIR'] || File.expand_path("~/projects/git/dotfiles")
  if File.directory?(dotfiles_dir) && !%w[1 true yes].include?(ENV['DOTFILES_FROM_GIT'].to_s.downcase)
    config.vm.synced_folder dotfiles_dir, "/home/vagrant/projects/git/dotfiles", type: "rsync",
      owner: "vagrant", group: "vagrant",
      rsync__args: ["--archive", "--delete", "--filter=:- .gitignore"]
  end

  # rsync creates the synced folder's parents as root
  config.vm.provision "projects-owner", type: "shell",
    inline: "install -d -o vagrant -g vagrant /home/vagrant/projects /home/vagrant/projects/git"

  config.vm.define :fedora do |fedora|
    fedora.vm.box = "fedora/44-cloud-base"
    fedora.vm.box_url = "https://download.fedoraproject.org/pub/fedora/linux/releases/44/Cloud/x86_64/images/Fedora-Cloud-Base-Vagrant-libvirt-44-1.7.x86_64.vagrant.libvirt.box"
  end

  config.vm.hostname = vm_name

  # REF: https://vagrant-libvirt.github.io/vagrant-libvirt/configuration.html
  config.vm.provider :libvirt do |v|
    # See https://vagrant-libvirt.github.io/vagrant-libvirt/examples.html#qemu-session-support
    #v.qemu_use_session = true  # If set, v.uri is qemu:///session, else uri is qemu:///system
    v.machine_virtual_size = 40  # GB
    v.memory = vm_memory
    v.cpus = host_cpus / 2
    v.cpu_mode = "host-passthrough"
    v.disk_bus = "virtio"
    v.disk_driver :cache => "writeback", :io => "threads"
    v.graphics_type = "spice"
    v.video_type = "virtio"

    # vagrant-libvirt has no render node option, see the StartDomain trigger below
    v.video_accel3d = !render_node.nil?
    v.graphics_gl = !render_node.nil?

    # -------------
    # Input options
    # -------------
    v.input :type => "tablet", :bus => "usb"
  end

  # Runs after vagrant-libvirt defines the domain and before it starts (first boot
  # included). StartDomain keeps these settings when it syncs the XML.
  # The default EDID prefers 1280x800. Resizing to the viewer window needs the
  # X11-only spice-vdagent, which the weston greeter cannot run.
  config.trigger.before :"VagrantPlugins::ProviderLibvirt::Action::StartDomain", type: :action do |trigger|
    trigger.info = "Setting display to #{vm_width}x#{vm_height}" + (render_node ? ", SPICE GL render node to #{render_node}" : "")
    edit = "virt-xml --connect qemu:///system workstation_#{vm_name} --edit"
    cmds = ["#{edit} --video xpath1.set=./model/resolution/@x=#{vm_width},xpath2.set=./model/resolution/@y=#{vm_height}"]
    cmds << "#{edit} --graphics gl.enable=yes,gl.rendernode=#{render_node}" if render_node
    trigger.run = { inline: "bash -c '#{cmds.join(' && ')}'" }
  end

  if display
    config.trigger.before :up do |trigger|
      trigger.info = "Initializing graphical console"
      trigger.run = { inline: "bash -c 'virt-viewer --wait --connect qemu:///system --attach workstation_#{vm_name} &'" }
    end

    config.trigger.after :reload do |trigger|
      trigger.info = "Reconnecting graphical console"
      trigger.run = { inline: "bash -c 'virt-viewer --wait --connect qemu:///system --attach workstation_#{vm_name} &'" }
    end
  end

  # Grow root partition and filesystem to fill the resized disk
  config.vm.provision "shell", inline: <<-SHELL
    ROOT_DEV=$(df / --output=source | tail -1)
    DISK=$(lsblk -ndo PKNAME "$ROOT_DEV")
    PART_NUM=$(cat "/sys/class/block/$(basename $ROOT_DEV)/partition")
    growpart "/dev/$DISK" "$PART_NUM" || true
    if command -v btrfs &>/dev/null && btrfs filesystem show / &>/dev/null; then
      btrfs filesystem resize max /
    elif command -v xfs_growfs &>/dev/null; then
      xfs_growfs /
    else
      resize2fs "$ROOT_DEV"
    fi
  SHELL

  config.vm.provision "ansible" do |ansible|
    ansible.compatibility_mode = "2.0"
    ansible.playbook = playbook
    ansible.verbose = "#{ENV['VERBOSE']}"
    ansible.tags = tags if tags
    # Vagrant manages the VM over ssh
    ansible.extra_vars = { ssh_server_enabled: true, firewall_removed_services: [] }
  end
end
