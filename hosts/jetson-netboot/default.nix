# hosts/jetson-netboot/default.nix
# The Jetson's installer, started over the network with nothing plugged in. The Jetson's UEFI can
# boot one EFI file over HTTP ("UEFI HTTPv4" in its boot menu), so this is the whole installer in
# one: a unified kernel image (`nix build .#jetson-netboot-efi`) holding the Jetson's kernel, its
# device tree and an initrd that carries the entire system, which then runs from RAM.
#
# Serve the file over HTTP, point the DHCP server's UEFI HTTP clients at it, and from the running
# Jetson `sudo efibootmgr --bootnext <HTTPv4 entry> && sudo reboot`. Then, as with the stick,
# `ssh root@jetson-installer.local` and `ads-install jetson /dev/nvme0n1`. See docs/Hosts/jetson.md.
{
  config,
  lib,
  modulesPath,
  ...
}:
{
  imports = [
    "${modulesPath}/installer/netboot/netboot-minimal.nix"
    ../jetson-installer/common.nix
  ];
  # The netboot ramdisk (initrd plus the squashfs store) in place of the plain initrd.
  boot.uki.settings.UKI.Initrd = "${config.system.build.netbootRamdisk}/initrd";
  boot.uki.name = lib.mkDefault "jetson-installer";
}
