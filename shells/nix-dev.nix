# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Nix-dev shell. What this flake repo itself uses.
#
{ pkgs }:
pkgs.mkShell {
  name = "nix-dev";

  packages = with pkgs; [
    nil # Nix language server
    nixpkgs-fmt # formatter
    statix # linter
    deadnix # dead-code finder
    nix-tree # dependency explorer
    git
  ];

  shellHook = ''
    echo "nix-dev shell ready"
  '';
}
