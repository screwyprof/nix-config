{
  description = "System configurations";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
    # The vetted VS Code, its extensions, and claude. Its `nixpkgs-vscode` and `nixpkgs-claude` inputs are what was vetted:
    # never make those two follow.
    nix-devx = {
      url = "github:screwyprof/nix-devx";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
      };
    };
    # Private. `git+https` signs in the way git does (`gh`), where `github:` would need a token in nix.conf. Only the
    # Mac's configuration uses it, so no other home has to be able to fetch it.
    devbox = {
      url = "git+https://github.com/screwyprof/devbox?ref=main";
      # Only devbox's VM uses this one, a folder in its repo. When a project overrides its `operator` input with this
      # flake, nix looks for that folder here and fails.
      inputs.addons.follows = "";
    };
    nix-colors.url = "github:misterio77/nix-colors";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew = {
      url = "github:zhaofengli-wip/nix-homebrew";
    };
    homebrew-core = {
      url = "github:Homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:Homebrew/homebrew-cask";
      flake = false;
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zimfw-nix = {
      url = "path:./pkgs/zimfw-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-themes = {
      url = "path:./pkgs/nix-themes";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nix-colors.follows = "nix-colors";
    };
  };

  outputs =
    { flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
