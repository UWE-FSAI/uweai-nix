# devshells/cuda/zed.nix
# `nix develop github:UWE-FSAI/uweai-nix#zed`: the perception shell plus the ZED SDK and CUDA, for
# building and running ads-ws's zed2_ros_wrapper. Linux only. A separate shell so the perception
# shell stays small for anyone without an NVIDIA GPU: this one downloads CUDA, TensorRT and the SDK,
# several GB. On the Jetson it is the SDK's JetPack 6 build, and the shell the car's workspace is
# built in (modules/robotics/perception.nix).
#
# The SDK needs a writable $ZED_DIR (pkgs/zed-sdk). Machines with ads.zed (on with ads.cuda and on
# the Jetson) have /var/lib/zed; anywhere else the shell makes one in ~/.local/share/zed.
{
  pkgs,
  perception,
}:
let
  zedSdk = import ../../lib/zed-sdk.nix pkgs;
  # nvcc, headers and libraries in one prefix, for CMake's find_package(CUDAToolkit).
  cudaToolkit = zedSdk.cudaPackages.cudatoolkit;
in
perception
// {
  ros =
    p:
    perception.ros p
    ++ (with p; [
      # What zed_components, zed_wrapper and their launch files use.
      zed-msgs
      zed-description
      robot-localization
      robot-state-publisher
      nmea-msgs
      geographic-msgs
      diagnostic-msgs
      diagnostic-updater
      stereo-msgs
      shape-msgs
      std-srvs
      rclcpp-components
      image-transport-plugins
      zstd-image-transport
      point-cloud-transport
      backward-ros
      xacro
    ]);
  packages = perception.packages ++ [
    zedSdk
    cudaToolkit
    pkgs.nlohmann_json
    pkgs.libusb1
  ];
  shellHook = ''
    export CUDAToolkit_ROOT=${cudaToolkit}
    export CUDA_PATH=${cudaToolkit}
    # CMake finds the SDK through $ZED_DIR below, outside the store, and links libsl_zed.so by that
    # path, so Nix's linker wrapper adds no rpath for it: give it the store's own lib directory.
    export NIX_LDFLAGS="''${NIX_LDFLAGS:-} -rpath ${zedSdk}/lib"
    if [ -z "''${ZED_DIR:-}" ]; then
      if [ -e /var/lib/zed/lib ]; then
        export ZED_DIR=/var/lib/zed
      else
        export ZED_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/zed"
        zed-sdk-prefix "$ZED_DIR"
      fi
    fi
    echo "ZED SDK ${zedSdk.version}, CUDA ${zedSdk.cudaPackages.cudaMajorMinorVersion}; ZED_DIR=$ZED_DIR"
  '';
}
