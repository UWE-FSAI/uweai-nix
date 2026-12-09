# devshells/adsdv.nix
# Everything the car runs, on the InCarPC: the integration stack (can_node, mission_handler, launch
# files, the car description), the planners and controllers, and RC mode (joy with
# adsdv_controller_driver). The car's workspace is built in this shell, and adsdv.service loads it
# (modules/robotics/vehicle.nix), so a package the car imports goes here.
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
      ackermann-msgs
      joy
      (eufsMsgs p)
    ];
  python = [
    py.numpy
    py.scipy
    py.simple-pid
    py.python-can
  ];
  linuxPython = [ py.cantools ];
  packages = [ pkgs.can-utils ];
}
