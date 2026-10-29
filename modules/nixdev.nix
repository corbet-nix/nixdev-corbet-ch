# SPDX-License-Identifier: MIT OR Apache-2.0
#
# nixdev — the operator's toolbox, declared per host.
#
# WHAT THIS IS FOR. Every other module in this family owns a machine or a service. Nothing owned
# the set of tools you type at them, so on a real workstation that set grows by hand and is
# invisible to the config: on the machine this was written for, 460 packages were explicitly
# installed against roughly 30 declared. This module is how that gap closes for dev tooling.
#
# PLATFORM-NEUTRAL BY DESIGN. This file declares WHAT is wanted and resolves it to a package name
# per platform via lib/tools.nix. It installs nothing itself — see modules/nixos.nix (which sets
# environment.systemPackages) and modules/arch.nix (which publishes a pacman list for a consumer
# to feed its own reconciler, because on Arch this module has no installer of its own).
#
# NOT A LUMPED TOGGLE. There is deliberately no `nixdev.enable = true` that pulls the lot. A host
# selects per group, because the groups have genuinely different audiences: a laptop wants
# languages and git extras, a build hub might want kubernetes clients and nothing else, and an edge
# VPS should not import this module at all. `nixdev.tiers` (lib/tiers.nix) is the short form: it
# names a fixed set of tools, and is still an explicit selection by the host.
#
{ config, lib, ... }:
let
  cfg = config.nixdev;
  tools = import ../lib/tools.nix { };
  tierCatalogue = import ../lib/tiers.nix;

  # A group's selection is a list of keys into its table. Unknown keys are an ERROR, not a silent
  # no-op: a typo'd tool name that quietly installs nothing is the failure mode this whole module
  # exists to remove.
  mkGroup =
    name: table:
    lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames table));
      default = [ ];
      description = "Which ${name} to install. Available: ${lib.concatStringsSep ", " (lib.attrNames table)}.";
    };

  # Per table of lib/tools.nix, the keys the host selected itself.
  hostSelection = {
    providers = cfg.cloud.providers;
    iac = cfg.cloud.iac;
    kubernetes = cfg.kubernetes;
    storage = cfg.storage;
    observability = cfg.observability;
    languages = cfg.languages;
    rust = cfg.rust;
    python = cfg.python;
    pythonLibraries = cfg.pythonLibraries;
    gitExtras = cfg.gitExtras;
    build = cfg.build;
    documents = cfg.documents;
    typst = cfg.typst;
    lsp = cfg.lsp;
    editors = cfg.editors;
  };

  # The host's own keys plus those of its selected tiers, once each: a key named both directly and
  # through a tier must not install (or count as a Python interpreter) twice.
  keysOf =
    group:
    lib.unique (
      hostSelection.${group}
      ++ lib.concatMap (tier: tierCatalogue.tiers.${tier}.${group} or [ ]) cfg.tiers
    );

  selected = lib.flatten (
    map (group: map (k: tools.${group}.${k}) (keysOf group)) (lib.attrNames hostSelection)
  );
in
{
  options.nixdev = {
    tiers = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames tierCatalogue.tiers));
      default = [ ];
      description = ''
        Named sets of tools (lib/tiers.nix) selected as a whole. A tier is a shorthand for its
        per-group selections: the keys are merged with the groups below, and a host may still add
        single keys on top. Available: ${lib.concatStringsSep ", " (lib.attrNames tierCatalogue.tiers)}.
      '';
    };

    cloud.providers = mkGroup "cloud provider CLIs" tools.providers;
    cloud.iac = mkGroup "infrastructure-as-code tools" tools.iac;
    kubernetes = mkGroup "Kubernetes client tools" tools.kubernetes;
    storage = mkGroup "remote storage clients" tools.storage;
    observability = mkGroup "observability / log-analytics CLIs" tools.observability;
    languages = mkGroup "language toolchains" tools.languages;
    rust = mkGroup "Rust tooling" tools.rust;
    python = mkGroup "Python tooling" tools.python;
    pythonLibraries = mkGroup "shared Python libraries" tools.pythonLibraries;
    gitExtras = mkGroup "git tooling" tools.gitExtras;
    build = mkGroup "build and dev ergonomics" tools.build;
    documents = mkGroup "document-processing libraries" tools.documents;
    typst = mkGroup "typst editor tooling (LSP, formatter)" tools.typst;
    lsp = mkGroup "language servers (opencode LSP plane)" tools.lsp;
    editors = mkGroup "editors" tools.editors;

    # ── Computed, read-only ───────────────────────────────────────────────────────────────────
    want = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      readOnly = true;
      internal = true;
      description = "Resolved tool entries. The contract a platform backend consumes.";
    };

    archPackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      description = ''
        The selected tools as pacman package names.

        This module cannot install them: on Arch there is no installer here to call. Feed it to
        whatever reconciler the host uses, e.g.

          nixarch.packages.pacman = config.nixdev.archPackages;

        Kept as a plain list rather than wired into any particular reconciler on purpose — that
        would couple this flake to one consumer's package module.
      '';
    };

    aurPackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      description = ''
        Selections that live in the AUR rather than an official repo, kept SEPARATE because
        `pacman -S` cannot resolve them -- it fails the whole transaction with "target not found",
        which takes the rest of the converge down with it. Wire them to the AUR side:

          nixarch.packages.aur = config.nixdev.aurPackages;

        With no `aurUser` configured the reconciler skips them with a warning, which is the right
        failure mode: the packages stay as they are and nothing else breaks.
      '';
    };

    unavailableOnNixos = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      description = ''
        Selected tools with no nixpkgs equivalent. Surfaced rather than silently dropped, so a
        NixOS host is told what it will not get instead of quietly missing it.
      '';
    };
  };

  config = {
    nixdev.want = selected;
    nixdev.archPackages = lib.unique (map (t: t.arch) (lib.filter (t: !(t.aur or false)) selected));
    nixdev.aurPackages = lib.unique (map (t: t.arch) (lib.filter (t: t.aur or false) selected));
    nixdev.unavailableOnNixos = lib.unique (
      map (t: t.arch) (lib.filter (t: t.nixpkgs == null) selected)
    );
  };
}
