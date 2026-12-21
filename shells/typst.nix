# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Typst dev shell.
#
{ pkgs }:
pkgs.mkShell {
  name = "typst";

  packages = with pkgs; [
    typst
    typstyle # formatter
    git
  ];

  shellHook = ''
    echo "typst shell ready"
  '';
}
