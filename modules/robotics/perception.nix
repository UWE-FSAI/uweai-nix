# modules/robotics/perception.nix
# The Jetson's half of the car: perception, started at boot with nobody at the keyboard. Both
# sensors run natively under Jazzy from the colcon workspace on the Jetson, like the car's own
# stack, built in the `#zed` dev shell (devshells/cuda/zed.nix):
#
# - The ZED 2i, through ads-ws's zed2_ros_wrapper and the ZED SDK's JetPack 6 build
#   (modules/hardware/zed.nix), with the GPU.
# - The Hesai Pandar40P driver. Raw point clouds stay on the Jetson.
#
# Which Hesai driver version, and whether it is vendored in ads-ws or packaged here, is still
# open; this only starts whatever the workspace holds.
#
# GPU code that needs NVIDIA's Ubuntu-only JetPack libraries (cone_detector's CUDA torch) can still
# run in a container (`container`), off by default.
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
        Saved profile of the dev shell the workspace was built in (devshells/cuda/zed.nix, the
        perception shell plus the ZED SDK and CUDA):
        `nix develop github:UWE-FSAI/uweai-nix#zed --profile /var/lib/ads/dev-shell`.
      '';
    };

    camera = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run the ZED camera's ROS wrapper from the workspace.";
      };
      package = lib.mkOption {
        type = lib.types.str;
        default = "zed_wrapper";
      };
      launchFile = lib.mkOption {
        type = lib.types.str;
        default = "zed_camera.launch.py";
      };
      launchArgs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "camera_model:=zed2i" ];
      };
    };

    container = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Run a container with the GPU, for code that needs NVIDIA's Ubuntu-only JetPack libraries.
          It shares the host's network and IPC, so it talks ROS with the native nodes.
        '';
      };
      image = lib.mkOption {
        type = lib.types.str;
        default = "uwe-fsai/perception:latest";
        description = "Built on the Jetson and never pulled, so the car starts with no network.";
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
        ];

        services.journald.settings.Journal = {
          Storage = lib.mkDefault "persistent";
          SystemMaxUse = lib.mkDefault "2G";
        };
      }

      (lib.mkIf cfg.camera.enable {
        ads.zed.enable = lib.mkDefault true;
        # The camera's video device and the ZED SDK's downloads (/var/lib/zed) are the video
        # group's.
        users.users.${cfg.user}.extraGroups = [ "video" ];
        systemd.services.ads-zed = {
          description = "ZED 2i camera";
          wantedBy = [ "multi-user.target" ];
          after = [
            "systemd-tmpfiles-setup.service"
            "systemd-udev-settle.service"
          ];
          path = [ "/run/current-system/sw" ];
          environment = rosEnv // {
            ZED_DIR = config.ads.zed.dataDir;
          };
          serviceConfig = {
            Type = "simple";
            ExecStart = import ../../lib/ros-launcher.nix { inherit pkgs lib; } {
              name = "ads-zed";
              inherit (cfg) workspace devShellProfile;
              inherit (cfg.camera) package launchFile launchArgs;
            };
            User = cfg.user;
            WorkingDirectory = "/var/lib/ads";
            # The camera can take a few seconds to show up after boot or a replug.
            Restart = "on-failure";
            RestartSec = 5;
          };
        };
      })

      (lib.mkIf cfg.container.enable {
        virtualisation.docker.enable = lib.mkDefault true;
        virtualisation.oci-containers.backend = lib.mkDefault "docker";
        virtualisation.oci-containers.containers.perception = {
          inherit (cfg.container) image cmd;
          pull = "never";
          # Humble ignores Jazzy's discovery-range variable, so the container is opened up the
          # old way. Same domain and the default RMW (Fast DDS) on both sides.
          environment = {
            ROS_DOMAIN_ID = "0";
            ROS_LOCALHOST_ONLY = "0";
            RMW_IMPLEMENTATION = "rmw_fastrtps_cpp";
          };
          extraOptions = [
            "--device=nvidia.com/gpu=all"
            "--network=host"
            "--ipc=host"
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
