# devshells/vehicle-development.nix
# Vehicle hardware and control systems: motion_controller, autonomous_demo and
# static_inspection_a, which talk to the VCU over /AI2VCU and /VCU2AI.
{
  pkgs,
  py,
  eufsMsgs,
}:
{
  ros =
    p: with p; [
      rviz2
      robot-state-publisher
      ackermann-msgs
      (eufsMsgs p)
    ];
  python = [
    py.simple-pid
    py.python-can
  ];
  linuxPython = [ py.cantools ];
  packages = [ pkgs.can-utils ];
}
