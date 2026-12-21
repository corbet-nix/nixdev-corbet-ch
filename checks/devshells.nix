# SPDX-License-Identifier: MIT OR Apache-2.0
# Proves every project shell evaluates against the pinned nixpkgs and carries its declared
# name. Evaluating a shell forces its package attribute paths, so a renamed or removed
# nixpkgs attribute (for example a renamed node package) fails here rather than when a
# developer first enters the shell. The `python-ml` shell is also checked for the system
# library path its hook exports. Failures are throws at evaluation time.
{ pkgs, lib }:
let
  callShell = name: import (../shells + "/${name}.nix") { inherit pkgs; };
  names = [
    "rust"
    "go"
    "node"
    "typst"
    "python-ml"
    "nix-dev"
  ];
  shells = lib.genAttrs names callShell;

  nameFailures = lib.concatMap (
    name:
    lib.optional (!(shells.${name} ? name)) "${name}: missing name attribute"
    ++ lib.optional (
      shells.${name} ? name && shells.${name}.name != name
    ) "${name}: name is ${shells.${name}.name or "?"}"
    ++ lib.optional (
      !(builtins.tryEval shells.${name}.drvPath).success
    ) "${name}: drvPath does not evaluate"
  ) names;

  pythonMlHook = shells.python-ml.shellHook or "";
  failures =
    nameFailures
    ++ lib.optional (
      !(lib.hasInfix "LD_LIBRARY_PATH" pythonMlHook)
    ) "python-ml: shellHook does not export LD_LIBRARY_PATH";
in
if failures == [ ] then
  pkgs.runCommand "nixdev-devshells" { } "touch $out"
else
  throw "nixdev devshells: ${lib.concatStringsSep "; " failures}"
