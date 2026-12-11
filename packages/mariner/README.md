# Mariner
A neovim config using nixvim

## Usage

### Try it out
```sh 
nix run github:KeatonClark/dotfiles#mariner
```

### Add the NixOS Module
```nix
# flake.nix
{
    inputs.mariner.url = "github:KeatonClark/dotfiles";
    inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    /* ... */
    outputs = inputs: { 
        nixosConfigurations = inputs.nixpkgs.lib.nixosSystem {
            modules = [
                inputs.mariner.modules.nixos.mariner
                /* ... */
            ];
        };
    };
}
```

### Add the Home Manager module
```nix
# flake.nix
{
    inputs.mariner.url = "github:KeatonClark/dotfiles";
    inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    /* ... */
    outputs = inputs: { 
        nixosConfigurations = inputs.nixpkgs.lib.nixosSystem {
            modules = [
                {
                    home-manager.users.${username}.imports = [
                        inputs.mariner.modules.homeManager.mariner
                    ];
                }
                /* ... */
            ];
        };
    };
}
```

[back](/README.md#packages)
