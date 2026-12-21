# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Rust dev shell.
#
{ pkgs }:
pkgs.mkShell {
  name = "rust";

  packages = with pkgs; [
    rustc
    cargo
    rust-analyzer
    rustfmt
    clippy
    pkg-config
    openssl
    git
  ];

  shellHook = ''
    echo "rust shell ready"
  '';
}
