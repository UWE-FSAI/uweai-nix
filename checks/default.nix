# checks/default.nix
# What `nix flake check` builds, one file per check. Evaluating every machine, image and dev shell
# is scripts/check.sh, which also builds these.
{ self, pkgs }:

let
  src = self;

  checks = {
    formatting = import ./formatting.nix { inherit pkgs src; };
    shellcheck = import ./shellcheck.nix { inherit pkgs src; };
  };
in
checks
// {
  # Every check at once: `nix build .#checks.x86_64-linux.all`.
  all = pkgs.linkFarm "all-checks" checks;
}
