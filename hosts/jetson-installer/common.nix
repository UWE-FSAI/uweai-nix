# hosts/jetson-installer/common.nix
# What the Jetson's two installers share, the USB stick (default.nix) and the network boot image
# (hosts/jetson-netboot): the Jetson's kernel, `ads-install`, and SSH with the keys from
# hosts/jetson, because the Jetson's screen shows no Linux console.
{
  lib,
  pkgs,
  uweaiNix,
  ...
}:
let
  jetson = uweaiNix.nixosConfigurations.jetson.config;
in
{
  imports = [ ../jetson/hardware-configuration.nix ];
  # The installer profiles load drivers for every common PC into the initrd; the Jetson's L4T
  # kernel has none of them, and the build stops at the first one missing.
  hardware.enableAllHardware = lib.mkForce false;
  ads.base.enable = lib.mkDefault true;
  networking.hostName = lib.mkDefault "jetson-installer";
  networking.wireless.enable = lib.mkForce false;
  environment.systemPackages = [ (uweaiNix.lib.installer pkgs) ];

  services.openssh.enable = true;
  users.users.root.openssh.authorizedKeys.keys = jetson.ads.remoteAdmin.adminKeys;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
    };
  };
}
