# SPDX-License-Identifier: MIT OR Apache-2.0
# Proves both backends offline against the flake's pinned nixpkgs: every catalogue entry resolves
# and evaluates, the NixOS backend builds a working Python environment for host-level libraries,
# refuses libraries without an interpreter, warns about tools with no nixpkgs equivalent, and
# joins the stable Rust toolchain and desktop-entry correction; the Arch backend publishes the
# correct pacman and AUR lists.
#
# This check supersedes the retired experiments/validate-nixpkgs-names.nix and
# experiments/validate-python-environment.nix, which were manual nix-instantiate/nix-build
# recipes against an unpinned nixpkgs lookup and are now proven here against the pinned nixpkgs in CI.
{
  nixpkgs,
  system,
  pkgs,
  lib,
}:
let
  pkgsUnfree = import nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };

  tools = import ../lib/tools.nix { };
  entries = lib.concatMap (g: lib.mapAttrsToList (_: t: t // { __label = g; }) tools.${g}) (
    lib.attrNames tools
  );
  wantedEntries = lib.filter (t: t.nixpkgs != null) entries;

  missing = lib.map (t: t.nixpkgs) (
    lib.filter (t: !(lib.hasAttrByPath (lib.splitString "." t.nixpkgs) pkgsUnfree)) wantedEntries
  );

  broken = lib.map (t: t.nixpkgs) (
    lib.filter (
      t:
      !(builtins.tryEval (
        if t ? nixpkgsOverride then
          (t.nixpkgsOverride pkgsUnfree).name
        else
          (lib.getAttrFromPath (lib.splitString "." t.nixpkgs) pkgsUnfree).name
      )).success
    ) wantedEntries
  );

  evalNixos =
    cfg:
    nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        ../modules/nixos.nix
        {
          system.stateVersion = "26.11";
          nixdev = cfg;
        }
      ];
    };

  ePy = evalNixos {
    python = [ "python" ];
    pythonLibraries = [ "pyyaml" ];
  };
  pythonEnvironment = lib.findFirst (
    p: lib.hasPrefix "python" (p.name or "") && lib.hasSuffix "-env" (p.name or "")
  ) null ePy.config.environment.systemPackages;

  eNoPy = evalNixos { pythonLibraries = [ "pyyaml" ]; };

  eAxiom = evalNixos { observability = [ "axiom" ]; };

  eTools = evalNixos {
    rust = [ "stable-toolchain" ];
    gitExtras = [ "github-desktop" ];
  };
  ghDesktop = lib.findFirst (
    p: lib.hasInfix "github-desktop" (p.name or "") && lib.hasSuffix "-desktop" (p.name or "")
  ) null eTools.config.environment.systemPackages;

  archCfg =
    (lib.evalModules {
      modules = [
        ../modules/arch.nix
        {
          nixdev = {
            cloud.providers = [
              "gcp"
              "aws"
            ];
            rust = [
              "rustup"
              "cargo-fuzz"
            ];
          };
        }
      ];
    }).config.nixdev;

  evalFailures =
    lib.optional (missing != [ ]) "unresolved nixpkgs attributes: ${lib.concatStringsSep ", " missing}"
    ++ lib.optional (broken != [ ]) "throwing nixpkgs attributes: ${lib.concatStringsSep ", " broken}"
    ++ lib.optional (pythonEnvironment == null) "python environment not found in NixOS systemPackages"
    ++ lib.optional (
      !(lib.any (
        a: !a.assertion && lib.hasInfix "select exactly one interpreter" a.message
      ) eNoPy.config.assertions)
    ) "missing-interpreter assertion not found"
    ++ lib.optional (
      eAxiom.config.nixdev.unavailableOnNixos != [ "axiom-bin" ]
    ) "unavailableOnNixos mismatch"
    ++ lib.optional (
      !(lib.any (w: lib.hasInfix "axiom-bin" w) eAxiom.config.warnings)
    ) "unavailable-on-NixOS warning not found"
    ++ lib.optional (
      !(lib.any (
        p: lib.hasPrefix "rust-stable-toolchain-" (p.name or "")
      ) eTools.config.environment.systemPackages)
    ) "stable-toolchain package not found"
    ++ lib.optional (ghDesktop == null) "github-desktop package not found"
    ++ lib.optional (
      ghDesktop != null && !(lib.hasInfix "github-desktop.desktop" (ghDesktop.buildCommand or ""))
    ) "github-desktop desktop correction not applied"
    ++ lib.optional (
      !(lib.elem "aws-cli-v2" archCfg.archPackages)
    ) "aws-cli-v2 missing from archPackages"
    ++ lib.optional (!(lib.elem "rustup" archCfg.archPackages)) "rustup missing from archPackages"
    ++ lib.optional (
      !(lib.elem "cargo-fuzz" archCfg.archPackages)
    ) "cargo-fuzz missing from archPackages"
    ++ lib.optional ((lib.elem "google-cloud-cli" archCfg.archPackages)) "google-cloud-cli wrongly in archPackages"
    ++ lib.optional (archCfg.aurPackages != [ "google-cloud-cli" ]) "aurPackages mismatch";
in
if evalFailures != [ ] then
  throw "nixdev backends: ${lib.concatStringsSep "; " evalFailures}"
else
  pkgs.runCommand "nixdev-backends" { } ''
    ${pythonEnvironment}/bin/python3 -c 'import yaml; assert yaml.__version__'
    touch "$out"
  ''
