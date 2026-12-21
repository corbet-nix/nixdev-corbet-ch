# SPDX-License-Identifier: MIT OR Apache-2.0
#
# Node / TypeScript dev shell.
#
{ pkgs }:
pkgs.mkShell {
  name = "node";

  packages = with pkgs; [
    nodejs_22
    pnpm
    # nixpkgs 26.11 removed the `nodePackages` set; these are top-level now.
    typescript
    typescript-language-server
    git
  ];

  shellHook = ''
    echo "node shell ready"
  '';
}
