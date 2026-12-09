# checks/shellcheck.nix
# Lints scripts/*.sh. Shell scripts written inline in modules and packages use
# writeShellApplication, which lints them itself when they are built.
{ pkgs, src }:

pkgs.runCommand "check-shellcheck" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
  shellcheck ${src}/scripts/*.sh
  touch $out
''
