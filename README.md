# nixdev

A Nix module that declares an operator's tooling — cloud CLIs, infrastructure-as-code tools,
Kubernetes clients, language toolchains, Python tooling, editors and build utilities — per host,
and resolves each selection to the right package name on each platform. It also declares the
developer tools that run in a Kubernetes cluster rather than on a workstation.

It is one repository in a family of small, independently usable Nix modules, each owning one
concern of a fleet. nixdev owns the developer's toolbox; the shell, database, cloud-mount and
office concerns live in sibling repositories (see [Related repositories](#related-repositories)).

## What the module does

A host selects tool *groups* or whole *tiers* by name. The module resolves those selections
through `lib/tools.nix` into a platform-neutral list, and a backend installs or publishes them:

- `modules/nixdev.nix` is the platform-neutral policy: it declares the options and computes the
  resolved selection. It installs nothing.
- `modules/nixos.nix` is the NixOS backend. It installs the selected packages through
  `environment.systemPackages` and assembles selected Python libraries into the selected
  interpreter with `python.withPackages`.
- `modules/arch.nix` is the Arch / system-manager backend. It installs nothing; it publishes
  `nixdev.archPackages` and `nixdev.aurPackages` for the host's own pacman reconciler to consume.

Nothing is installed unless a host names it. There is deliberately no `nixdev.enable` toggle that
pulls in the whole catalogue.

## Flake outputs

| Output | Value |
|---|---|
| `nixosModules.nixdev` | `./modules/nixdev.nix` — the policy module only, installing nothing |
| `nixosModules.default`, `nixosModules.install` | `./modules/nixos.nix` — policy plus the NixOS installer |
| `nixosModules.rust-release-producer` | `./modules/rust-release-producer.nix` — the Rust release producer service and timer |
| `homeManagerModules.rust-release-consumer`, `homeManagerModules.default` | `./modules/rust-release-consumer.nix` — the Rust release consumer user service and timer |
| `systemManagerModules.nixdev`, `systemManagerModules.default` | `./modules/arch.nix` — policy plus the Arch package lists |
| `nixidyModules.nixdev`, `nixidyModules.default` | the cluster module, built with `nixk3s.lib.mkConsumerModule` from `lib/applications.nix` |
| `lib.tools` | the tool catalogue (`lib/tools.nix`) |
| `lib.applications` | the cluster catalogue (`lib/applications.nix`, its `applications` attribute) |
| `lib.mkRustRelease` | the parameterized Rust-release helper (`lib/rust-release.nix`) |
| `lib.mkRustupStableInstall` | the parameterized rustup-stable install helper (`lib/rustup-stable.nix`) |
| `devShells.x86_64-linux.{rust,go,node,typst,python-ml,nix-dev}` | the project shells (`shells/*.nix`) |
| `checks.x86_64-linux.{tiers,backends,devshells,rust-release-lib,rust-release-producer,rust-release-consumer,cluster-eval,cluster-render,cluster-parity}` | the repository's checks |
| `formatter.x86_64-linux` | `nixfmt-rfc-style` |

### Project shells

A consumer flake re-exports a project shell by name, for example `devShells.${system}.rust = nixdev.devShells.${system}.rust;`, and enters it with `nix develop`. A shell installs nothing on a host; it exists only inside `nix develop`. The shells are parameterized by the caller's pinned nixpkgs. A Deno shell deliberately does not live here.

Checks and the formatter are provided for `x86_64-linux` only. The NixOS and system-manager
module outputs are plain file paths, so they take `pkgs`, `config` and `lib` from whichever
evaluation composes them. The `nixidyModules` output is built at evaluation time from the
`nixk3s` consumer-module factory, and the flake's `nixpkgs`, `nixidy` and `nixk3s` inputs are
otherwise used by the checks.

## Options

All options live under `nixdev` and are declared in `modules/nixdev.nix`. Every selectable group
is a `listOf (enum <that group's keys>)` with default `[ ]`; an unknown key is an evaluation
error rather than a silent no-op.

### Selectable options

| Option | Type | Default | Purpose | Accepted keys |
|---|---|---|---|---|
| `nixdev.tiers` | `listOf (enum tier names)` | `[ ]` | Named sets of tools selected as a whole (see [Tiers](#tiers)) | `toolchains`, `native-build`, `web`, `lsp`, `python-libs`, `gui`, `cloud`, `kubernetes`, `optional` |
| `nixdev.cloud.providers` | `listOf (enum …)` | `[ ]` | Cloud provider CLIs | `gcp`, `aws`, `azure`, `cloudflare`, `hetzner`, `digitalocean`, `vultr`, `scaleway` |
| `nixdev.cloud.iac` | `listOf (enum …)` | `[ ]` | Infrastructure-as-code tools | `opentofu`, `terragrunt`, `packer` |
| `nixdev.kubernetes` | `listOf (enum …)` | `[ ]` | Kubernetes client tools | `k9s`, `kubectx`, `helm`, `helmfile`, `minikube`, `kind` |
| `nixdev.storage` | `listOf (enum …)` | `[ ]` | Remote object-storage clients | `s3cmd` |
| `nixdev.observability` | `listOf (enum …)` | `[ ]` | Observability / log-analytics CLIs | `axiom` |
| `nixdev.languages` | `listOf (enum …)` | `[ ]` | Language toolchains and Node package managers | `go`, `deno`, `bun`, `node`, `pnpm`, `yarn`, `npm-check-updates` |
| `nixdev.rust` | `listOf (enum …)` | `[ ]` | Rust tooling; `stable-toolchain` and `rustup` are mutually exclusive host floors | `stable-toolchain`, `rustup`, `cargo-tauri`, `cargo-fuzz` |
| `nixdev.python` | `listOf (enum …)` | `[ ]` | Python interpreter and `uv` | `python`, `uv` |
| `nixdev.pythonLibraries` | `listOf (enum …)` | `[ ]` | Host-level Python libraries, assembled into the selected interpreter on NixOS | `pyyaml` |
| `nixdev.gitExtras` | `listOf (enum …)` | `[ ]` | Graphical git tooling | `github-desktop`, `meld` |
| `nixdev.build` | `listOf (enum …)` | `[ ]` | Build and development ergonomics | `gcc`, `just`, `mold`, `ccache`, `patchelf`, `cmake`, `tidy`, `protobuf`, `linuxdeploy-appimage`, `buildah` |
| `nixdev.documents` | `listOf (enum …)` | `[ ]` | Document-processing Python libraries | `pypdf`, `pymupdf`, `pdfplumber`, `extract-msg` |
| `nixdev.typst` | `listOf (enum …)` | `[ ]` | Typst editor tooling (LSP, formatter) | `tinymist`, `typstyle` |
| `nixdev.lsp` | `listOf (enum …)` | `[ ]` | Language servers for the opencode LSP plane | `nixd`, `rust-analyzer`, `gopls`, `pyright`, `bash-language-server` |
| `nixdev.editors` | `listOf (enum …)` | `[ ]` | Graphical development editors | `zed`, `vscode`, `gnome-builder`, `qtcreator`, `intellij-idea-community-edition`, `pycharm` |

### Computed options

These are read-only and derived from the selections above.

| Option | Type | Default | Purpose |
|---|---|---|---|
| `nixdev.want` | `listOf attrs` | computed; `readOnly = true`, `internal = true` | Resolved catalogue entries; the contract a platform backend consumes |
| `nixdev.archPackages` | `listOf str` | computed `readOnly` | Selected tools as pacman package names, excluding AUR-only entries |
| `nixdev.aurPackages` | `listOf str` | computed `readOnly` | Selected tools that are AUR-only on Arch |
| `nixdev.unavailableOnNixos` | `listOf str` | computed `readOnly` | Selected tools with no nixpkgs equivalent (surfaced rather than dropped) |

On NixOS, selecting any `pythonLibraries` or `documents` entry requires exactly one interpreter
(chosen through `nixdev.python = [ "python" ];`); otherwise an assertion fails. Selecting
`stable-toolchain` and `rustup` together is not prevented by an assertion, but both provide the
same command names and are intended as mutually exclusive host choices.

## Tool catalogue

`lib/tools.nix` holds one entry per selectable key. `arch` is the pacman package name; `nixpkgs` is
the attribute path under a nixpkgs instance, or `null` where no equivalent exists. "AUR" marks
entries with `aur = true`, which are published through `nixdev.aurPackages` rather than
`nixdev.archPackages`.

| Group | Key | Arch | nixpkgs | Notes |
|---|---|---|---|---|
| `providers` | `gcp` | `google-cloud-cli` | `google-cloud-sdk` | AUR |
| `providers` | `aws` | `aws-cli-v2` | `awscli2` | |
| `providers` | `azure` | `azure-cli` | `azure-cli` | |
| `providers` | `cloudflare` | `wrangler` | `wrangler` | |
| `providers` | `hetzner` | `hcloud` | `hcloud` | |
| `providers` | `digitalocean` | `doctl` | `doctl` | |
| `providers` | `vultr` | `vultr-cli` | `vultr-cli` | |
| `providers` | `scaleway` | `scaleway-cli` | `scaleway-cli` | |
| `iac` | `opentofu` | `opentofu` | `opentofu` | |
| `iac` | `terragrunt` | `terragrunt` | `terragrunt` | |
| `iac` | `packer` | `packer` | `packer` | |
| `kubernetes` | `k9s` | `k9s` | `k9s` | |
| `kubernetes` | `kubectx` | `kubectx` | `kubectx` | |
| `kubernetes` | `helm` | `helm` | `kubernetes-helm` | |
| `kubernetes` | `helmfile` | `helmfile` | `helmfile` | |
| `kubernetes` | `minikube` | `minikube` | `minikube` | ships a `kubectl` shim |
| `kubernetes` | `kind` | `kind-bin` | `kind` | AUR |
| `storage` | `s3cmd` | `s3cmd` | `s3cmd` | |
| `observability` | `axiom` | `axiom-bin` | — | AUR; no nixpkgs equivalent |
| `languages` | `go` | `go` | `go` | |
| `languages` | `deno` | `deno` | `deno` | |
| `languages` | `bun` | `bun` | `bun` | |
| `languages` | `node` | `nodejs` | `nodejs` | |
| `languages` | `pnpm` | `pnpm` | `pnpm` | |
| `languages` | `yarn` | `yarn` | `yarn` | |
| `languages` | `npm-check-updates` | `npm-check-updates` | `npm-check-updates` | |
| `rust` | `stable-toolchain` | `rust` | `rustc` | NixOS override joins rustc, cargo, rustfmt, clippy, rust-analyzer |
| `rust` | `rustup` | `rustup` | `rustup` | |
| `rust` | `cargo-tauri` | `cargo-tauri` | `cargo-tauri` | |
| `rust` | `cargo-fuzz` | `cargo-fuzz` | `cargo-fuzz` | |
| `python` | `python` | `python` | `python3` | Python interpreter |
| `python` | `uv` | `uv` | `uv` | |
| `pythonLibraries` | `pyyaml` | `python-yaml` | `python3Packages.pyyaml` | Python module |
| `editors` | `zed` | `zed` | `zed-editor` | |
| `editors` | `vscode` | `visual-studio-code-bin` | `vscode` | AUR; unfree in nixpkgs |
| `editors` | `gnome-builder` | `gnome-builder` | `gnome-builder` | |
| `editors` | `qtcreator` | `qtcreator` | `qtcreator` | |
| `editors` | `intellij-idea-community-edition` | `intellij-idea-community-edition` | `jetbrains.idea-oss` | |
| `editors` | `pycharm` | `pycharm` | `jetbrains.pycharm` | AUR |
| `gitExtras` | `github-desktop` | `github-desktop` | `github-desktop` | NixOS `.desktop` entry corrected |
| `gitExtras` | `meld` | `meld` | `meld` | |
| `documents` | `pypdf` | `python-pypdf` | `python3Packages.pypdf` | Python module |
| `documents` | `pymupdf` | `python-pymupdf` | `python3Packages.pymupdf` | Python module |
| `documents` | `pdfplumber` | `python-pdfplumber` | `python3Packages.pdfplumber` | Python module; AUR; NixOS override |
| `documents` | `extract-msg` | `python-extract-msg` | `python3Packages.extract-msg` | Python module; AUR |
| `typst` | `tinymist` | `tinymist` | `tinymist` | |
| `typst` | `typstyle` | `typstyle` | `typstyle` | |
| `lsp` | `nixd` | `nixd` | `nixd` | AUR |
| `lsp` | `rust-analyzer` | `rust-analyzer` | `rust-analyzer` | |
| `lsp` | `gopls` | `gopls` | `gopls` | |
| `lsp` | `pyright` | `pyright` | `pyright` | |
| `lsp` | `bash-language-server` | `bash-language-server` | `bash-language-server` | |
| `build` | `gcc` | `gcc` | `gcc` | |
| `build` | `just` | `just` | `just` | |
| `build` | `mold` | `mold` | `mold` | |
| `build` | `ccache` | `ccache` | `ccache` | |
| `build` | `patchelf` | `patchelf` | `patchelf` | |
| `build` | `cmake` | `cmake` | `cmakeWithGui` | |
| `build` | `tidy` | `tidy` | `html-tidy` | |
| `build` | `protobuf` | `protobuf` | `protobuf` | |
| `build` | `linuxdeploy-appimage` | `linuxdeploy-appimage` | `linuxdeploy` | AUR |
| `build` | `buildah` | `buildah` | `buildah` | |

## Tiers

`lib/tiers.nix` defines named, fixed sets of tool keys. A tier is a shorthand for per-group
selections: the keys are merged with the options above and de-duplicated, and a host may add
single keys on top. Nothing is installed unless the host names a tier or a key.

| Tier | Groups and keys |
|---|---|
| `toolchains` | `python`: `python`, `uv`; `languages`: `go`, `node`, `bun`, `deno`; `build`: `gcc`, `just`, `cmake`, `patchelf` |
| `native-build` | `build`: `mold`, `ccache`, `protobuf`, `tidy`, `buildah`, `linuxdeploy-appimage`; `rust`: `cargo-tauri` |
| `web` | `languages`: `pnpm`, `yarn`, `npm-check-updates` |
| `lsp` | `lsp`: `nixd`, `rust-analyzer`, `gopls`, `pyright`, `bash-language-server`; `typst`: `tinymist`, `typstyle` |
| `python-libs` | `pythonLibraries`: `pyyaml`; `documents`: `pypdf`, `pymupdf`, `pdfplumber`, `extract-msg` |
| `gui` | `editors`: `zed`, `vscode`, `gnome-builder`, `qtcreator`, `pycharm`; `gitExtras`: `github-desktop`, `meld` |
| `cloud` | `providers`: all eight; `iac`: `opentofu`, `terragrunt`; `storage`: `s3cmd`; `observability`: `axiom` |
| `kubernetes` | `kubernetes`: `k9s`, `kubectx`, `helm`, `helmfile`, `kind`, `minikube` |
| `optional` | `iac`: `packer`; `editors`: `intellij-idea-community-edition`; `rust`: `cargo-fuzz` |

Every tool key belongs to exactly one tier, except the exclusive Rust floors `stable-toolchain` and
`rustup`, which belong to no tier and are chosen directly through `nixdev.rust`. `checks/tiers`
enforces that partition.

## Usage

### NixOS

```nix
{
  inputs.nixdev.url = "git+https://example.org/nixdev.git";

  outputs = { self, nixpkgs, nixdev, ... }: {
    nixosConfigurations.host-a = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nixdev.nixosModules.default
        {
          nixdev.tiers = [ "toolchains" "cloud" ];
          nixdev.rust = [ "stable-toolchain" ];
          nixdev.python = [ "python" ];
          nixdev.pythonLibraries = [ "pyyaml" ];
        }
      ];
    };
  };
}
```

Import `nixosModules.nixdev` instead of `nixosModules.default` to obtain only the resolved lists
and wire installation yourself.

### Arch / system-manager

`systemManagerModules.default` publishes the lists; the host's reconciler installs them.

```nix
{
  modules = [
    nixdev.systemManagerModules.default
    {
      nixdev.tiers = [ "toolchains" ];
      # Name of the consuming module's package options; connect your own reconciler here.
      nixarch.packages.pacman = config.nixdev.archPackages;
      nixarch.packages.aur = config.nixdev.aurPackages;
    }
  ];
}
```

### Cluster (nixidy)

The cluster module is used with the app grammar from `nixk3s`:

```nix
nixidy.lib.mkEnv {
  inherit pkgs;
  modules = [
    nixk3s.nixidyModules.apps
    nixdev.nixidyModules.default
    {
      nixidy.target.repository = "https://example.org/example-org/example-gitops.git";
      nixidy.target.branch = "main";

      nixdev.clusterPlatform = {
        namespace = "example-devtools";
        project = "example-swe";
      };

      nixdev.applications.example-snippets = {
        app = "bytestash";
        version = "0.0.0";
        createNamespace = true;
        exposure = "nb";
        slot = 40;
        scaling = "scale-to-zero";
        wake = "keda";
        state.data.hostPath = "/srv/example/state/snippets";
        credentials.secret = "example-snippets-env";
        credentials.keys.JWT_SECRET = "jwt-signing-key";
        probes.startup.failureThreshold = 60;
        resources.cpuLimit = "500m";
      };
    }
  ];
}
```

## The cluster plane

`lib/applications.nix` catalogues the developer tools that run in the cluster. It currently holds
two entries: `bytestash` (a snippet manager that writes one SQLite directory) and `cyberchef` (a
static data-transform workbench that writes nothing). Each entry records what is true of the
software everywhere: image, ports, state directory paths, environment, probe endpoints and
budgets, credential variable names, and the hardening classes it tolerates.

The declaration vocabulary and every guard come from the `nixk3s` consumer module
(`nixk3s.lib.mkConsumerModule`), not from this repository. This repository supplies the catalogue.
The terms exercised in `examples/` and `checks/` are:

| Term | Meaning | Observed values / default |
|---|---|---|
| `nixdev.clusterPlatform.namespace` | Namespace shared by the declarations | string |
| `nixdev.clusterPlatform.project` | nixidy project name | string |
| `nixdev.applications.<name>.app` | Catalogue entry to render | `bytestash`, `cyberchef` |
| `nixdev.applications.<name>.version` | Version used as the image tag; required | string |
| `nixdev.applications.<name>.image` | Full image reference; overrides the tag | string |
| `nixdev.applications.<name>.createNamespace` | Create the shared namespace; at most one workload may | boolean, default `false` |
| `nixdev.applications.<name>.exposure` | Cluster exposure mode | e.g. `nb`, `public` |
| `nixdev.applications.<name>.slot` | Unique routing slot | integer |
| `nixdev.applications.<name>.scaling` | Scaling mode | e.g. `scale-to-zero` |
| `nixdev.applications.<name>.wake` | Wake front for a sleeping workload | e.g. `keda` |
| `nixdev.applications.<name>.state.<dir>.hostPath` | Node path backing a catalogued directory | string |
| `nixdev.applications.<name>.state.<dir>.claim` | Claim backing a catalogued directory | string |
| `nixdev.applications.<name>.env` | Plain environment variables | attrs of strings |
| `nixdev.applications.<name>.credentials.secret` | Secret that delivers the catalogued variables | Secret name |
| `nixdev.applications.<name>.credentials.keys.<VAR>` | Secret key for a variable, when it differs from the variable name | string |
| `nixdev.applications.<name>.probes.<probe>.<field>` | Budget override for a probe the catalogue warrants | e.g. `failureThreshold` |
| `nixdev.applications.<name>.resources.cpuRequest` | CPU request | string |
| `nixdev.applications.<name>.resources.cpuLimit` | CPU limit | string |
| `nixdev.applications.<name>.resources.memoryRequest` | Memory request | string |
| `nixdev.applications.<name>.resources.memoryLimit` | Memory limit | string |
| `nixdev.applications.<name>.adopt` | Sync and diff server-side, taking over an existing object | boolean, default `false` |
| `nixdev.applications.<name>.harden` | Stamp the catalogue's hardening classes on the pod | boolean, default `true` |

The catalogue supplies each directory's path inside the container and the declaration supplies
what backs it; the catalogue supplies which probes exist and their paths, and the declaration may
override their budgets; the catalogue supplies the credential variable names, and the declaration
names the Secret. Backing a directory the tool does not write, naming a Secret for a tool that
reads no credential, or budgeting a probe the tool does not warrant is an evaluation error.

`adopt` is a declaration term, not a catalogue one: whether an object of that name already exists
is that cluster's history, not a property of the software.

## Checks and tests

`nix flake check` evaluates the `checks.x86_64-linux` outputs:

| Check | What it verifies |
|---|---|
| `tiers` | The tier catalogue is a true partition of the tool catalogue (except the Rust floors); selecting a tier resolves to exactly its keys; a key named both directly and through a tier is merged once; no tier selects a Rust floor |
| `backends` | Every catalogue entry resolves and evaluates against the pinned nixpkgs; the NixOS backend builds a working Python environment for host-level libraries, refuses libraries without an interpreter, warns about tools with no nixpkgs equivalent, and applies the stable-toolchain join and desktop-entry correction; the Arch backend publishes the correct pacman and AUR lists |
| `devshells` | Every project shell evaluates against the pinned nixpkgs and carries its declared name; the `python-ml` shell exports its library path |
| `rust-release-lib` | Offline proof of `lib.mkRustRelease` and `lib.mkRustupStableInstall`: path derivation, channel-manifest parsing, guard assertions, shell syntax validity, and rendered installer flags |
| `rust-release-producer` | Offline NixOS evaluation of `nixosModules.rust-release-producer`: a disabled configuration adds no service, timer or tmpfiles rule; minimal and full enabled configurations wire the state directories, environment, credential, bind paths and timer as declared |
| `rust-release-consumer` | Offline Home Manager evaluation of `homeManagerModules.rust-release-consumer`: a disabled configuration adds no user service or timer; minimal and full enabled configurations wire the environment, restart policy and timer as declared, and the generated update scripts pass shell syntax checks |
| `cluster-eval` | The example surface renders and resolves; an empty surface renders no apps; every guard refuses in both directions, with each guard's message asserted; warnings for scale-to-zero without a wake front and for declining hardening |
| `cluster-render` | Renders the example manifests and reads them back with `yq`: container ports, `Recreate` strategy, volumes and host path type, images, probes, security context, resources, secret references, Service type, adoption annotations, and the single rendered namespace |
| `cluster-parity` | Renders `examples/all/values.nix` through the cluster module and `examples/parity/grammar.nix` by hand through the grammar, then diffs the two trees byte for byte |

The catalogue-resolution and Python-environment validations formerly kept as manual recipes under `experiments/` live in `backends` and run in CI; there is no `experiments/` directory.

The checks use `nixidy` and the `nixk3s` grammar. The cluster checks read the example declarations
in `examples/all/values.nix`; all values in it are invented for the check.

Continuous integration is configured in `.ci/ccid.toml` and run through `.ci/run-cached.sh` by the
ccid runner. The `verify` job runs the `native` and `list` selectors on push to `main`, on pull
requests and on manual dispatch; the `heavy` job runs the `all-systems` selector on manual dispatch
only. The Forgejo workflows under `.forgejo/workflows/` are generated from that configuration.

## Scope

nixdev owns only the developer toolbox. Adjacent concerns are owned elsewhere, as recorded in the
catalogue:

- Terminal editors and terminal git tools (for example neovim, helix, lazygit, delta, git-lfs) are
  catalogued by nixsh; nixdev names graphical editors and graphical Git clients only.
- Git configuration belongs to nixarch or a user's dotfiles; nixdev installs binaries only.
- Shell furniture such as `direnv` and `jq`/`yq` is nixsh's.
- Database tooling of every kind belongs to nixdb.
- `rclone` belongs to nixcloud, which declares it when its cloud mounts are enabled.
- The Typst compiler, whose output a person reads, belongs to nixoffice; nixdev carries only the
  Typst LSP and formatter.
- Per-project language versions, dependencies and virtual environments belong to the project's own
  build files (`pyproject.toml`, `uv.lock`), not to a host-level declaration.

## Related repositories

- [nixk3s](https://github.com/corbet-nix/nixk3s-corbet-ch) provides the app grammar and the
  consumer-module factory used by the cluster plane; it is a flake input.
- [nixidy](https://github.com/arnarg/nixidy) is the renderer the cluster module defines into; it is
  a flake input used by the checks.
- nixarch consumes `nixdev.archPackages` and `nixdev.aurPackages` through its own pacman
  reconciler.

No sibling `nix*` repository lists nixdev as a flake input; it is consumed by composing one of its
modules into a host or cluster evaluation.

## Licence

Outbound licence is `MIT OR Apache-2.0`. See `LICENSE-MIT` and `LICENSE-APACHE`; every source file carries `SPDX-License-Identifier: MIT OR Apache-2.0`.
