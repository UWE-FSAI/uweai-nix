# checks/formatting.nix
# Fails if any .nix file differs from what nixfmt would write. Run `nix fmt` to fix it.
# templates/installed/flake.nix is left out: it is not Nix until ads-install replaces its @HOST@.
{ pkgs, src }:

pkgs.runCommand "check-formatting" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
  cd ${src}
  find . -name '*.nix' ! -path ./templates/installed/flake.nix -print0 | xargs -0 nixfmt --check
  touch $out
''
