# devshells/simulation.nix
# The simulators in ~/sim-ws. Not an ads-ws department.
{ pkgs, py, ... }:
{
  ros =
    p: with p; [
      ros-gz
      xacro
      robot-state-publisher
      joint-state-publisher
      rviz2
      rqt-gui
      ackermann-msgs
      image-transport
      image-geometry
      std-srvs
      python-qt-binding
      angles
      # The UWE rqt GUIs (uwe_ipg_rqt, uwe_rqt, uwe_launcher) are rqt_gui_py plugins, and their
      # perspectives load these three.
      rqt-gui-py
      rqt-msg
      rqt-service-caller
      rqt-topic
      # slam_launch.py.
      slam-toolbox
      pointcloud-to-laserscan
    ];
  python = [
    py.pandas
    py.pillow
    # TrackGen and the VCU tools' vcu_ui.py.
    py.tkinter
    py.python-can
  ];
  packages = [
    pkgs.yaml-cpp
    pkgs.can-utils
  ];
}
