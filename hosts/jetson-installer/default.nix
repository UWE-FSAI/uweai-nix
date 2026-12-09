# hosts/jetson-installer/default.nix
# The Jetson's installer stick: the NixOS minimal installer with the Jetson's kernel and
# `ads-install` (common.nix). It is used over SSH: plug the Jetson's Ethernet into a router, start
# it from the stick, then `ssh root@jetson-installer.local` and run
# `ads-install jetson /dev/nvme0n1`. hosts/jetson-netboot is the same installer started over the
# network instead.
{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
    ./common.nix
  ];
}
