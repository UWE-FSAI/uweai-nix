# devshells/fhs/carmaker.nix
# IPG CarMaker, for sim-ws's uwe-ipg-sim: `nix develop github:UWE-FSAI/uweai-nix#carmaker`.
#
# CarMaker is proprietary and x86-only, and IPG supports it only on Ubuntu 22.04, so it runs in an
# FHS environment: a normal-looking /usr and /lib around the Nix packages it links with. Nothing of
# IPG's is in this repository or in Nix. Install CarMaker Office yourself from IPG's installer to
# /opt/ipg (the host's /opt is visible inside), with your own licence; the variables below are what
# uwe-ipg-sim's Makefiles read. Build the ROS side in `#simulation`, so both share one toolchain.
{ pkgs }:
(pkgs.buildFHSEnv {
  name = "carmaker";
  targetPkgs =
    p: with p; [
      gcc
      gnumake
      binutils
      tcl
      tk
      zlib
      ncurses
      openssl
      libxml2
      libGL
      libGLU
      libX11
      libXext
      libXrender
      libXft
      libxscrnsaver
      fontconfig
      freetype
      alsa-lib
      xterm
    ];
  profile = ''
    export IPGHOME=''${IPGHOME:-/opt/ipg}
    export CARMAKER_VER=''${CARMAKER_VER:-13.1.1}
    echo "CarMaker FHS shell: IPGHOME=$IPGHOME, CARMAKER_VER=$CARMAKER_VER"
  '';
  runScript = "bash";
}).env
