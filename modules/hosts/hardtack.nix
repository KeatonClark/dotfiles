{
  inputs,
  self,
  ...
}:
{
  flake.modules.nixos.hardtack =
    { config, ... }:
    let
      username = "kc";
    in
    {
      imports =
        (with self.moduleBuilders.nixos; [
          (developer {
            inherit username;
            fullName = "Keaton Clark";
            email = "root@keatonclark.dev";
            isAdmin = true;
            publicKey = self.publicKey;
          })
        ])
        ++ (with inputs; [
          wsl.nixosModules.wsl
          home-manager.nixosModules.home-manager
        ]);

      config = {
        networking.hostName = "hardtack";
        nixpkgs.hostPlatform = "x86_64-linux";
        system.stateVersion = "26.11";
        time.timeZone = "America/Los_Angeles";
        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        home-manager = {
          useUserPackages = true;
          useGlobalPkgs = true;
          users.${username}.home.stateVersion = config.system.stateVersion;
        };

        wsl = {
          enable = true;
          defaultUser = username;
          ssh-agent.enable = true;
          usbip = {
            enable = true;
          };
        };
      };
    };

  flake.nixosConfigurations.hardtack = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.modules.nixos; [
      hardtack
    ];
  
  };
}
