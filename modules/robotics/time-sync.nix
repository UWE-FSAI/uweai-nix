# modules/robotics/time-sync.nix
# One clock across the car. Cone detections are stamped on the Jetson and used on the InCarPC, so
# the two must agree on the time. The InCarPC serves time on the car's network and the Jetson
# follows it. The car has no internet, so the server keeps its own clock when nothing better is
# reachable, and the client steps straight to the server's time after boot rather than drifting
# towards it.
{ config, lib, ... }:
let
  cfg = config.ads.timeSync;
in
{
  options.ads.timeSync = {
    role = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "server"
          "client"
        ]
      );
      default = null;
      description = "server on the InCarPC, client on the Jetson; null leaves time as NixOS has it.";
    };

    server = lib.mkOption {
      type = lib.types.str;
      default = "10.10.0.10";
      description = "The client's time source: the InCarPC on the car's network.";
    };

    allow = lib.mkOption {
      type = lib.types.str;
      default = "10.10.0.0/24";
      description = "The network the server answers.";
    };
  };

  config = lib.mkIf (cfg.role != null) (
    lib.mkMerge [
      {
        services.chrony.enable = lib.mkDefault true;
        services.timesyncd.enable = lib.mkDefault false;
      }
      (lib.mkIf (cfg.role == "server") {
        services.chrony.extraConfig = ''
          allow ${cfg.allow}
          local stratum 10
        '';
        networking.firewall.allowedUDPPorts = [ 123 ];
      })
      (lib.mkIf (cfg.role == "client") {
        # The InCarPC first; the usual pool too, for when the Jetson is on a network with internet
        # (it has no battery-backed clock, so it otherwise starts in 1970 off the car).
        services.chrony.servers = lib.mkDefault ([ cfg.server ] ++ config.networking.timeServers);
        services.chrony.extraConfig = ''
          makestep 1 -1
        '';
      })
    ]
  );
}
