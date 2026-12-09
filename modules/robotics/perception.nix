# modules/robotics/perception.nix
# The Jetson's half of the car: perception, started at boot with nobody at the keyboard. Two
# separate stacks:
#
# - The GPU work (ZED 2i and cone_detector) in UWE-FSAI's own container image, built from ads-ws
#   src/Perception/docker on an L4T r36 base. The ZED SDK and NVIDIA's JetPack torch only ship
#   for Ubuntu, and L4T r36 is Ubuntu 22.04, so the container runs ROS 2 Humble while the host
#   runs Jazzy. Only detections leave it, over the host network.
# - The Hesai Pandar40P driver, natively under Jazzy from the colcon workspace on the Jetson,
#   like the car's own stack. Raw point clouds stay on the Jetson.
#
# Which Hesai driver version, and whether it is vendored in ads-ws or packaged here, is still
# open; this only starts whatever the workspace holds.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.ads.perception;
  rosEnv = {
    ROS_DOMAIN_ID = "0";
    # environment.variables never reaches a systemd unit.
    ROS_AUTOMATIC_DISCOVERY_RANGE = if config.ads.ros.localhostOnly then "LOCALHOST" else "SUBNET";
  };
in
{
  options.ads.perception = {
    enable = lib.mkEnableOption "the Jetson's perception stack (camera container and lidar driver)";

    user = lib.mkOption {
      type = lib.types.str;
      default = "adsdv";
      description = "Service account the lidar driver runs as, the same one the car's stack uses.";
    };

    workspace = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/ads/ads-ws";
      description = "Built colcon workspace on the Jetson's drive.";
    };

    devShellProfile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/ads/dev-shell";
      description = ''
        Saved profile of the dev shell the workspace was built in (devshells/perception.nix):
        `nix develop github:UWE-FSAI/uweai-nix#perception --profile /var/lib/ads/dev-shell`.
      '';
    };

    camera = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run the ZED and cone detection container.";
      };
      image = lib.mkOption {
        type = lib.types.str;
        default = "uwe-fsai/perception:latest";
        description = ''
          The perception image, built on the Jetson from ads-ws:
          `docker build -t uwe-fsai/perception:latest src/Perception/docker`. It is never pulled,
          so the car starts with no network.
        '';
      };
      zedDataDir = lib.mkOption {
        type = lib.types.str;
        default = "/var/lib/ads/zed";
        description = ''
          Kept across restarts and image rebuilds: the ZED's calibration (settings/) and its AI
          models (resources/), so the camera works offline once they are there.
        '';
      };
      cmd = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Command to run in the container; empty uses the image's own.";
      };
    };

    lidar = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run the Hesai Pandar40P driver from the workspace.";
      };
      package = lib.mkOption {
        type = lib.types.str;
        default = "hesai_ros_driver";
      };
      launchFile = lib.mkOption {
        type = lib.types.str;
        default = "start.py";
      };
      launchArgs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        users.users.${cfg.user} = {
          isSystemUser = true;
          group = cfg.user;
          home = "/var/lib/ads";
        };
        users.groups.${cfg.user} = { };
        users.users.${config.ads.user.name}.extraGroups = lib.mkIf config.ads.user.enable [ cfg.user ];

        # Group-writable, so leads in the service account's group can deploy the workspace.
        systemd.tmpfiles.rules = [
          "d /var/lib/ads 2775 ${cfg.user} ${cfg.user} -"
          "d ${cfg.camera.zedDataDir} 0775 root root -"
          "d ${cfg.camera.zedDataDir}/resources 0775 root root -"
          "d ${cfg.camera.zedDataDir}/settings 0775 root root -"
        ];

        services.journald.settings.Journal = {
          Storage = lib.mkDefault "persistent";
          SystemMaxUse = lib.mkDefault "2G";
        };
      }

      (lib.mkIf cfg.camera.enable {
        virtualisation.docker.enable = lib.mkDefault true;
        virtualisation.oci-containers.backend = lib.mkDefault "docker";
        virtualisation.oci-containers.containers.perception = {
          inherit (cfg.camera) image cmd;
          pull = "never";
          # Humble ignores Jazzy's discovery-range variable, so the container is opened up the
          # old way. Same domain and the default RMW (Fast DDS) on both sides.
          environment = {
            ROS_DOMAIN_ID = "0";
            ROS_LOCALHOST_ONLY = "0";
            RMW_IMPLEMENTATION = "rmw_fastrtps_cpp";
          };
          volumes = [
            "${cfg.camera.zedDataDir}/resources:/usr/local/zed/resources"
            "${cfg.camera.zedDataDir}/settings:/usr/local/zed/settings"
            "/dev/bus/usb:/dev/bus/usb"
          ];
          extraOptions = [
            "--device=nvidia.com/gpu=all"
            "--network=host"
            "--ipc=host"
            # The ZED on USB (major 189), including after it is unplugged and plugged back in.
            "--device-cgroup-rule=c 189:* rmw"
          ];
        };
      })

      (lib.mkIf cfg.lidar.enable {
        systemd.services.ads-lidar = {
          description = "Hesai Pandar40P driver";
          wantedBy = [ "multi-user.target" ];
          after = [
            "network-online.target"
            "systemd-tmpfiles-setup.service"
          ];
          wants = [ "network-online.target" ];
          path = [ "/run/current-system/sw" ];
          environment = rosEnv;
          serviceConfig = {
            Type = "simple";
            ExecStart = import ../../lib/ros-launcher.nix { inherit pkgs lib; } {
              name = "ads-lidar";
              inherit (cfg) workspace devShellProfile;
              inherit (cfg.lidar) package launchFile launchArgs;
            };
            User = cfg.user;
            WorkingDirectory = "/var/lib/ads";
            Restart = "on-failure";
            RestartSec = 5;
          };
        };
      })
    ]
  );
}
