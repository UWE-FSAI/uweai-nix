# hosts/jetson/hardware-configuration.nix
# The Jetson Orin Nano Super dev kit's JetPack 6 hardware support, shared by
# the Jetson build and its installer stick. jetpack-nixos comes from this
# flake's inputs, through the `uweaiNix` argument lib/default.nix passes.
{ lib, uweaiNix, ... }:
{
  imports = [ uweaiNix.inputs.jetpack-nixos.nixosModules.default ];

  hardware.nvidia-jetpack = {
    enable = true;
    som = "orin-nano";
    carrierBoard = "devkit";
    super = lib.mkDefault true;
    majorVersion = lib.mkDefault "6";
  };
  # Needed for CUDA and containers as well as for a display.
  hardware.graphics.enable = lib.mkDefault true;
  nixpkgs.config.allowUnfree = lib.mkDefault true;
  # Not every package rebuilt with CUDA (cudaSupport), which would turn the
  # whole system from cached downloads into days of compiling on the Jetson.
  # CUDA and TensorRT are still there for the code that uses them, through
  # pkgs.nvidia-jetpack's cudaPackages and the GPU in containers.
  hardware.nvidia-jetpack.configureCuda = lib.mkDefault false;
}
