# lib/ros-launcher.nix
# The script a systemd unit runs to start a ROS 2 launch file from a colcon workspace built on the
# machine. The workspace is built inside a dev shell, so its packages need that shell's ROS and
# Python libraries, which the unit's own environment does not have: the script loads the saved
# dev-shell profile first, then sources the workspace's setup.bash.
#
# Save the profile when building the workspace:
#   nix develop github:UWE-FSAI/uweai-nix#adsdv --profile /var/lib/ads/dev-shell -c colcon build
# The profile is a store path, so it loads with no network.
#
# Short term only: once the car's packages are Nix derivations, units run them from the system
# closure and this goes.
{ pkgs, lib }:
{
  name,
  workspace,
  devShellProfile,
  package,
  launchFile,
  launchArgs ? [ ],
}:
pkgs.writeShellScript name ''
  set -eu
  ws=${lib.escapeShellArg workspace}
  if [ ! -f "$ws/install/setup.bash" ]; then
    echo "workspace is not built: $ws/install/setup.bash is missing" >&2
    exit 1
  fi
  profile=${lib.escapeShellArg devShellProfile}
  set +u
  if [ -e "$profile" ]; then
    eval "$(nix --extra-experimental-features 'nix-command flakes' print-dev-env "$profile")"
  else
    echo "no dev-shell profile at $profile; starting with the system's ROS only" >&2
  fi
  source "$ws/install/setup.bash"
  set -u
  exec ros2 launch ${lib.escapeShellArg package} ${lib.escapeShellArg launchFile} ${lib.escapeShellArgs launchArgs}
''
