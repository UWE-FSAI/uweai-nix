# devshells/perception.nix
# The perception department: cone detection from the cameras and lidar.
{ pkgs, py, ... }:
{
  ros =
    p: with p; [
      cv-bridge
      image-transport
      vision-msgs
      # The lidar side: the Hesai driver's ROS dependencies and point cloud handling.
      pcl-conversions
      pcl-ros
      sensor-msgs-py
    ];
  python = [
    py.torch
    py.torchvision
    py.ultralytics
    py.opencv4
    py.pandas
    py.pillow
    py.tqdm
    py.pycocotools
  ];
  # What HesaiLidar_ROS_2.0 builds against.
  packages = [
    pkgs.boost
    pkgs.yaml-cpp
    pkgs.openssl
  ];
}
