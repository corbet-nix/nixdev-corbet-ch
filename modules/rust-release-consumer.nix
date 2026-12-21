# SPDX-License-Identifier: MIT OR Apache-2.0
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nixdev.rustReleaseConsumer;
  cat = cfg.catalogue;
  updateScript = pkgs.writeShellScript cfg.unitName (
    ''
      set -eu
      if pgrep -u "$(id -u)" -x 'cargo|rustc|rustdoc|clippy-driver|cargo-clippy' > /dev/null; then
        echo "a cargo or rustc of this user is running: not replacing the toolchain now" >&2
        exit 75
      fi
      before=$(rustc --version --verbose 2>/dev/null || true)
      rustup default '${lib.escapeShellArg cat.channel}'
      rustup update '${lib.escapeShellArg cat.channel}'
      after=$(rustc --version --verbose)
    ''
    + lib.optionalString (cfg.afterSwitchCommand != null) ''
      if [ "$before" != "$after" ]; then
        ${cfg.afterSwitchCommand}
      fi
    ''
    + lib.optionalString (cfg.nightlyConsumerPackage != null) ''
      ${cfg.nightlyConsumerPackage}/bin/rust-nightly-consumer
    ''
  );
in
{
  options.nixdev.rustReleaseConsumer = {
    enable = lib.mkEnableOption "Rust release channel consumer user service and timer";
    catalogue = lib.mkOption {
      type = lib.types.attrs;
      description = "The Rust release declaration attrset with channel, consumer.onCalendar, and nightly componentProfile, components and targets.";
    };
    distServer = lib.mkOption {
      type = lib.types.str;
      description = "RUSTUP_DIST_SERVER URL pointing at the channel front.";
    };
    updateRoot = lib.mkOption {
      type = lib.types.str;
      description = "RUSTUP_UPDATE_ROOT URL pointing at the channel front.";
    };
    rustupHome = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "When non-null, exports RUSTUP_HOME in the service environment.";
    };
    afterSwitchCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Command executed when the toolchain version changes after updating the channel.";
    };
    nightlyConsumerPackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = "When non-null, runs its bin/rust-nightly-consumer at the end of the update script.";
    };
    unitName = lib.mkOption {
      type = lib.types.str;
      default = "rustup-stable-update";
      description = "Name of the systemd user service and timer units.";
    };
    path = lib.mkOption {
      type = lib.types.str;
      default = "/usr/bin:/bin";
      description = "PATH value in the service environment.";
    };
    nice = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = "Nice level of the consumer service.";
    };
    busyRetrySec = lib.mkOption {
      type = lib.types.str;
      default = "10min";
      description = "RestartSec used when the busy exit status triggers a retry.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.${cfg.unitName} = {
      Unit.Description = "Update rustup's ${cat.channel} toolchain to the pinned Rust release";
      Service = {
        Type = "oneshot";
        Environment = [
          "PATH=${cfg.path}"
          "RUSTUP_DIST_SERVER=${cfg.distServer}"
          "RUSTUP_UPDATE_ROOT=${cfg.updateRoot}"
          "RUSTUP_NIGHTLY_PROFILE=${cat.nightly.componentProfile}"
          "RUSTUP_NIGHTLY_COMPONENTS=${lib.concatStringsSep " " cat.nightly.components}"
          "RUSTUP_NIGHTLY_TARGETS=${lib.concatStringsSep " " cat.nightly.targets}"
        ]
        ++ lib.optional (cfg.rustupHome != null) "RUSTUP_HOME=${cfg.rustupHome}";
        ExecStart = "${updateScript}";
        Nice = cfg.nice;
        Restart = "on-failure";
        RestartSec = cfg.busyRetrySec;
        RestartPreventExitStatus = "1";
      };
    };

    systemd.user.timers.${cfg.unitName} = {
      Unit.Description = "Apply the pinned Rust release (consumer tick)";
      Timer = {
        OnCalendar = cat.consumer.onCalendar;
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };
}
