# devshells/slam.nix
# SLAM, plus path planning and route optimisation (path_planner, global_planner,
# acceleration_planner).
{
  pkgs,
  py,
  eufsMsgs,
}:
{
  # GTSAM with its Python bindings, which graphslam_node imports (pkgs/gtsam-python).
  ros =
    p: with p; [
      rviz2
      (p.callPackage ../pkgs/gtsam-python { })
      robot-state-publisher
      ackermann-msgs
      (eufsMsgs p)
    ];
  python = [ py.pandas ];
  packages = [ pkgs.eigen ];
}
