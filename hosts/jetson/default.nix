# hosts/jetson/default.nix
# The Jetson Orin Nano Super dev kit: the car's perception computer. Headless
# ROS on its own NVMe, with NVIDIA's JetPack 6 kernel, drivers and CUDA from
# jetpack-nixos, the Hesai Pandar40P lidar on its Ethernet port and the ZED 2i
# stereo camera on USB, for cone detection.
#
# Unlike the other builds this one lives on the machine's internal drive. Its
# boot firmware (UEFI, in the module's QSPI flash) is written first from a
# bench machine over USB with `nix build .#jetson-flash`; then the Jetson is
# started from its installer stick (`.#jetson-installer-iso`) and
# `ads-install jetson /dev/nvme0n1` puts this build on the NVMe. See
# docs/Hosts/jetson.md.
{ config, lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
    (import ../../lib/disko-btrfs.nix { })
  ];

  networking.hostName = lib.mkDefault "uweai-jetson";

  # The Jetson's UEFI boots the removable-media path, so no NVRAM entry is
  # needed and reflashing the firmware doesn't lose the boot entry.
  boot.loader.systemd-boot.enable = lib.mkDefault true;
  boot.loader.systemd-boot.configurationLimit = lib.mkDefault 10;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;
  boot.loader.efi.efiSysMountPoint = lib.mkDefault "/boot";

  ads.base.enable = lib.mkDefault true;
  ads.user.enable = lib.mkDefault true;
  ads.remoteAdmin.enable = lib.mkDefault true;
  # Its screen shows no Linux console, so SSH is the only way in. These are
  # the keys the Jetson accepted under Ubuntu.
  ads.remoteAdmin.adminKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM7Jm40Jeabqd6xXioBCzsXaG0KseNtRpNfg+C+vO2dC seth@CandyO"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJV8w8LdR03Z87n35H/xcmbKn8ROv44LJn1pLJ19mBVA seth@neverme"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBrxjjPBOHiXI7eqnLTavnCp7LnLv/fBV5Sc+ytDxyPz c@pingu"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICtRdSGsf9kdFCSTifgSlv+4w4i8uaX5cx4zd8USINrK c@nixos"
  ];

  ads.ros = {
    enable = lib.mkDefault true;
    desktop = lib.mkDefault false;
    gazebo = lib.mkDefault false;
    localhostOnly = lib.mkDefault false;
  };
  ads.desktop.enable = lib.mkDefault false;
  ads.shell = {
    enable = lib.mkDefault true;
    editor = lib.mkDefault "nvim";
  };

  # Full power (MAXN_SUPER, the mode it ran under Ubuntu); 1 is 25 W and
  # 0 is 15 W if the car's power budget needs it.
  services.nvpmodel.profileNumber = lib.mkDefault 2;

  # One Ethernet port for everything wired. The Hesai Pandar40P sits at its
  # factory address 192.168.1.201 and sends to 192.168.1.100: point cloud on
  # UDP 2368, PTC on 9347. 10.10.0.11 is on the car's network, next to the
  # car PC at 10.10.0.10, for ROS. The port keeps asking for DHCP as well,
  # without giving up, so plugged into a router instead it also gets an
  # ordinary address and shows up as uweai-jetson.local.
  networking.networkmanager.ensureProfiles.profiles.lidar-wired = {
    connection = {
      id = "lidar-wired";
      type = "ethernet";
      autoconnect = "true";
    };
    ipv4 = {
      method = "auto";
      address1 = "192.168.1.100/24";
      address2 = "10.10.0.11/24";
      dhcp-timeout = "2147483647";
    };
    ipv6.method = "disabled";
  };
  services.avahi = {
    enable = lib.mkDefault true;
    nssmdns4 = lib.mkDefault true;
    publish = {
      enable = lib.mkDefault true;
      addresses = lib.mkDefault true;
    };
  };
  networking.firewall.allowedUDPPorts = [
    2368
    9347
  ];

  # Perception at boot (modules/robotics/perception.nix): the ZED and cone detection in
  # UWE-FSAI's container, with the GPU passed in, and the Hesai driver natively.
  ads.perception.enable = lib.mkDefault true;
  # Above jetpack-nixos's mkDefault, still below a plain local.nix setting.
  hardware.nvidia-container-toolkit.enable = lib.mkOverride 900 true;
  users.users.${config.ads.user.name}.extraGroups = lib.mkIf config.ads.user.enable [
    "docker"
    "video"
  ];
  # The car's clock comes from the InCarPC.
  ads.timeSync.role = lib.mkDefault "client";
  # Stereolabs' rules: the camera (vendor 2b03) usable without root, and
  # never suspended, which drops frames.
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTRS{idVendor}=="2b03", MODE="0666"
    KERNEL=="hidraw*", ATTRS{idVendor}=="2b03", MODE="0666"
    ACTION=="add", SUBSYSTEM=="usb", ATTRS{idVendor}=="2b03", TEST=="power/control", ATTR{power/control}="on"
  '';

  # Starts unattended in the car.
  boot.loader.timeout = lib.mkDefault 1;

  services.journald.settings.Journal = {
    Storage = lib.mkDefault "persistent";
    SystemMaxUse = lib.mkDefault "2G";
  };
}
