# lib/zed-sdk.nix
# The ZED SDK (pkgs/zed-sdk) for a package set, against the right CUDA: nixpkgs' default CUDA 12 on
# x86, and on aarch64 (the Jetson Orin) CUDA 12.6 built for Orin, the CUDA JetPack 6 ships. That
# needs cudaCapabilities 8.7, which the Jetson's own package set leaves unset (with
# configureCuda off, hosts/jetson/hardware-configuration.nix), so it gets a nixpkgs of its own,
# used only for the SDK and its CUDA libraries.
# Shared by modules/hardware/zed.nix and devshells/cuda/zed.nix.
pkgs:
let
  cudaPackages =
    if pkgs.stdenv.hostPlatform.isAarch64 then
      (import pkgs.path {
        inherit (pkgs.stdenv.hostPlatform) system;
        config = {
          allowUnfree = true;
          cudaCapabilities = [ "8.7" ];
          # The newest TensorRT NVIDIA ships for JetPack 6, which nixpkgs marks insecure for its
          # known CVEs. The Jetson's JetPack 6.2 has an older TensorRT still.
          permittedInsecurePackages = [ "cuda12.6-tensorrt-10.7.0.23" ];
        };
      }).cudaPackages_12_6
    else
      pkgs.cudaPackages;
in
pkgs.callPackage ../pkgs/zed-sdk { inherit cudaPackages; }
