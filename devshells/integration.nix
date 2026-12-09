# devshells/integration.nix
# The integration department: the car's description, launch files and the CAN bridge.
{
  pkgs,
  py,
  eufsMsgs,
}:
{
  ros =
    p: with p; [
      xacro
      robot-state-publisher
      joint-state-publisher
      rviz2
      rqt-gui
      pluginlib
      (eufsMsgs p)
    ];
  python = [ py.python-can ];
  linuxPython = [ py.cantools ];
  packages = [ pkgs.can-utils ];
}
