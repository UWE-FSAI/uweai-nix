# hosts/vm-aarch64/default.nix
# A VM on an Apple Silicon Mac (UTM), or any ARM64 host.
{ lib, ... }:
{
  imports = [ ../../modules/profiles/vm.nix ];
  networking.hostName = lib.mkDefault "vm-aarch64";
}
