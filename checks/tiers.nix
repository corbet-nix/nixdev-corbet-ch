# SPDX-License-Identifier: MIT OR Apache-2.0
# Proves the tier catalogue is a true partition of the tool catalogue, and that selecting a tier
# resolves to exactly its tools, merged without duplicates with a host's own selections.
#
# A tool that is in no tier would be unreachable by tier; a tool in two would install twice and
# count twice (two Python interpreters is an assertion failure). Both are caught here rather than
# on a host. The failures are `throw`s at evaluation time, so a broken catalogue fails the build of
# this check before it reaches any machine.
{ pkgs, lib }:
let
  tools = import ../lib/tools.nix { };
  catalogue = import ../lib/tiers.nix;

  # All (group, key) pairs of the tool catalogue and all those a tier names.
  toolPairs = lib.concatMap (g: map (k: "${g}.${k}") (lib.attrNames tools.${g})) (
    lib.attrNames tools
  );
  tierPairs = lib.concatMap (
    t: lib.concatMap (g: map (k: "${g}.${k}") catalogue.tiers.${t}.${g}) (lib.attrNames catalogue.tiers.${t})
  ) (lib.attrNames catalogue.tiers);
  floorPairs = lib.concatMap (g: map (k: "${g}.${k}") catalogue.floors.${g}) (lib.attrNames catalogue.floors);
  claimed = tierPairs ++ floorPairs;

  count = x: lib.length (lib.filter (y: y == x) claimed);
  unclaimed = lib.filter (p: count p == 0) toolPairs;
  doubled = lib.filter (p: count p > 1) toolPairs;
  unknown = lib.filter (p: !(lib.elem p toolPairs)) claimed;

  evalWith =
    cfg:
    (lib.evalModules {
      modules = [
        ../modules/nixdev.nix
        { nixdev = cfg; }
      ];
    }).config.nixdev;

  # `python` named both through the tier and directly must still be ONE interpreter.
  merged = evalWith {
    tiers = [ "toolchains" ];
    python = [ "python" ];
    rust = [ "stable-toolchain" ];
  };
  interpreters = lib.filter (t: t.pythonInterpreter or false) merged.want;
  toolchainsOnly = (evalWith { tiers = [ "toolchains" ]; }).archPackages;

  failures =
    lib.optional (unclaimed != [ ]) "in no tier: ${toString unclaimed}"
    ++ lib.optional (doubled != [ ]) "in more than one tier: ${toString doubled}"
    ++ lib.optional (unknown != [ ]) "named by a tier but not catalogued: ${toString unknown}"
    ++ lib.optional (lib.length interpreters != 1) "tier + direct python resolved ${toString (lib.length interpreters)} interpreters"
    ++ lib.optional (
      lib.length merged.archPackages != lib.length (lib.unique merged.archPackages)
    ) "duplicate archPackages"
    ++ lib.optional (!(lib.elem "rust" merged.archPackages)) "host-chosen rust floor missing"
    ++ lib.optional (lib.elem "rust" toolchainsOnly || lib.elem "rustup" toolchainsOnly) "a tier made the rust floor choice";
in
if failures == [ ] then
  pkgs.runCommand "nixdev-tiers" { } "touch $out"
else
  throw "nixdev tiers: ${lib.concatStringsSep "; " failures}"
