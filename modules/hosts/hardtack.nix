{
  inputs,
  ...
}:
{
  config = {
    flake.nixosConfigurations.hardtack = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = with inputs.self; [
        inputs.wsl.nixosModules.wsl
        inputs.home-manager.nixosModules.home-manager
        (moduleBuilders.nixos.developer {
          username = "kc";
          fullName = "Keaton Clark";
          email = "root@keatonclark.dev";
          isAdmin = true;
          publicKey = builtins.replaceStrings [ "\n" ] [ "" ] (builtins.readFile ../../assets/id_ed25519.pub);
        })
        ({ ... }: {
          config = {
            system = {
              stateVersion = "26.11";
            };
            home-manager = {
              useUserPackages = true;
              useGlobalPkgs = true;
              users.kc.home.stateVersion = "26.11";
            };
            nix.settings.experimental-features = [
              "nix-command"
              "flakes"
            ];
            wsl = {
              enable = true;
              defaultUser = "kc";
              ssh-agent.enable = true;
              usbip = {
                enable = true;
              };
            };
          };
        })
      ];
    };
  };
}
