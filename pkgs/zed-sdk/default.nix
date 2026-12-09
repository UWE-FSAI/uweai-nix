# pkgs/zed-sdk/default.nix
# Stereolabs' ZED SDK, for the ZED 2 and ZED 2i stereo cameras, unpacked from Stereolabs' own Linux
# installer and patched to find its libraries in Nix instead of in /usr/local/cuda.
#
# Two builds of the same SDK release, each matching what this flake already pins:
#
# - x86_64-linux: the Ubuntu 24.04 build for CUDA 12 and TensorRT 10, against nixpkgs'
#   cudaPackages (CUDA 12.9, TensorRT 10.16; both CUDA 12 and TensorRT 10 keep their sonames
#   across minor versions).
# - aarch64-linux: the Jetson build for JetPack 6.2 (L4T 36.5), against CUDA 12.6 and TensorRT 10.7
#   built for Orin (cudaCapabilities 8.7), the same L4T release jetpack-nixos puts on the Jetson.
#   Pass that cudaPackages in; modules/hardware/zed.nix and devshells/cuda/zed.nix do.
#
# The SDK is closed source and unfree, but downloads from Stereolabs without a login, so this is
# an ordinary fetch: nothing of Stereolabs' is in this repository, and nothing is in a binary cache.
#
# At runtime the SDK wants a writable install directory: it downloads each camera's calibration
# into settings/ and its AI models (neural depth, object detection) into resources/. The store is
# read-only, so $ZED_DIR points at a directory of symlinks to this package plus those two writable
# folders, /var/lib/zed on machines with ads.zed enabled. `zed-sdk-prefix <dir>` makes one anywhere.
#
# Updating: change `version` and the URLs, set each hash to "", and build on each platform; the
# error gives the new hash. The download.stereolabs.com links follow the latest patch release of a
# minor version, so a new 5.6.x would change the hash under us: the URLs here are the files those
# links redirect to (`curl -sIL <link> | grep -i location`).
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  autoAddDriverRunpath,
  makeWrapper,
  writeText,
  runtimeShell,
  zstd,
  cudaPackages,
  libusb1,
  libjpeg_turbo,
  libpng,
  zlib,
  lapack,
  blas,
  libarchive,
  v4l-utils,
  libGL,
  libGLU,
  libglvnd,
  freeglut,
  glew,
  libX11,
  libXext,
  libXrandr,
  libXi,
  libXinerama,
  libXcursor,
  fontconfig,
  freetype,
  libsForQt5,
  # ZED Explorer, ZED Depth Viewer, ZED Diagnostic and friends. They need a display, so the
  # headless Jetson goes without.
  withTools ? stdenv.hostPlatform.isx86_64,
}:
let
  version = "5.6.0";

  sources = {
    x86_64-linux = fetchurl {
      # The file https://download.stereolabs.com/zedsdk/5.6/cu12/ubuntu24 redirected to (via
      # .../zedsdk/5.6.0/cu12_trt10/ubuntu24) on 2026-12-02: CUDA 12.8, TensorRT 10.9.
      url = "https://stereolabs.sfo2.cdn.digitaloceanspaces.com/zedsdk/5.6/ZED_SDK_Ubuntu24_cuda12.8_tensorrt10.9_v${version}.zstd.run";
      name = "ZED_SDK_Ubuntu24_cuda12.8_tensorrt10.9_v${version}.zstd.run";
      hash = "sha256-UjPITHNb659Hj/b15PMWr6tUoSZWqyZyaEXs1bYQdRg=";
    };
    aarch64-linux = fetchurl {
      # The file https://download.stereolabs.com/zedsdk/5.6/l4t36.5/jetsons redirected to (via
      # .../zedsdk/5.6.0/l4t36.5/jetsons) on 2026-12-02.
      url = "https://stereolabs.sfo2.cdn.digitaloceanspaces.com/zedsdk/5.6/ZED_SDK_Tegra_L4T36.5_v${version}.zstd.run";
      name = "ZED_SDK_Tegra_L4T36.5_v${version}.zstd.run";
      hash = "sha256-z8qOh0yrYD/c+GbCPdew+IIbmGBYxUef067YF8oXrvA=";
    };
  };

  # Fills a directory with what $ZED_DIR needs: links to this package, plus writable settings/ and
  # resources/ that survive SDK updates. @out@ becomes the package's path.
  prefixScript = writeText "zed-sdk-prefix" ''
    #!${runtimeShell}
    set -eu
    dir="''${1:?usage: zed-sdk-prefix <dir>}"
    mkdir -p "$dir/settings" "$dir/resources"
    for f in @out@/*; do
      name=$(basename "$f")
      case "$name" in settings | resources) continue ;; esac
      ln -sfn "$f" "$dir/$name"
    done
  '';
in
stdenv.mkDerivation (finalAttrs: {
  pname = "zed-sdk";
  inherit version;

  src =
    sources.${stdenv.hostPlatform.system}
      or (throw "zed-sdk: no ZED SDK build for ${stdenv.hostPlatform.system}");

  nativeBuildInputs = [
    autoPatchelfHook
    autoAddDriverRunpath
    makeWrapper
    zstd
  ]
  ++ lib.optionals withTools [ libsForQt5.wrapQtAppsHook ];

  buildInputs = [
    stdenv.cc.cc.lib # libstdc++, libgomp
    libusb1
    libjpeg_turbo
    libpng
    zlib
    lapack
    blas
    libarchive
    v4l-utils
  ]
  ++ (with cudaPackages; [
    cuda_cudart
    cuda_nvrtc
    libcublas
    libcufft
    libcurand
    libcusolver
    libcusparse
    libnpp
    libnvjpeg
    tensorrt
  ])
  ++ lib.optionals withTools [
    libGL
    libGLU
    libglvnd
    freeglut
    glew
    libX11
    libXext
    libXrandr
    libXi
    libXinerama
    libXcursor
    fontconfig
    freetype
    # The tools are Qt 5 apps; Stereolabs' installer leaves Qt to apt.
    libsForQt5.qtbase
    libsForQt5.qtsvg
  ];

  # The NVIDIA driver's own libraries come from the running system (/run/opengl-driver/lib, which
  # autoAddDriverRunpath adds), as do L4T's multimedia and camera libraries on the Jetson.
  autoPatchelfIgnoreMissingDeps = [
    "libcuda.so.1"
    "libnvcuvid.so.1"
    "libnvidia-encode.so.1"
    "libnvidia-ml.so.1"
    "libnvbufsurface.so.1.0.0"
    "libnvbufsurftransform.so.1.0.0"
    "libnvv4l2.so"
    "libnvjpeg.so" # L4T's multimedia JPEG library, not CUDA's libnvjpeg.so.12
    "libnvargus_socketclient.so" # ZED X (GMSL) only
    "libnvosd.so"
    "libnvscibuf.so.1" # L4T NvSci, wanted by the bundled lib/pva/libcupva_host.so on the Jetson
  ];

  # A makeself archive: unpack it without running Stereolabs' install script, which wants root,
  # apt and /usr/local.
  unpackPhase = ''
    runHook preUnpack
    cp "$src" installer.run
    chmod +x installer.run
    sh ./installer.run --noexec --nox11 --target unpacked
    # Some releases nest the SDK in a further archive.
    find unpacked -maxdepth 2 -name '*.tar*' -exec tar -xf {} -C unpacked \;
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;
  # The tools' wrappers in bin/ take qtWrapperArgs directly (installPhase), so the hook need not
  # wrap anything itself.
  dontWrapQtApps = true;

  installPhase = ''
    runHook preInstall

    lib=$(find unpacked -name 'libsl_zed.so*' -print -quit)
    if [ -z "$lib" ]; then
      echo "zed-sdk: libsl_zed.so not found in the installer; its layout:" >&2
      find unpacked -maxdepth 3 >&2
      exit 1
    fi
    root=$(dirname "$(dirname "$lib")")

    mkdir -p $out
    for d in include lib firmware doc; do
      if [ -d "$root/$d" ]; then cp -r "$root/$d" $out/; fi
    done
    ${lib.optionalString withTools ''
      if [ -d "$root/tools" ]; then cp -r "$root/tools" $out/; fi
    ''}
    cp "$root"/zed-config*.cmake $out/ 2>/dev/null || true
    # Empty in the store: the SDK writes to $ZED_DIR's, never these.
    mkdir -p $out/settings $out/resources

    rules=$(find unpacked -name '*slabs*.rules' -print -quit)
    if [ -n "$rules" ]; then
      install -Dm644 "$rules" $out/lib/udev/rules.d/99-slabs.rules
    fi

    # The CMake config may assume the default install path.
    for f in $out/zed-config*.cmake; do
      [ -e "$f" ] || continue
      substituteInPlace "$f" --replace-quiet /usr/local/zed "\''${CMAKE_CURRENT_LIST_DIR}"
    done

    mkdir -p $out/bin
    ${lib.optionalString withTools ''
      if [ -d $out/tools ]; then
        for t in $out/tools/*; do
          [ -f "$t" ] && [ -x "$t" ] || continue
          makeWrapper "$t" "$out/bin/$(basename "$t")" --set-default ZED_DIR /var/lib/zed \
            "''${qtWrapperArgs[@]}"
        done
      fi
    ''}

    runHook postInstall
  '';

  postFixup = ''
    substitute ${prefixScript} $out/bin/zed-sdk-prefix --subst-var out
    chmod +x $out/bin/zed-sdk-prefix
  '';

  passthru = {
    inherit cudaPackages;
    # The ZED_DIR to use when nothing else sets one.
    defaultZedDir = "/var/lib/zed";
  };

  meta = {
    description = "Stereolabs ZED SDK for the ZED 2, ZED 2i and other ZED stereo cameras";
    homepage = "https://www.stereolabs.com/developers/release";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
  };
})
