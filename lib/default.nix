# lib/default.nix
# What the flake exports as `lib`: the module list, the build types, and the functions that build
# a machine from them. Members' flakes and installed machines' /etc/nixos call these.
{
  self,
  nixpkgs,
  nix-ros-overlay,
  disko,
}:
let
  inherit (nixpkgs) lib;

  # Every module, keyed by its name in nixosModules. Each is inert until enabled.
  modules = {
    base = import ../modules/core/base.nix { inherit self disko; };
    users = ../modules/core/users.nix;
    remote-admin = ../modules/core/remote-admin.nix;
    shell = ../modules/core/shell.nix;
    desktop = ../modules/desktop;
    cuda = ../modules/hardware/cuda.nix;
    can = ../modules/hardware/can.nix;
    portable = ../modules/hardware/portable.nix;
    zed = ../modules/hardware/zed.nix;
    ros = import ../modules/robotics/ros.nix { inherit nix-ros-overlay; };
    vehicle = ../modules/robotics/vehicle.nix;
    time-sync = ../modules/robotics/time-sync.nix;
    perception = ../modules/robotics/perception.nix;
  };

  # Every build type (lib/hosts.nix): the platform it's for and its directory in hosts/.
  hosts = lib.mapAttrs (name: system: {
    inherit system;
    module = ../hosts/${name};
  }) (import ./hosts.nix);

  # Builds a machine from this flake's modules plus your own. Members' flakes can call this
  # instead of nixpkgs.lib.nixosSystem.
  mkSystem =
    {
      system,
      modules ? [ ],
      specialArgs ? { },
    }:
    lib.nixosSystem {
      inherit system;
      specialArgs = {
        uweaiNix = self;
      }
      // specialArgs;
      modules = [
        self.nixosModules.default
        disko.nixosModules.disko
        {
          nixpkgs.hostPlatform = lib.mkDefault system;
          system.configurationRevision = lib.mkDefault (self.rev or self.dirtyRev or null);
        }
      ]
      ++ modules;
    };

  # A build type, with your own modules on top.
  mkHost =
    name:
    {
      modules ? [ ],
    }:
    mkSystem {
      inherit (hosts.${name}) system;
      modules = [ hosts.${name}.module ] ++ modules;
    };
in
{
  inherit
    modules
    hosts
    mkSystem
    mkHost
    ;

  allModules = {
    imports = builtins.attrValues modules;
  };

  # What an installed machine's /etc/nixos/flake.nix calls: its build type, with local.nix on top,
  # and ads-update / ads-apply pointed at /etc/nixos so local changes survive society updates.
  mkLocal =
    {
      host,
      modules ? [ ],
      flakeDir ? "/etc/nixos",
    }:
    mkHost host {
      modules = [ { ads.base.updateFlake = lib.mkDefault "path:${flakeDir}#${host}"; } ] ++ modules;
    };

  # The ads-install script, for a given package set.
  installer =
    pkgs:
    pkgs.callPackage ../pkgs/ads-install {
      disko = disko.packages.${pkgs.stdenv.hostPlatform.system}.disko;
      flake = self;
    };

  # The shared btrfs disk layout, for hosts that want it.
  diskoBtrfs = import ./disko-btrfs.nix;
}
