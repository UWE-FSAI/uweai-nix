# hosts/vm-x86/default.nix
# A VM on an x86 Windows, Linux or Intel Mac machine.
{ lib, ... }:
{
  imports = [ ../../modules/profiles/vm.nix ];
  networking.hostName = lib.mkDefault "vm-x86";
}
