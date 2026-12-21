# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Python + ML dev shell.
#
# Nix provides system libs (compilers, linkers, libstdc++, zlib, openssl, CUDA
# runtime if needed); uv manages the Python layer (binary wheels, CUDA-specific
# torch builds, locked versions). This pragmatic split avoids fighting
# Python-on-Nix for AI/ML work while still getting reproducible system deps.
#
{ pkgs }:
pkgs.mkShell {
  name = "python-ml";

  packages = with pkgs; [
    python312
    uv
    pkg-config
    stdenv.cc.cc.lib # libstdc++ for binary wheels
    zlib
    openssl
    git
  ];

  shellHook = ''
    export LD_LIBRARY_PATH="${pkgs.stdenv.cc.cc.lib}/lib:${pkgs.zlib}/lib:''${LD_LIBRARY_PATH:-}"
    echo "python-ml shell — uv manages Python deps, nix provides system libs"
  '';
}
