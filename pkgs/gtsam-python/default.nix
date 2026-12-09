# pkgs/gtsam-python/default.nix
# GTSAM's Python bindings (`import gtsam`), for graphslam_node. nix-ros-overlay packages only the
# C++ library, so this rebuilds the same GTSAM release with its Python wrapper switched on and
# installs the generated Python package.
#
# Call with a distribution's package set:
#   pkgs.rosPackages.jazzy.callPackage ./pkgs/gtsam-python { }
{
  gtsam,
  python3,
  python3Packages,
}:
python3Packages.toPythonModule (
  gtsam.overrideAttrs (old: {
    pname = "gtsam-python";
    cmakeFlags = (old.cmakeFlags or [ ]) ++ [
      "-DGTSAM_BUILD_PYTHON=ON"
      "-DGTSAM_PYTHON_VERSION=${python3.pythonVersion}"
      "-DGTSAM_BUILD_TESTS=OFF"
      "-DGTSAM_BUILD_EXAMPLES_ALWAYS=OFF"
      "-DGTSAM_BUILD_UNSTABLE=OFF"
    ];
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
      python3
      python3Packages.pyparsing
      python3Packages.pip
      python3Packages.setuptools
    ];
    propagatedBuildInputs = (old.propagatedBuildInputs or [ ]) ++ [ python3Packages.numpy ];
    # The release vendors pybind11 2.10, which neither current CMake nor current Python accepts;
    # build the wrapper against nixpkgs' pybind11 source instead.
    postPatch = (old.postPatch or "") + ''
      rm -rf wrap/pybind11
      cp -r ${python3Packages.pybind11.src} wrap/pybind11
      chmod -R u+w wrap/pybind11
    '';
    # The build leaves a ready Python package in python/; CMake's own python-install target
    # would run pip against the system.
    postInstall = (old.postInstall or "") + ''
      (cd python && ${python3.interpreter} -m pip install --no-deps --no-build-isolation \
        --no-index --prefix="$out" .)
          # pip copies the module from the build tree, so its RPATH still points there.
      for so in "$out"/lib/python*/site-packages/gtsam/*.so; do
        rpath=$(patchelf --print-rpath "$so" | tr : '\n' | grep -v '^/build' | paste -sd: -)
        patchelf --set-rpath "$out/lib''${rpath:+:$rpath}" "$so"
      done
    '';
  })
)
