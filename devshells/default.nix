# devshells/default.nix
# Every development shell, keyed by the name used with
#
#   nix develop github:UWE-FSAI/uweai-nix#perception
#
# Each department is one file here, named after its shell, saying what that department's packages
# import (taken from their package.xml files and Python imports in the UWE-FSAI workspace), so
# adding a department is adding its file. The shells that are not a department (default, humble,
# lyrical, tools, ros, and in subdirectories carmaker and zed) are below.
#
# On Linux each carries the same pinned ROS 2 as every machine, plus what that department's
# packages import. On macOS, ROS through Nix is only partly supported upstream, so department
# shells there carry the department's non-ROS tools (Python libraries, linters), and `#ros` is
# offered as an experiment. For full ROS on a Mac, use the vm-aarch64 build.
{
  system,
  nixpkgs,
  nix-ros-overlay,
}:
let
  pkgs = import nixpkgs {
    inherit system;
    overlays = [ nix-ros-overlay.overlays.default ];
    config.allowUnfree = true;
  };
  inherit (pkgs) lib;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  py = pkgs.python3Packages;

  tools = with pkgs; [
    git
    cmake
    gnumake
    pkg-config
    ruff
    clang-tools
    nixfmt
  ];

  # What every department's ROS packages build against.
  rosCommon =
    p: with p; [
      ros-base
      ament-cmake
      ament-cmake-core
      ament-cmake-python
      python-cmake-module
      rosidl-default-generators
      launch-ros
      ament-copyright
      ament-flake8
      ament-pep257
      ament-lint-auto
      ament-lint-common
      tf2-ros
      tf2-geometry-msgs
      visualization-msgs
      nav-msgs
    ];
  # Temporary, until the move away from the EUFS simulator is done: the workspace still imports
  # eufs_msgs, which nothing else packages.
  eufsMsgs = p: p.callPackage ../pkgs/eufs-msgs { };

  pythonCommon = [
    py.numpy
    py.scipy
    py.matplotlib
    py.pyyaml
    py.pytest
    py.ipython
  ];

  # One file per department, named after its shell.
  departments =
    lib.mapAttrs'
      (
        file: _:
        lib.nameValuePair (lib.removeSuffix ".nix" file) (import ./${file} { inherit pkgs py eufsMsgs; })
      )
      (
        lib.filterAttrs (
          name: type: type == "regular" && lib.hasSuffix ".nix" name && name != "default.nix"
        ) (builtins.readDir ./.)
      );

  rosShell =
    {
      name,
      distro ? "jazzy",
      dept ? {
        ros = _: [ ];
        python = [ ];
        packages = [ ];
      },
    }:
    let
      p = pkgs.rosPackages.${distro};
    in
    pkgs.mkShell {
      name = "ads-${name}";
      packages =
        tools
        ++ dept.packages
        ++ [
          pkgs.colcon
          p.vcstool
          (p.buildEnv {
            paths = rosCommon p ++ dept.ros p ++ pythonCommon ++ dept.python ++ dept.linuxPython or [ ];
          })
        ];
      shellHook = ''
        export ROS_AUTOMATIC_DISCOVERY_RANGE=''${ROS_AUTOMATIC_DISCOVERY_RANGE:-LOCALHOST}
        echo "uweai-nix ${name} shell: ROS 2 ${distro}. Build with: colcon build --symlink-install"
      ''
      + dept.shellHook or "";
    };

  pythonShell =
    {
      name,
      dept ? {
        python = [ ];
        packages = [ ];
      },
    }:
    pkgs.mkShell {
      name = "ads-${name}";
      packages =
        tools ++ dept.packages ++ [ (pkgs.python3.withPackages (_: pythonCommon ++ dept.python)) ];
      shellHook = ''
        echo "uweai-nix ${name} shell (no ROS on this system; use the vm-aarch64 build for ROS)."
      '';
    };

  # Packages that do not build on macOS are dropped there rather than breaking the whole shell.
  # `linuxPython` lists ones whose dependencies fail on macOS even though they themselves claim to
  # support it.
  forDarwin =
    dept:
    dept
    // {
      python = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) dept.python;
      packages = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) dept.packages;
    };
in
if isDarwin then
  lib.mapAttrs (
    name: dept:
    pythonShell {
      inherit name;
      dept = forDarwin dept;
    }
  ) departments
  // {
    default = pythonShell { name = "tools"; };
    tools = pythonShell { name = "tools"; };
    ros = rosShell { name = "ros"; };
  }
else
  lib.mapAttrs (name: dept: rosShell { inherit name dept; }) departments
  // {
    default = rosShell { name = "default"; };
    humble = rosShell {
      name = "humble";
      distro = "humble";
    };
    lyrical = rosShell {
      name = "lyrical";
      distro = "lyrical";
    };
    tools = pythonShell { name = "tools"; };
  }
  # Opt-in, for whoever has IPG's installer and a licence (devshells/fhs/carmaker.nix).
  // lib.optionalAttrs (system == "x86_64-linux") {
    carmaker = import ./fhs/carmaker.nix { inherit pkgs; };
  }
  # The perception shell plus the ZED SDK and CUDA, for NVIDIA machines and the Jetson
  # (devshells/cuda/zed.nix).
  // {
    zed = rosShell {
      name = "zed";
      dept = import ./cuda/zed.nix {
        inherit pkgs;
        inherit (departments) perception;
      };
    };
  }
