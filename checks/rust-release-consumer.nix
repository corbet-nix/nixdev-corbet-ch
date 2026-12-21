# SPDX-License-Identifier: MIT OR Apache-2.0
{ pkgs, lib }:
let
  fixtureCat = {
    channel = "stable";
    consumer = {
      onCalendar = "daily";
    };
    nightly = {
      componentProfile = "minimal";
      components = [ "rustfmt" ];
      targets = [ "x86_64-unknown-linux-gnu" ];
    };
  };

  stubHm = {
    options.systemd.user.services = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      default = { };
    };
    options.systemd.user.timers = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      default = { };
    };
  };

  stubReset = pkgs.writeShellScriptBin "kache-toolchain-reset" "exit 0";
  stubNightly = pkgs.writeShellScriptBin "rust-nightly-consumer" "exit 0";

  common = {
    catalogue = fixtureCat;
    distServer = "https://example.org/rustup/dist";
    updateRoot = "https://example.org/rustup";
  };

  evalCfg =
    overrides:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        stubHm
        ../modules/rust-release-consumer.nix
        {
          nixdev.rustReleaseConsumer = common // overrides;
        }
      ];
    }).config;

  disabledCfg = evalCfg { enable = false; };
  minimalCfg = evalCfg {
    enable = true;
    rustupHome = null;
    afterSwitchCommand = null;
    nightlyConsumerPackage = null;
  };
  fullCfg = evalCfg {
    enable = true;
    rustupHome = "/tmp/rustup";
    afterSwitchCommand = "${stubReset}/bin/kache-toolchain-reset /tmp/kache";
    nightlyConsumerPackage = stubNightly;
  };

  minimalSvc = minimalCfg.systemd.user.services.rustup-stable-update;
  minimalTimer = minimalCfg.systemd.user.timers.rustup-stable-update;
  minimalExec = minimalSvc.Service.ExecStart;
  fullExec = fullCfg.systemd.user.services.rustup-stable-update.Service.ExecStart;
  fullEnv = fullCfg.systemd.user.services.rustup-stable-update.Service.Environment;

  hasEnv = env: prefix: lib.any (lib.hasPrefix prefix) env;
  hasEnvItem = env: item: lib.elem item env;

  evalFailures =
    lib.optional (disabledCfg.systemd.user.services != { }) "disabled: services present"
    ++ lib.optional (disabledCfg.systemd.user.timers != { }) "disabled: timers present"
    ++ lib.optional (
      minimalSvc.Service.RestartPreventExitStatus != "1"
    ) "minimal: RestartPreventExitStatus"
    ++ lib.optional (minimalSvc.Service.RestartSec != "10min") "minimal: RestartSec"
    ++ lib.optional (minimalSvc.Service.Nice != 10) "minimal: Nice"
    ++ lib.optional (
      !hasEnvItem minimalSvc.Service.Environment "RUSTUP_DIST_SERVER=https://example.org/rustup/dist"
    ) "minimal: RUSTUP_DIST_SERVER"
    ++ lib.optional (
      !hasEnvItem minimalSvc.Service.Environment "RUSTUP_UPDATE_ROOT=https://example.org/rustup"
    ) "minimal: RUSTUP_UPDATE_ROOT"
    ++ lib.optional (
      !hasEnvItem minimalSvc.Service.Environment "RUSTUP_NIGHTLY_PROFILE=minimal"
    ) "minimal: RUSTUP_NIGHTLY_PROFILE"
    ++ lib.optional (
      !hasEnvItem minimalSvc.Service.Environment "RUSTUP_NIGHTLY_COMPONENTS=rustfmt"
    ) "minimal: RUSTUP_NIGHTLY_COMPONENTS"
    ++ lib.optional (hasEnv minimalSvc.Service.Environment "RUSTUP_HOME=") "minimal: RUSTUP_HOME present"
    ++ lib.optional (
      minimalTimer.Timer.OnCalendar != fixtureCat.consumer.onCalendar
    ) "minimal: OnCalendar"
    ++ lib.optional (!minimalTimer.Timer.Persistent) "minimal: Persistent"
    ++ lib.optional (!hasEnvItem fullEnv "RUSTUP_HOME=/tmp/rustup") "full: RUSTUP_HOME";

  runChecks = pkgs.runCommand "nixdev-rust-release-consumer" { } ''
    ${pkgs.bash}/bin/bash -n ${minimalExec}
    ${pkgs.bash}/bin/bash -n ${fullExec}
    grep -q 'exit 75' ${minimalExec}
    grep -q "rustup default 'stable'" ${minimalExec}
    grep -q "rustup update 'stable'" ${minimalExec}
    if grep -q 'kache-toolchain-reset' ${minimalExec}; then
      echo "minimal script must not contain kache-toolchain-reset" >&2
      exit 1
    fi
    if grep -q 'rust-nightly-consumer' ${minimalExec}; then
      echo "minimal script must not contain rust-nightly-consumer" >&2
      exit 1
    fi
    grep -q '${stubReset}/bin/kache-toolchain-reset /tmp/kache' ${fullExec}
    grep -q '${stubNightly}/bin/rust-nightly-consumer' ${fullExec}
    touch "$out"
  '';
in
if evalFailures != [ ] then
  throw "nixdev rust-release-consumer: ${lib.concatStringsSep "; " evalFailures}"
else
  runChecks
