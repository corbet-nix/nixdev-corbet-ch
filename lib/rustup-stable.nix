# SPDX-License-Identifier: MIT OR Apache-2.0
# Parameterized rolling-stable rustup install wrapper: installs the declared channel with the
# requested profile, components and targets, points rustup's default at it, and optionally resets
# a compile cache store when the compiler identity changed.
#
# The caller supplies RUSTUP_HOME/CARGO_HOME, any download-proxy environment
# (RUSTUP_DIST_SERVER/RUSTUP_UPDATE_ROOT) and any concurrency guard around the invocation.
{
  pkgs,
  channel ? "stable",
  profile ? "minimal",
  components ? [
    "rustfmt"
    "clippy"
    "rust-src"
    "llvm-tools"
  ],
  targets ? [ ],
  kacheToolchainReset ? null,
  kacheStore ? null,
}:
assert kacheStore != null -> kacheToolchainReset != null;
let
  inherit (pkgs) lib;
  installArgs = [
    (lib.escapeShellArg channel)
    "--profile"
    (lib.escapeShellArg profile)
    "--no-self-update"
  ]
  ++ lib.concatMap (c: [
    "-c"
    (lib.escapeShellArg c)
  ]) components
  ++ lib.concatMap (t: [
    "-t"
    (lib.escapeShellArg t)
  ]) targets;
in
pkgs.writeShellScriptBin "rustup-stable-install" ''
  set -eu
  rustup set auto-self-update disable 2> /dev/null || true
  before=$(rustc --version --verbose 2> /dev/null || true)
  rustup toolchain install ${lib.concatStringsSep " " installArgs}
  rustup default ${lib.escapeShellArg channel}
  after=$(rustc --version --verbose)
  ${
    if kacheStore == null then
      ""
    else
      ''
        # A compiler change must not leave a cache store's memoized compiler identity behind.
        if [ "$before" != "$after" ]; then
          ${kacheToolchainReset}/bin/kache-toolchain-reset ${lib.escapeShellArg kacheStore}
        fi
      ''
  }
  rustc --version
''
