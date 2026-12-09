# lib/hosts.nix
# Every build type and the platform it is for. Plain data, no NixOS module: each name is also a
# directory, hosts/<name>, holding that build's configuration. lib/default.nix turns this into
# `lib.hosts` and the flake's nixosConfigurations, so adding a build type is adding its directory
# and one line here.
{
  # A member's x86 laptop or desktop, started from an external USB SSD.
  dev-x86 = "x86_64-linux";
  # The same, with the NVIDIA driver and CUDA.
  dev-x86-cuda = "x86_64-linux";
  # A VM on an x86 Windows, Linux or Intel Mac machine.
  vm-x86 = "x86_64-linux";
  # A VM on an Apple Silicon Mac (UTM).
  vm-aarch64 = "aarch64-linux";
  # The in-car PC, on its SATA SSD (docs/Hosts/adsdv.md).
  adsdv = "x86_64-linux";
  # The in-car PC's build as a VM, with a virtual CAN bus.
  adsdv-sim = "x86_64-linux";
  # The Jetson Orin Nano Super dev kit, on its own NVMe (docs/Hosts/jetson.md).
  jetson = "aarch64-linux";
  # The Jetson's installer stick.
  jetson-installer = "aarch64-linux";
  # The same installer, started over the network (UEFI HTTP boot).
  jetson-netboot = "aarch64-linux";
  # The x86 installer stick.
  installer = "x86_64-linux";
}
