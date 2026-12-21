# SPDX-License-Identifier: MIT OR Apache-2.0
# Proves `lib.mkRustRelease` and `lib.mkRustupStableInstall` offline: path derivation, channel
# manifest parsing, guard assertions, shell syntax validity, and rendered installer flags.
{
  pkgs,
  lib,
  mkRustRelease,
  mkRustupStableInstall,
}:
let
  fixtureCat = {
    channel = "stable";
    manifest = "channel-rust-stable.toml";
    producer = {
      state = "/var/lib/rust-release";
      dir = "current";
    };
    front = {
      pinSubdir = "rust";
    };
    warm = {
      command = [
        "warm-stable"
        "--check"
      ];
    };
    nightly = {
      channel = "nightly";
      manifest = "channel-rust-nightly.toml";
      stateSubdir = "nightly";
      pinFile = "nightly-pin";
      epochFile = "rust-nightly.json";
      warm = {
        command = [ "warm-nightly" ];
      };
    };
  };

  rel = mkRustRelease {
    inherit lib;
    cat = fixtureCat;
  };

  stableManifest = ''
    manifest-version = "2"
    date = "2026-10-13"

    [pkg.cargo]
    version = "1.99.0 (000000000 2026-10-10)"

    [pkg.rust]
    version = "1.99.1 (58cf8f9c3 2026-10-13)"
  '';

  nightlyManifestText = ''
    manifest-version = "2"
    date = "2026-11-08"

    [pkg.rust]
    version = "1.102.0-nightly (5b7b37aef 2026-11-08)"
  '';

  nonManifest = ''
    not a rust channel manifest
    nothing to see here
  '';

  missingResetEval = builtins.tryEval (mkRustupStableInstall {
    inherit pkgs;
    kacheStore = "/tmp/kache-store";
  });

  evalFailures =
    lib.optional (rel.pinLink != "/var/lib/rust-release/current") "pinLink mismatch: ${rel.pinLink}"
    ++ lib.optional (
      rel.pinFiles != [
        "channel-rust-stable.toml"
        "channel-rust-stable.toml.sha256"
      ]
    ) "pinFiles mismatch"
    ++ lib.optional (
      rel.frontPinDir "/channel" != "/channel/rust"
    ) "frontPinDir mismatch: ${rel.frontPinDir "/channel"}"
    ++ lib.optional (
      rel.srvPinDir != "/var/lib/rust-release/current"
    ) "srvPinDir mismatch: ${rel.srvPinDir}"
    ++ lib.optional (
      rel.nightlyPinLink != "/var/lib/rust-release/nightly/current"
    ) "nightlyPinLink mismatch: ${rel.nightlyPinLink}"
    ++ lib.optional (
      rel.srvNightlyPinDir != "/var/lib/rust-release/nightly/current"
    ) "srvNightlyPinDir mismatch: ${rel.srvNightlyPinDir}"
    ++ lib.optional (
      rel.nightlyFiles != [
        "channel-rust-nightly.toml"
        "channel-rust-nightly.toml.sha256"
        "nightly-pin"
        "rust-nightly.json"
      ]
    ) "nightlyFiles mismatch"
    ++ lib.optional (
      rel.frontNightlyPinDir "/channel" != "/channel/rust/nightly"
    ) "frontNightlyPinDir mismatch: ${rel.frontNightlyPinDir "/channel"}"
    ++ lib.optional (
      rel.warmCommand != [
        "warm-stable"
        "--check"
      ]
    ) "warmCommand mismatch"
    ++ lib.optional (rel.nightlyWarmCommand != [ "warm-nightly" ]) "nightlyWarmCommand mismatch"
    ++ lib.optional (rel.versionOf stableManifest != "1.99.1") "versionOf valid manifest failed"
    ++ lib.optional (rel.versionOf nonManifest != null) "versionOf non-manifest did not return null"
    ++ lib.optional (
      rel.releaseOf nightlyManifestText != "1.102.0-nightly (5b7b37aef 2026-11-08)"
    ) "releaseOf valid nightly manifest failed"
    ++ lib.optional (rel.releaseOf nonManifest != null) "releaseOf non-manifest did not return null"
    ++ lib.optional (rel.dateOf stableManifest != "2026-10-13") "dateOf valid manifest failed"
    ++ lib.optional (rel.dateOf nonManifest != null) "dateOf non-manifest did not return null"
    ++ lib.optional missingResetEval.success "kacheStore without kacheToolchainReset did not fail assertion";

  installNoKache = mkRustupStableInstall {
    inherit pkgs;
    targets = [
      "wasm32-unknown-unknown"
      "x86_64-unknown-linux-musl"
    ];
    kacheStore = null;
  };

  stubReset = pkgs.writeShellScriptBin "kache-toolchain-reset" ''
    echo "reset:$1"
  '';

  installWithKache = mkRustupStableInstall {
    inherit pkgs;
    kacheToolchainReset = stubReset;
    kacheStore = "/tmp/kache-store";
  };
in
if evalFailures != [ ] then
  throw "nixdev rust-release-lib: ${lib.concatStringsSep "; " evalFailures}"
else
  pkgs.runCommand "nixdev-rust-release-lib" { } ''
    set -euo pipefail

    script_a="${installNoKache}/bin/rustup-stable-install"
    script_b="${installWithKache}/bin/rustup-stable-install"

    ${pkgs.bash}/bin/bash -n "$script_a"
    ${pkgs.bash}/bin/bash -n "$script_b"

    grep -qF -- "-c ${lib.escapeShellArg "rustfmt"}" "$script_a"
    grep -qF -- "-c ${lib.escapeShellArg "clippy"}" "$script_a"
    grep -qF -- "-t ${lib.escapeShellArg "wasm32-unknown-unknown"}" "$script_a"
    grep -qF -- "-t ${lib.escapeShellArg "x86_64-unknown-linux-musl"}" "$script_a"

    if grep -qF -- "kache-toolchain-reset" "$script_a"; then
      echo "unexpected kache-toolchain-reset in script_a" >&2
      exit 1
    fi

    grep -qF -- "${stubReset}/bin/kache-toolchain-reset ${lib.escapeShellArg "/tmp/kache-store"}" "$script_b"

    touch "$out"
  ''
