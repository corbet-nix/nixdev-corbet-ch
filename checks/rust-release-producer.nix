# SPDX-License-Identifier: MIT OR Apache-2.0
{
  nixpkgs,
  system,
  pkgs,
  lib,
}:
let
  fixtureCat = {
    channel = "stable";
    manifest = "channel-rust-stable.toml";
    upstream = {
      root = "https://example.org/rustup";
      dist = "https://example.org/rustup/dist";
    };
    producer = {
      unit = "rust-release";
      state = "/var/lib/rust-release";
      dir = "current";
      onCalendar = "hourly";
      componentProfile = "minimal";
      components = [ "rustfmt" ];
      targets = [ "x86_64-unknown-linux-gnu" ];
    };
    front = {
      pinSubdir = "rust";
    };
    warm = {
      command = [ "warm-stable" ];
      timeoutSec = 3600;
    };
    lint = {
      repos = [
        "example/repo-a"
        "example/repo-b"
      ];
      timeoutSecPerRepo = 120;
    };
    nightly = {
      channel = "nightly";
      manifest = "channel-rust-nightly.toml";
      stateSubdir = "nightly";
      pinFile = "nightly-pin";
      epochFile = "rust-nightly.json";
      componentProfile = "minimal";
      components = [ "rustfmt" ];
      targets = [ "x86_64-unknown-linux-gnu" ];
      warm = {
        command = [ "warm-nightly" ];
        timeoutSec = 1800;
      };
    };
  };

  stubRollout = pkgs.writeShellScriptBin "rust-release-rollout" "exit 0";
  stubLintGate = pkgs.writeShellScriptBin "rust-release-lint-gate" "exit 0";
  stubKacheConf = pkgs.writeText "kache.toml" "";

  common = {
    catalogue = fixtureCat;
    rolloutPackage = stubRollout;
    lintGatePackage = stubLintGate;
    user = "example-user";
    group = "example-group";
    homeDir = "/var/lib/example-user";
    cargoHome = "/var/lib/example-user/.cargo";
    rustupHome = "/var/lib/example-user/.rustup";
  };

  evalCfg =
    overrides:
    nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        ../modules/rust-release-producer.nix
        {
          system.stateVersion = "26.11";
          nixdev.rustReleaseProducer = common // overrides;
        }
      ];
    };

  disabledCfg = evalCfg { enable = false; };

  # Disabled must stay inert even when no catalogue/packages/user are set:
  # the module must not force those required options when the guard is off.
  bareDisabledCfg = nixpkgs.lib.nixosSystem {
    inherit system;
    modules = [
      ../modules/rust-release-producer.nix
      {
        system.stateVersion = "26.11";
        nixdev.rustReleaseProducer.enable = false;
      }
    ];
  };
  minimalCfg = evalCfg {
    enable = true;
    kacheConfig = null;
    awsCredentialsFile = null;
    afterSwitchCommand = null;
    bindPaths = [ ];
  };
  fullCfg = evalCfg {
    enable = true;
    kacheConfig = stubKacheConf;
    awsCredentialsFile = "/run/example/aws";
    afterSwitchCommand = "/bin/true";
    bindPaths = [ "/var/lib/example/.cargo:/example/cargo" ];
    extraReadWritePaths = [ "/var/cache/example" ];
  };

  state = fixtureCat.producer.state;
  nightlyState = "${state}/${fixtureCat.nightly.stateSubdir}";
  expectedTimeout = toString (
    fixtureCat.warm.timeoutSec
    + 1800
    + (builtins.length fixtureCat.lint.repos) * fixtureCat.lint.timeoutSecPerRepo
  );

  hasTmpRule =
    cfg: prefix: lib.any (r: lib.hasPrefix "d ${prefix} " r) cfg.config.systemd.tmpfiles.rules;

  evalFailures =
    lib.optional (disabledCfg.config.systemd.services ? rust-release) "disabled: service present"
    ++ lib.optional (disabledCfg.config.systemd.timers ? rust-release) "disabled: timer present"
    ++ lib.optional (hasTmpRule disabledCfg state) "disabled: tmpfiles rule added"
    ++ lib.optional (
      bareDisabledCfg.config.systemd.services ? rust-release
    ) "bare-disabled: service present"
    ++ lib.optional (
      bareDisabledCfg.config.systemd.timers ? rust-release
    ) "bare-disabled: timer present"
    ++ lib.optional (hasTmpRule bareDisabledCfg state) "bare-disabled: tmpfiles rule added"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.serviceConfig.SuccessExitStatus != "75"
    ) "minimal: SuccessExitStatus"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.serviceConfig.Type != "oneshot"
    ) "minimal: Type"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.serviceConfig.ExecStart
      != "${stubRollout}/bin/rust-release-rollout"
    ) "minimal: ExecStart"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment.RUST_RELEASE_LINT_GATE
      != "${stubLintGate}/bin/rust-release-lint-gate"
    ) "minimal: lint gate env"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment.RUST_RELEASE_STATE != state
    ) "minimal: state env"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment.RUST_RELEASE_CHANNEL
      != fixtureCat.channel
    ) "minimal: channel env"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment.RUST_RELEASE_NIGHTLY_MANIFEST
      != fixtureCat.nightly.manifest
    ) "minimal: nightly manifest env"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment ? KACHE_CONFIG
    ) "minimal: KACHE_CONFIG present"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment ? AWS_SHARED_CREDENTIALS_FILE
    ) "minimal: AWS_SHARED_CREDENTIALS_FILE present"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.environment ? RUST_RELEASE_AFTER_SWITCH
    ) "minimal: RUST_RELEASE_AFTER_SWITCH present"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.serviceConfig ? LoadCredential
    ) "minimal: LoadCredential present"
    ++ lib.optional (
      minimalCfg.config.systemd.services.rust-release.serviceConfig ? BindPaths
    ) "minimal: BindPaths present"
    ++ lib.optional (
      minimalCfg.config.systemd.timers.rust-release.timerConfig.OnCalendar
      != fixtureCat.producer.onCalendar
    ) "minimal: OnCalendar"
    ++ lib.optional (
      !minimalCfg.config.systemd.timers.rust-release.timerConfig.Persistent
    ) "minimal: Persistent"
    ++ lib.optional (!hasTmpRule minimalCfg state) "minimal: tmpfiles state missing"
    ++ lib.optional (!hasTmpRule minimalCfg "${state}/releases") "minimal: tmpfiles releases missing"
    ++ lib.optional (!hasTmpRule minimalCfg nightlyState) "minimal: tmpfiles nightly missing"
    ++ lib.optional (
      !hasTmpRule minimalCfg "${nightlyState}/releases"
    ) "minimal: tmpfiles nightly releases missing"
    ++ lib.optional (
      !lib.all (r: lib.hasInfix " 0750 " r) (
        lib.filter (
          r: lib.hasPrefix "d ${state}" r || lib.hasPrefix "d ${nightlyState}" r
        ) minimalCfg.config.systemd.tmpfiles.rules
      )
    ) "minimal: tmpfiles mode not 0750"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.environment.KACHE_CONFIG != "${stubKacheConf}"
    ) "full: KACHE_CONFIG"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.environment.AWS_SHARED_CREDENTIALS_FILE
      != "/run/credentials/rust-release.service/sccache-aws"
    ) "full: AWS_SHARED_CREDENTIALS_FILE"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.environment.RUST_RELEASE_AFTER_SWITCH != "/bin/true"
    ) "full: RUST_RELEASE_AFTER_SWITCH"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.serviceConfig.LoadCredential
      != [ "sccache-aws:/run/example/aws" ]
    ) "full: LoadCredential"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.serviceConfig.BindPaths
      != [ "/var/lib/example/.cargo:/example/cargo" ]
    ) "full: BindPaths"
    ++ lib.optional (
      !(lib.elem "/var/cache/example" fullCfg.config.systemd.services.rust-release.serviceConfig.ReadWritePaths)
    ) "full: ReadWritePaths"
    ++ lib.optional (
      fullCfg.config.systemd.services.rust-release.serviceConfig.TimeoutStartSec != expectedTimeout
    ) "full: TimeoutStartSec";
in
if evalFailures != [ ] then
  throw "nixdev rust-release-producer: ${lib.concatStringsSep "; " evalFailures}"
else
  pkgs.runCommand "nixdev-rust-release-producer" { } "touch $out"
