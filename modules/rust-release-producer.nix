# SPDX-License-Identifier: MIT OR Apache-2.0
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nixdev.rustReleaseProducer;
  mkRustRelease = import ../lib/rust-release.nix;
  release = mkRustRelease {
    inherit lib;
    cat = cfg.catalogue;
  };
  cat = cfg.catalogue;
  state = cat.producer.state;
in
{
  options.nixdev.rustReleaseProducer = {
    enable = lib.mkEnableOption "Rust release channel producer service and timer";
    catalogue = lib.mkOption {
      type = lib.types.attrs;
      description = "The Rust release declaration attrset passed to mkRustRelease.";
    };
    rolloutPackage = lib.mkOption {
      type = lib.types.package;
      description = "Package providing bin/rust-release-rollout.";
    };
    lintGatePackage = lib.mkOption {
      type = lib.types.package;
      description = "Package providing bin/rust-release-lint-gate.";
    };
    user = lib.mkOption {
      type = lib.types.str;
      description = "Systemd service user and state directory owner.";
    };
    group = lib.mkOption {
      type = lib.types.str;
      description = "Systemd service group.";
    };
    readGroup = lib.mkOption {
      type = lib.types.str;
      default = cfg.group;
      description = "Group granted 0750 read/traverse access on the pin state directories via systemd.tmpfiles.rules.";
    };
    homeDir = lib.mkOption {
      type = lib.types.str;
      description = "HOME directory of the producer service, added to ReadWritePaths.";
    };
    cargoHome = lib.mkOption {
      type = lib.types.str;
      description = "CARGO_HOME environment value.";
    };
    rustupHome = lib.mkOption {
      type = lib.types.str;
      description = "RUSTUP_HOME environment value.";
    };
    bindPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Optional systemd BindPaths.";
    };
    extraReadWritePaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra paths appended to ReadWritePaths after the home directory and state.";
    };
    kacheConfig = lib.mkOption {
      type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
      default = null;
      description = "Sets KACHE_CONFIG when non-null.";
    };
    afterSwitchCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Sets RUST_RELEASE_AFTER_SWITCH when non-null.";
    };
    awsCredentialsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "When non-null, wires LoadCredential and AWS_SHARED_CREDENTIALS_FILE.";
    };
    awsCredentialName = lib.mkOption {
      type = lib.types.str;
      default = "sccache-aws";
      description = "Name of the AWS credential loaded into the service.";
    };
    description = lib.mkOption {
      type = lib.types.str;
      default = "Publish the next Rust release: switch first, warm the declared set, then publish the pin";
      description = "Description of the producer service.";
    };
    after = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "network-online.target" ];
      description = "Units the producer service starts after.";
    };
    wants = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "network-online.target" ];
      description = "Units the producer service wants.";
    };
    extraPath = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Extra packages appended to the producer service PATH.";
    };
    nice = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = "Nice level of the producer service.";
    };
    ioSchedulingClass = lib.mkOption {
      type = lib.types.str;
      default = "idle";
      description = "IO scheduling class of the producer service.";
    };
    randomizedDelaySec = lib.mkOption {
      type = lib.types.either lib.types.int lib.types.str;
      default = 60;
      description = "Randomized delay of the producer timer.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.tmpfiles.rules = [
      "d ${state} 0750 ${cfg.user} ${cfg.readGroup} -"
      "d ${state}/releases 0750 ${cfg.user} ${cfg.readGroup} -"
      "d ${release.nightlyState} 0750 ${cfg.user} ${cfg.readGroup} -"
      "d ${release.nightlyState}/releases 0750 ${cfg.user} ${cfg.readGroup} -"
    ];

    systemd.services.${cat.producer.unit} = {
      description = cfg.description;
      after = cfg.after;
      wants = cfg.wants;
      restartIfChanged = false;
      stopIfChanged = false;
      path =
        (with pkgs; [
          bash
          rustup
          curl
          coreutils
          gawk
          gnugrep
          gnused
          git
          python3
          findutils
          procps
          util-linux
        ])
        ++ cfg.extraPath;
      environment = {
        HOME = cfg.homeDir;
        CARGO_HOME = cfg.cargoHome;
        RUSTUP_HOME = cfg.rustupHome;
        RUSTUP_DIST_SERVER = cat.upstream.root;
        RUSTUP_UPDATE_ROOT = "${cat.upstream.root}/rustup";
        RUST_RELEASE_STATE = state;
        RUST_RELEASE_UPSTREAM = cat.upstream.dist;
        RUST_RELEASE_CHANNEL = cat.channel;
        RUST_RELEASE_PROFILE = cat.producer.componentProfile;
        RUST_RELEASE_COMPONENTS = lib.concatStringsSep " " cat.producer.components;
        RUST_RELEASE_TARGETS = lib.concatStringsSep " " cat.producer.targets;
        RUST_RELEASE_LINT_GATE = "${cfg.lintGatePackage}/bin/rust-release-lint-gate";
        RUST_RELEASE_LINT_REPOS = lib.concatStringsSep " " cat.lint.repos;
        RUST_RELEASE_LINT_STATE = "${cat.producer.state}/lint";
        RUST_RELEASE_LINT_TIMEOUT = toString cat.lint.timeoutSecPerRepo;
        RUST_RELEASE_WARM = lib.concatStringsSep " " cat.warm.command;
        RUST_RELEASE_WARM_TIMEOUT = toString cat.warm.timeoutSec;
        RUST_RELEASE_NIGHTLY_MANIFEST = release.nightlyManifest;
        RUST_RELEASE_NIGHTLY_PIN_FILE = release.nightlyPinFile;
        RUST_RELEASE_NIGHTLY_EPOCH_FILE = release.nightlyEpochFile;
        RUST_RELEASE_NIGHTLY_STATE = release.nightlyState;
        RUST_RELEASE_NIGHTLY_PROFILE = cat.nightly.componentProfile;
        RUST_RELEASE_NIGHTLY_COMPONENTS = lib.concatStringsSep " " cat.nightly.components;
        RUST_RELEASE_NIGHTLY_TARGETS = lib.concatStringsSep " " cat.nightly.targets;
        RUST_RELEASE_NIGHTLY_WARM = lib.concatStringsSep " " cat.nightly.warm.command;
        RUST_RELEASE_NIGHTLY_WARM_TIMEOUT = toString cat.nightly.warm.timeoutSec;
      }
      // lib.optionalAttrs (cfg.kacheConfig != null) {
        KACHE_CONFIG = "${cfg.kacheConfig}";
      }
      // lib.optionalAttrs (cfg.awsCredentialsFile != null) {
        AWS_SHARED_CREDENTIALS_FILE = "/run/credentials/${cat.producer.unit}.service/${cfg.awsCredentialName}";
      }
      // lib.optionalAttrs (cfg.afterSwitchCommand != null) {
        RUST_RELEASE_AFTER_SWITCH = cfg.afterSwitchCommand;
      };
      serviceConfig = {
        Type = "oneshot";
        User = cfg.user;
        Group = cfg.group;
        ProtectSystem = "strict";
        ProtectHome = "tmpfs";
        ReadWritePaths = [
          cfg.homeDir
          state
        ]
        ++ cfg.extraReadWritePaths;
        PrivateTmp = true;
        NoNewPrivileges = true;
        Nice = cfg.nice;
        IOSchedulingClass = cfg.ioSchedulingClass;
        TimeoutStartSec = toString (
          cat.warm.timeoutSec + 1800 + (builtins.length cat.lint.repos) * cat.lint.timeoutSecPerRepo
        );
        SuccessExitStatus = "75";
        Restart = "no";
        ExecStart = "${cfg.rolloutPackage}/bin/rust-release-rollout";
      }
      // lib.optionalAttrs (cfg.bindPaths != [ ]) {
        BindPaths = cfg.bindPaths;
      }
      // lib.optionalAttrs (cfg.awsCredentialsFile != null) {
        LoadCredential = [ "${cfg.awsCredentialName}:${cfg.awsCredentialsFile}" ];
      };
    };

    systemd.timers.${cat.producer.unit} = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cat.producer.onCalendar;
        Persistent = true;
        RandomizedDelaySec = cfg.randomizedDelaySec;
      };
    };
  };
}
