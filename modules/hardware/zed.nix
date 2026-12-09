# modules/hardware/zed.nix
# Stereolabs ZED cameras (ZED 2, ZED 2i) and the ZED SDK (pkgs/zed-sdk). On by default wherever
# ads.cuda is, and on the Jetson.
#
# The SDK wants a writable install directory: it downloads each camera's calibration into
# settings/ and its AI models into resources/, and works offline once they are there. That is
# `dataDir`, links to the SDK in the store plus those two folders, writable by the `video` group.
# $ZED_DIR points at it, for the SDK at runtime and for CMake's find_package(ZED). /usr/local/zed
# links there too, for anything that still assumes Stereolabs' default path.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.ads.zed;
  sdk = cfg.package;
in
{
  options.ads.zed = {
    enable = lib.mkEnableOption "ZED stereo cameras and the ZED SDK";

    package = lib.mkOption {
      type = lib.types.package;
      default = import ../../lib/zed-sdk.nix pkgs;
      defaultText = lib.literalExpression "import \"\${uweai-nix}/lib/zed-sdk.nix\" pkgs";
      description = "The ZED SDK.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/zed";
      description = ''
        The SDK's install directory ($ZED_DIR): links to the package, and the calibration
        (settings/) and AI models (resources/) it downloads, kept across SDK updates.
      '';
    };

    usrLocalLink = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Also make /usr/local/zed a link to dataDir, Stereolabs' default install path.";
    };
  };

  config = lib.mkIf cfg.enable {
    nixpkgs.config.allowUnfree = lib.mkDefault true;

    environment.systemPackages = [ sdk ];
    environment.variables.ZED_DIR = cfg.dataDir;

    # Stereolabs' own rules where the installer has them, and these regardless: the camera's USB
    # and HID interfaces (vendor 2b03) usable without root, and never suspended, which drops frames.
    services.udev.packages = [ sdk ];
    services.udev.extraRules = ''
      SUBSYSTEM=="usb", ATTRS{idVendor}=="2b03", MODE="0666"
      KERNEL=="hidraw*", ATTRS{idVendor}=="2b03", MODE="0666"
      ACTION=="add", SUBSYSTEM=="usb", ATTRS{idVendor}=="2b03", TEST=="power/control", ATTR{power/control}="on"
    '';

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0755 root root -"
      "d ${cfg.dataDir}/settings 2775 root video -"
      "d ${cfg.dataDir}/resources 2775 root video -"
    ]
    # Everything else in the package, as links, refreshed on every switch.
    ++ map (name: "L+ ${cfg.dataDir}/${name} - - - - ${sdk}/${name}") [
      "include"
      "lib"
      "firmware"
      "tools"
      "doc"
      "bin"
      "zed-config.cmake"
      "zed-config-version.cmake"
    ]
    ++ lib.optional cfg.usrLocalLink "L+ /usr/local/zed - - - - ${cfg.dataDir}";

    # The camera's video device is the video group's, and so are the downloads above.
    users.users.${config.ads.user.name}.extraGroups = lib.mkIf config.ads.user.enable [ "video" ];
  };
}
