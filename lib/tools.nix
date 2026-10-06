# SPDX-License-Identifier: MIT OR Apache-2.0
#
# The tool catalogue: one entry per selectable tool, naming it on each platform.
#
# WHY A TABLE AND NOT ROLES. nixdesktop declares *roles* ("a file manager") because desktop
# components are interchangeable — thunar and nautilus fill the same slot. Dev tools are not like
# that: `opentofu` is not "an IaC implementation you might swap for another", it is the thing you
# asked for by name. So the indirection here is narrower and honest about it — a selection resolves
# to a package NAME, and the only thing that varies by platform is that name.
#
# `arch` is the pacman package. `nixpkgs` is the attribute under a nixpkgs instance, or `null`
# where no equivalent exists (AUR-only builds, vendor binaries with no nixpkgs derivation). A null
# is not an oversight — it is the module telling a NixOS consumer that this selection cannot be
# satisfied there, which is better than silently installing nothing.
#
# `nixpkgsDesktop` (optional, `{ file, entry }`) states what a tool's `.desktop` entry must say on
# the NixOS plane. Both planes are supposed to deliver the same tool, and occasionally they
# disagree about the MENU rather than the binary: `github-desktop`'s nixpkgs entry carries no
# `Categories=` line at all where Arch's says `Development;`, so the identical application files
# under a different heading depending which machine it is on. That is not a launcher's problem to
# work around — it is an incomplete declaration, and it belongs here where the tool is declared.
#
# The WHOLE entry is stated, not a patch of selected keys: patching means `sed` over values this
# file supplies, and an entry that inherits unnamed keys from upstream can drift the moment
# upstream edits them — the exact silent divergence this field exists to end. The Arch backend
# ignores the field entirely; Arch already ships these correctly, which is how the disagreement
# becomes visible in the first place. Same field, same shape, as nixsh's own catalogue.
#
{ ... }:
{
  # ── Cloud provider CLIs ─────────────────────────────────────────────────────────────────────
  providers = {
    gcp = {
      arch = "google-cloud-cli";
      nixpkgs = "google-cloud-sdk";
      aur = true;
    };
    aws = {
      arch = "aws-cli-v2";
      nixpkgs = "awscli2";
    };
    azure = {
      arch = "azure-cli";
      nixpkgs = "azure-cli";
    };
    cloudflare = {
      arch = "wrangler";
      nixpkgs = "wrangler";
    };
    hetzner = {
      arch = "hcloud";
      nixpkgs = "hcloud";
    };
    digitalocean = {
      arch = "doctl";
      nixpkgs = "doctl";
    };
    vultr = {
      arch = "vultr-cli";
      nixpkgs = "vultr-cli";
    };
    scaleway = {
      arch = "scaleway-cli";
      nixpkgs = "scaleway-cli";
    };
  };

  # ── Infrastructure as code ──────────────────────────────────────────────────────────────────
  iac = {
    # The binary is `tofu`; the package is `opentofu` on both channels.
    opentofu = {
      arch = "opentofu";
      nixpkgs = "opentofu";
    };
    terragrunt = {
      arch = "terragrunt";
      nixpkgs = "terragrunt";
    };
    packer = {
      arch = "packer";
      nixpkgs = "packer";
    };
  };

  # ── Kubernetes CLIENT tooling ───────────────────────────────────────────────────────────────
  # Deliberately clients only. Running a cluster is nixk3s's job; this is what you type at one.
  kubernetes = {
    k9s = {
      arch = "k9s";
      nixpkgs = "k9s";
    };
    kubectx = {
      arch = "kubectx";
      nixpkgs = "kubectx";
    };
    helm = {
      arch = "helm";
      nixpkgs = "kubernetes-helm";
    };
    helmfile = {
      arch = "helmfile";
      nixpkgs = "helmfile";
    };
    minikube = {
      arch = "minikube";
      nixpkgs = "minikube";
    };
    kind = {
      arch = "kind-bin";
      nixpkgs = "kind";
      aur = true;
    };
  };

  # ── Remote object storage ───────────────────────────────────────────────────────────────────
  # `rclone` is NOT here. It belongs to nixcloud (github:corbet-nix/nixcloud-corbet-ch), which
  # declares its own `pkgs.rclone` wherever `nixcloud.enable = true` -- the same package its FUSE
  # mount units already invoke by store path. Do not re-add it to this table.
  storage = {
    s3cmd = {
      arch = "s3cmd";
      nixpkgs = "s3cmd";
    };
  };

  # ── Observability / log-analytics CLIs ──────────────────────────────────────────────────────
  # NOT `providers`: that group is cloud infrastructure you PROVISION -- compute, storage, network
  # primitives -- via gcp/aws/azure/etc. Axiom is a hosted log-analytics SaaS you QUERY and stream
  # data into; nothing here provisions a resource, so it does not belong beside gcp/aws just
  # because both happen to be reached by an API key against a cloud vendor.
  # NOT `storage`: that group is remote OBJECT storage clients (s3cmd). Axiom stores structured
  # log/event datasets, not objects, and is never addressed by bucket/key.
  # NOT a database tool of any kind: every one of those -- the wire shells, the multi-engine
  # command lines and the local FILE inspectors alike -- is catalogued in nixdb
  # (github:corbet-nix/nixdb-corbet-ch), the repository whose subject is databases. Axiom has no
  # database at either end: it is a remote SaaS query surface over log/event datasets. Hence its
  # own group.
  observability = {
    # Axiom's own CLI (github.com/axiomhq/cli): query, stream, and manage datasets on the hosted
    # axiom.co log-analytics platform. AUR-only -- checked three ways on 2026-08-07: `pacman -Si
    # axiom-bin` finds it in none of this host's configured repos (core/extra/multilib nor any of
    # the cachyos/cachyos-v3/cachyos-core-v3/cachyos-extra-v3 CachyOS repos); archlinux.org's
    # package search returns zero results, so no Arch-family repository carries it under any
    # name; the AUR RPC finds it (PackageBase `axiom-bin`, URL axiom.co, description "Powerful
    # log analytics from the comfort of your command-line", maintainer axiomautomation). `aur =
    # true` is therefore the whole answer -- unlike nixagent's `claude-code` entry, no
    # `archRepoOn` lift applies, because no derivative's own repository resolves this name today.
    # No nixpkgs derivation exists either, checked by force-evaluating the full top-level
    # attribute set (27707 names, nothing matching `axiom` in any case).
    axiom = {
      arch = "axiom-bin";
      nixpkgs = null;
      aur = true;
    };
  };

  # ── Language toolchains ─────────────────────────────────────────────────────────────────────
  languages = {
    go = {
      arch = "go";
      nixpkgs = "go";
    };
    deno = {
      arch = "deno";
      nixpkgs = "deno";
    };
    bun = {
      arch = "bun";
      nixpkgs = "bun";
    };
    node = {
      arch = "nodejs";
      nixpkgs = "nodejs";
    };
    pnpm = {
      arch = "pnpm";
      nixpkgs = "pnpm";
    };
    yarn = {
      arch = "yarn";
      nixpkgs = "yarn";
    };
    # Not a runtime or a package manager -- it rewrites the version RANGES in package.json
    # itself, reporting and applying updates beyond what the declared ranges already allow.
    # That is the reason to reach for it over `npm outdated`/`pnpm outdated`, which only report
    # within the ranges you already wrote. Filed here beside node/pnpm/yarn anyway: it is the
    # same Node-ecosystem workflow tool, not a separate class this table has a home for.
    npm-check-updates = {
      arch = "npm-check-updates";
      nixpkgs = "npm-check-updates";
    };
  };

  # ── Rust ───────────────────────────────────────────────────────────────────────────────────
  rust = {
    # A complete stable host floor. On Arch the `rust` package already supplies rustc, cargo,
    # rustfmt and Clippy; on NixOS those are separate derivations, so expose one joined package
    # with the compiler, Cargo, formatter, linter, and language server together.
    stable-toolchain = {
      arch = "rust";
      nixpkgs = "rustc";
      nixpkgsOverride =
        pkgs:
        pkgs.symlinkJoin {
          name = "rust-stable-toolchain-${pkgs.rustc.version}";
          paths = with pkgs; [
            rustc
            cargo
            rustfmt
            clippy
            rust-analyzer
          ];
        };
    };
    # Keep rustup as the alternative for hosts that need per-project pinned or nightly compilers.
    # A host selects this OR stable-toolchain: both provide the same command names.
    rustup = {
      arch = "rustup";
      nixpkgs = "rustup";
    };
    cargo-tauri = {
      arch = "cargo-tauri";
      nixpkgs = "cargo-tauri";
    };
  };

  # ── Python ─────────────────────────────────────────────────────────────────────────────────
  # The host-level floor: an interpreter plus uv. Project pyproject.toml and uv.lock files own
  # every dependency, virtual environment, Python version, and Python CLI beyond these two.
  python = {
    # `pythonInterpreter` lets the NixOS backend replace the bare interpreter with one environment
    # containing every explicitly selected host library. Merely adding `python3Packages.<name>` to
    # `environment.systemPackages` puts files in the system closure but does NOT put their
    # site-packages directory on Python's import path.
    python = {
      arch = "python";
      nixpkgs = "python3";
      pythonInterpreter = true;
    };
    uv = {
      arch = "uv";
      nixpkgs = "uv";
    };
  };

  # ── Shared Python libraries ────────────────────────────────────────────────────────────────
  # These are deliberate host capabilities used by operator scripts across repositories. They
  # are NOT a substitute for project pyproject.toml/uv.lock dependencies. `pythonModule` is a
  # backend contract: Arch installs the distro package into its system interpreter, while NixOS
  # assembles the selected modules with the selected interpreter through `python.withPackages`.
  pythonLibraries = {
    pyyaml = {
      arch = "python-yaml";
      nixpkgs = "python3Packages.pyyaml";
      pythonModule = true;
    };
  };

  # ── Editors ─────────────────────────────────────────────────────────────────────────────────
  # Named, never defaulted. Editor choice is the most personal selection in this table and there
  # is no house pick -- an empty selection is the correct state for a machine whose owner has not
  # said. Listed here only so the choice is declared rather than hand-installed and forgotten.
  #
  # `emacs` is NOT here: it moved to nixsh's `edit` group as `emacs-nox`. Two separate reasons, and
  # the second is the one that decides it. The package was wrong -- nixpkgs' `emacs` and Arch's
  # `emacs` are both the GTK-linked build, which is not what a terminal Emacs user wants and which
  # CONFLICTS with `emacs-nox` in pacman, so the two can never be installed side by side. And
  # `emacs-nox` has no display mode AT ALL, which is exactly nixsh's own stated placement test
  # ("does the tool have a display mode, and is that its DEFAULT? no -> nixsh"), putting it beside
  # neovim, helix and nano rather than beside the IDEs below.
  # `neovim` and `helix` are NOT here, by this same group's own display-mode test above: neither
  # has a display mode at all, so both are catalogued in nixsh's `edit` group, not this one. Only
  # graphical development editors belong in this table.
  editors = {
    zed = {
      arch = "zed";
      nixpkgs = "zed-editor";
    };
    # Microsoft's official distribution, deliberately selected because its licence permits the
    # Visual Studio Marketplace and Microsoft-only integrations. It is AUR-only on Arch and
    # unfree in nixpkgs; consumers must enable those package policies explicitly.
    vscode = {
      arch = "visual-studio-code-bin";
      nixpkgs = "vscode";
      aur = true;
    };
    gnome-builder = {
      arch = "gnome-builder";
      nixpkgs = "gnome-builder";
    };
    qtcreator = {
      arch = "qtcreator";
      nixpkgs = "qtcreator";
    };
    # JetBrains' Community aliases in nixpkgs are a trap: they THROW after the upstream products
    # were unified, so an attribute-existence check can pass while a real system build fails.
    #
    # This is the class of error `lib.hasAttrByPath` cannot see: a throwing alias IS present as an
    # attribute, so modules/nixos.nix's own `resolves` guard passes it and the failure only appears
    # when a consumer force-evaluates its whole system closure. Verified by force-evaluation, not
    # by existence, against nixpkgs 38a4887411571457d700c51c64a6e49ead2ed5ab.
    #
    # IntelliJ's open-source build remains a distinct selection. PyCharm does not: 2025.2 was the
    # final standalone Community Edition, and current PyCharm is one distribution whose core
    # remains free while Pro features are subscription-gated. Use that maintained upstream binary
    # on both platforms: the AUR package downloads it on Arch and nixpkgs exposes it directly.
    intellij-idea-community-edition = {
      arch = "intellij-idea-community-edition";
      nixpkgs = "jetbrains.idea-oss";
    };
    pycharm = {
      arch = "pycharm";
      nixpkgs = "jetbrains.pycharm";
      aur = true;
    };
  };

  # ── git beyond git ──────────────────────────────────────────────────────────────────────────
  # NOT git config: that is nixarch's home/dev.nix, which owns the settings. This is binaries.
  #
  # `lazygit` and `delta` are NOT here, by the editors group's own display-mode test above: neither
  # has a display mode at all, so both are catalogued in nixsh's `git`/`core` groups, not this one.
  gitExtras = {
    lfs = {
      arch = "git-lfs";
      nixpkgs = "git-lfs";
    };
    filter-repo = {
      arch = "git-filter-repo";
      nixpkgs = "git-filter-repo";
    };
    crypt = {
      arch = "git-crypt";
      nixpkgs = "git-crypt";
    };
    transcrypt = {
      arch = "transcrypt";
      nixpkgs = "transcrypt";
      aur = true;
    };
    github-desktop = {
      arch = "github-desktop";
      nixpkgs = "github-desktop";
      # nixpkgs' entry carries NO `Categories=` line at all; Arch's says `Development;`. So the
      # same application files under "Development" on one machine and under whatever a launcher
      # calls its uncategorised bucket on the next -- which is how it was found, sitting in
      # "Other" on the NixOS host and in Code on the two Arch ones.
      #
      # Transcribed from the nixpkgs entry with the missing line added, so nothing else about it
      # changes. `Exec` is nixpkgs' own (`github-desktop %u`), NOT Arch's absolute /usr/bin path,
      # because this correction only ever applies to the nixpkgs package.
      nixpkgsDesktop = {
        file = "github-desktop.desktop";
        entry = {
          Type = "Application";
          Name = "GitHub Desktop";
          Comment = "Focus on what matters instead of fighting with Git";
          Exec = "github-desktop %u";
          Icon = "github-desktop";
          Terminal = "false";
          Categories = "Development;RevisionControl;";
          MimeType = "x-scheme-handler/x-github-client;x-scheme-handler/x-github-desktop-auth;x-scheme-handler/x-github-desktop-dev-auth;";
        };
      };
    };
    # A graphical three-way diff/merge tool -- filed here rather than under `editors` because what
    # you reach for it FOR is `git difftool` / `git mergetool`, the same slot `delta` above fills
    # for reading a diff. It resolves a conflict; it is not where you write code.
    meld = {
      arch = "meld";
      nixpkgs = "meld";
    };
  };

  # ── Document processing LIBRARIES ───────────────────────────────────────────────────────────
  # Here rather than in nixoffice, by that module's own test: you script against these, you never
  # look at them. A PDF you read is office; a PDF you parse is dev, and the same file can be both
  # depending on who opens it.
  documents = {
    pypdf = {
      arch = "python-pypdf";
      nixpkgs = "python3Packages.pypdf";
      pythonModule = true;
    };
    pymupdf = {
      arch = "python-pymupdf";
      nixpkgs = "python3Packages.pymupdf";
      pythonModule = true;
    };
    pdfplumber = {
      arch = "python-pdfplumber";
      nixpkgs = "python3Packages.pdfplumber";
      aur = true;
      pythonModule = true;
      nixpkgsOverride =
        pkgs:
        pkgs.python3Packages.pdfplumber.override {
          pandas-stubs = pkgs.python3Packages.pandas-stubs.overridePythonAttrs (_: {
            doCheck = false;
            pythonImportsCheck = [ ];
          });
        };
    };
    extract-msg = {
      arch = "python-extract-msg";
      nixpkgs = "python3Packages.extract-msg";
      aur = true;
      pythonModule = true;
    };
  };

  # ── Typst tooling ───────────────────────────────────────────────────────────────────────────
  # The LSP and the formatter, NOT the typst compiler itself -- that renders something a person
  # reads, so it lives in nixoffice. Editor plumbing stays here.
  typst = {
    tinymist = {
      arch = "tinymist";
      nixpkgs = "tinymist";
    };
    typstyle = {
      arch = "typstyle";
      nixpkgs = "typstyle";
    };
  };

  # ── Language servers ──────────────────────────────────────────────────────────────────────
  # The LSP servers opencode's built-in `lsp` plane drives, for the languages this fleet
  # actually works in. Each entry names the opencode server id it satisfies, because that --
  # not the package name -- is what decides whether opencode starts it: a binary on PATH that
  # opencode recognises for no extension never runs.
  #
  # Only servers opencode CANNOT fetch itself belong here. Half its catalogue auto-installs
  # (clangd, lua-ls, terraform, yaml-ls, ... -- `OPENCODE_DISABLE_LSP_DOWNLOAD` is deliberately
  # NOT set, so those keep self-provisioning as fallback), and typescript/eslint resolve from
  # each project's own dependencies by design -- a host-level copy would satisfy neither
  # opencode's detection nor this repo's rule that project dependencies live with the project.
  # What remains is what opencode needs a host to provide as a command. Verified 2026-09-04:
  # every `arch` name against archlinux.org + the AUR RPC + `pacman -Si` on CachyOS, every
  # `nixpkgs` name by force-evaluating the derivation's `name` at nixpkgs-unstable HEAD
  # (existence alone cannot tell a live attribute from a rename-to-throw).
  lsp = {
    # opencode server `nixd`, extensions .nix. THE fleet language -- host files, modules and
    # checks are all nix. AUR-only on Arch (upstream Arch packages no nixd; `nixd` 2.9.2-1,
    # current with nixpkgs' nixd-2.9.2), a top-level derivation on NixOS.
    nixd = {
      arch = "nixd";
      nixpkgs = "nixd";
      aur = true;
    };
    # opencode server `rust`, extensions .rs. Needs the `rust-analyzer` command: present on
    # NixOS inside this repo's own stable-toolchain join, an `extra` package of its own on
    # Arch (the `rust` package ships only the proc-macro helper lib, NOT the command -- no
    # file conflict selecting both). The entry is what makes it deterministic on all three
    # hosts rather than a `rustup component add` accident.
    rust-analyzer = {
      arch = "rust-analyzer";
      nixpkgs = "rust-analyzer";
    };
    # opencode server `gopls`, extensions .go. The documented requirement is the `go` command
    # (already selected via `languages`), but the server binary itself is declared too rather
    # than left to opencode's own `go install`: deterministic, offline-safe, auditable.
    gopls = {
      arch = "gopls";
      nixpkgs = "gopls";
    };
    # opencode server `pyright`, extensions .py/.pyi. The documented requirement is an
    # installed `pyright`; the host provides the command, projects keep their own type-check
    # configuration where it belongs.
    pyright = {
      arch = "pyright";
      nixpkgs = "pyright";
    };
    # opencode server `bash`, extensions .sh/.bash/.zsh/.ksh. opencode would auto-install
    # bash-language-server on first use, but the fleet's installers and reconciler scripts ARE
    # shell -- so the server is a first-class host capability, not a lazily fetched one.
    bash-language-server = {
      arch = "bash-language-server";
      nixpkgs = "bash-language-server";
    };
  };

  # ── Build/dev ergonomics ────────────────────────────────────────────────────────────────────
  build = {
    gcc = {
      arch = "gcc";
      nixpkgs = "gcc";
    };
    just = {
      arch = "just";
      nixpkgs = "just";
    };
    mold = {
      arch = "mold";
      nixpkgs = "mold";
    };
    ccache = {
      arch = "ccache";
      nixpkgs = "ccache";
    };
    patchelf = {
      arch = "patchelf";
      nixpkgs = "patchelf";
    };
    # Arch's cmake package includes cmake-gui. nixpkgs splits that frontend into
    # cmakeWithGui, so select the GUI-enabled derivation to keep the capability
    # identical across platforms.
    cmake = {
      arch = "cmake";
      nixpkgs = "cmakeWithGui";
    };
    tidy = {
      arch = "tidy";
      nixpkgs = "html-tidy";
    };
    protobuf = {
      arch = "protobuf";
      nixpkgs = "protobuf";
    };
    linuxdeploy-appimage = {
      arch = "linuxdeploy-appimage";
      nixpkgs = "linuxdeploy";
      aur = true;
    };
    buildah = {
      arch = "buildah";
      nixpkgs = "buildah";
    };
    direnv = {
      arch = "direnv";
      nixpkgs = "direnv";
    };
  };
}
