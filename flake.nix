{
  description = "System Configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim.url = "github:nix-community/nixvim";
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      treefmt-nix,
      flake-parts,
      import-tree,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
      ];
      imports = [
        treefmt-nix.flakeModule
        flake-parts.flakeModules.modules
        (import-tree.filter (file: builtins.match ".+\\..+\\.nix" file == null) ./modules)
        ./packages/mariner
      ];
      perSystem = { pkgs, system, ... }: {
        treefmt = {
          programs.nixfmt.enable = true;
          programs.actionlint.enable = true;
          programs.black.enable = true;
          programs.isort.enable = true;
          programs.shfmt.enable = true;
        };
      };
    };
}
