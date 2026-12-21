# SPDX-License-Identifier: MIT OR Apache-2.0
# Parameterized Rust release channel declaration helper: turns a release catalogue attrset
# into shared paths, pin filenames, cache-front directory helpers and channel manifest parsers,
# so producers, cache fronts and checks read the same values without repeating them.
# Pure: nothing here touches a machine.
{ lib, cat }:
let
  inherit (cat) channel manifest;
  inherit (cat.producer) state dir;
  nightly = cat.nightly;
in
rec {
  inherit
    cat
    channel
    manifest
    nightly
    ;

  # Where the producer publishes (a directory per release plus a `current` symlink) and which files make the pin.
  # The symlink is replaced atomically, so a client never reads a manifest of one release with the sha256 of another.
  pinLink = "${state}/${dir}";
  pinFiles = [
    manifest
    "${manifest}.sha256"
  ];

  # The nightly pin: the same shape under the same producer state, one directory per DATE (the date of the dated
  # channel-rust-nightly.toml) plus a `current` symlink. The pin file names the rustup toolchain (nightly-<date>); the
  # epoch file carries the release identity that consumers compare.
  nightlyManifest = nightly.manifest;
  nightlyPinFile = nightly.pinFile;
  nightlyEpochFile = nightly.epochFile;
  nightlyState = "${state}/${nightly.stateSubdir}";
  nightlyPinLink = "${nightlyState}/${dir}";
  nightlyFiles = [
    nightlyManifest
    "${nightlyManifest}.sha256"
    nightlyPinFile
    nightlyEpochFile
  ];

  # The pin as cache fronts read it. The primary front serves the producer's state directly behind the atomic
  # symlink; pulled fronts serve their own copy under the configured pin subdirectory.
  srvPinDir = pinLink;
  frontPinDir = channelDir: "${channelDir}/${cat.front.pinSubdir}";
  srvNightlyPinDir = nightlyPinLink;
  frontNightlyPinDir = channelDir: "${channelDir}/${cat.front.pinSubdir}/${nightly.stateSubdir}";

  # The version of a channel manifest: the first `version = "x.y.z ..."` line of its [pkg.rust] section, or null.
  versionOf =
    text:
    let
      lines = lib.splitString "\n" text;
      # the first `version` field after the [pkg.rust] header
      fieldOf =
        ls:
        if ls == [ ] then
          null
        else if lib.hasPrefix "version" (lib.head ls) then
          lib.head ls
        else
          fieldOf (lib.tail ls);
      sectionOf =
        ls:
        if ls == [ ] then
          null
        else if lib.hasPrefix "[pkg.rust]" (lib.head ls) then
          fieldOf (lib.tail ls)
        else
          sectionOf (lib.tail ls);
      field = sectionOf lines;
      m =
        if field == null then null else builtins.match ''version = "([0-9]+\.[0-9]+\.[0-9]+)[^"]*"'' field;
    in
    if m == null then null else lib.head m;

  # The full [pkg.rust] version line of a nightly manifest, `x.y.z-nightly (hash YYYY-MM-DD)`: the nightly release
  # identity is the whole line, not only the leading number (a nightly moves within one minor).
  releaseOf =
    text:
    let
      lines = lib.splitString "\n" text;
      fieldOf =
        ls:
        if ls == [ ] then
          null
        else if lib.hasPrefix "version" (lib.head ls) then
          lib.head ls
        else
          fieldOf (lib.tail ls);
      sectionOf =
        ls:
        if ls == [ ] then
          null
        else if lib.hasPrefix "[pkg.rust]" (lib.head ls) then
          fieldOf (lib.tail ls)
        else
          sectionOf (lib.tail ls);
      field = sectionOf lines;
      m = if field == null then null else builtins.match ''version = "([^"]+)"'' field;
    in
    if m == null then null else lib.head m;

  # The date of a channel manifest (`date = "YYYY-MM-DD"`), the dated upstream directory a nightly pin names.
  dateOf =
    text:
    let
      lines = lib.splitString "\n" text;
      fieldOf =
        ls:
        if ls == [ ] then
          null
        else if lib.hasPrefix "date = " (lib.head ls) then
          lib.head ls
        else
          fieldOf (lib.tail ls);
      field = fieldOf lines;
      m =
        if field == null then
          null
        else
          builtins.match ''date = "([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])"'' field;
    in
    if m == null then null else lib.head m;

  # The producer's argv, verbatim (empty = the producer publishes without a warm set and records warm=none).
  warmCommand = cat.warm.command;
  nightlyWarmCommand = nightly.warm.command;
}
