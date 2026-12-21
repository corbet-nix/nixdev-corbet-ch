# SPDX-License-Identifier: MIT OR Apache-2.0
#
# The tier catalogue: named, fixed sets of tool keys, so a host can pick a whole audience's worth of
# tools by one name instead of restating fifteen group lists.
#
# NOT A DEFAULT. A tier is selected explicitly (`nixdev.tiers = [ "toolchains" ];`) and is nothing
# but a shorthand for the per-group selections written out below; it adds no tool a host could not
# name itself, and a host can still add single keys on top. The rule "every tool is named by the
# operator" therefore still holds: the operator names a tier, and the tier names the tools.
#
# SHAPE. tier -> group -> keys. The group names are the TABLE names of lib/tools.nix (`providers`
# and `iac`, not the nested option paths `cloud.providers` / `cloud.iac`).
#
# PARTITION. Every key of lib/tools.nix belongs to exactly ONE tier (checks/tiers-partition.nix
# fails otherwise), so tiers never overlap and a newly catalogued tool cannot be left untiered. The
# only exemption is `floors`: mutually exclusive host choices that no tier may make for a host.
#
# SCOPE. nixdev is for developing software (and, in the cloud/kubernetes tiers, operating the
# infrastructure it runs on). The shell furniture every host with a human or an agent on it needs
# (git and its extras, jq/yq, editors in a terminal, direnv) is nixsh's; databases are nixdb's; CI
# machinery is nixci's. `toolchains` is the compilers and interpreters, whoever runs them: a
# developer, or a CI runner doing the same builds.
{
  tiers = {
    # What it takes to BUILD software: interpreters, compilers and package tools. The set a CI
    # runner calls by name (a CI runner's build agent) and what every workstation has; no
    # editor, cloud client or language server. A headless host that builds nothing takes none.
    toolchains = {
      python = [
        "python"
        "uv"
      ];
      languages = [
        "go"
        "node"
        "bun"
        "deno"
      ];
      build = [
        "gcc"
        "just"
        "cmake"
        "patchelf"
      ];
    };

    # Native-build ergonomics and packaging: linkers, caches, protocol compilers, container builds.
    native-build = {
      build = [
        "mold"
        "ccache"
        "protobuf"
        "tidy"
        "buildah"
        "linuxdeploy-appimage"
      ];
      rust = [ "cargo-tauri" ];
    };

    web = {
      languages = [
        "pnpm"
        "yarn"
        "npm-check-updates"
      ];
    };

    lsp = {
      lsp = [
        "nixd"
        "rust-analyzer"
        "gopls"
        "pyright"
        "bash-language-server"
      ];
      typst = [
        "tinymist"
        "typstyle"
      ];
    };

    # Host-level scripting libraries (PyYAML and the document parsers); everything else Python
    # belongs to the project's own pyproject.toml.
    python-libs = {
      pythonLibraries = [ "pyyaml" ];
      documents = [
        "pypdf"
        "pymupdf"
        "pdfplumber"
        "extract-msg"
      ];
    };

    # Graphical IDEs and GUI Git clients. PyCharm is the maintained unified JetBrains distribution
    # (its core stays free after the optional Pro trial); the standalone Community build ended after
    # 2025.2 and is only catalogued under `optional`.
    gui = {
      editors = [
        "zed"
        "vscode"
        "gnome-builder"
        "qtcreator"
        "pycharm"
      ];
      gitExtras = [
        "github-desktop"
        "meld"
      ];
    };

    # The operator's side of the toolbox: operating infrastructure rather than writing software.
    # Kept here until it is decided whether it earns a family of its own.
    cloud = {
      providers = [
        "gcp"
        "cloudflare"
        "scaleway"
        "aws"
        "azure"
        "digitalocean"
        "hetzner"
        "vultr"
      ];
      iac = [
        "opentofu"
        "terragrunt"
      ];
      # `s3cmd` has no relationship to nixcloud's rclone mounts. Axiom is a hosted log-analytics SaaS
      # with its own group (provisions nothing, stores no bucket objects), AUR-only on Arch.
      storage = [ "s3cmd" ];
      observability = [ "axiom" ];
    };

    # `minikube` ships a `kubectl` shim that shadows the real client, so this tier never belongs on
    # a host whose own kubectl must win (a cluster node).
    kubernetes = {
      kubernetes = [
        "k9s"
        "kubectx"
        "helm"
        "helmfile"
        "kind"
        "minikube"
      ];
    };

    # Catalogued but taken by no host today; kept in a tier so the partition stays complete.
    optional = {
      iac = [ "packer" ];
      editors = [ "intellij-idea-community-edition" ];
      rust = [ "cargo-fuzz" ];
    };
  };

  # Exclusive host choices, outside every tier. `stable-toolchain` and `rustup` provide the same
  # command names, so a host picks one (nixdev.rust).
  floors = {
    rust = [
      "stable-toolchain"
      "rustup"
    ];
  };
}
