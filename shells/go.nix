# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Go dev shell.
#
{ pkgs }:
pkgs.mkShell {
  name = "go";

  packages = with pkgs; [
    go
    gopls
    delve
    gotools
    golangci-lint
    git
  ];

  shellHook = ''
    echo "go shell ready"
  '';
}
