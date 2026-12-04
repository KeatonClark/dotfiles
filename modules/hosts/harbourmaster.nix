{
  inputs,
  self,
  ...
}:
{
  flake.modules.nixos.harbourmaster = { config, modulesPath, ... }: {
    imports = [
      (modulesPath + "/virtualisation/proxmox-image.nix")
    ];

    config = {
      nixpkgs.hostPlatform = "x86_64-linux";
      system.stateVersion = "26.11";
      time.timeZone = "UTC";

      networking = {
        hostName = "harbourmaster";
        useNetworkd = true;
        firewall = {
          enable = true;
          interfaces.lan0 = {
            allowedUDPPorts = [ 67 ];  # DHCP server
            allowedTCPPorts = [ 22 ];
          };
        };
      };

      systemd.network.enable = true;

      systemd.network.links = {
        "10-wan" = {
          matchConfig.PermanentMACAddress = "bc:24:11:77:a4:49";
          linkConfig.Name = "wan";
        };
        "10-lan0" = {
          matchConfig.PermanentMACAddress = "bc:24:11:40:57:be";
          linkConfig.Name = "lan0";
        };
      };

      systemd.network.networks = {
        "10-wan" = {
          matchConfig.Name = "wan";
          networkConfig.DHCP = "ipv4";
          linkConfig.RequiredForOnline = "routable";
        };
        "20-lan0" = {
          matchConfig.Name = "lan0";
          address = [ "192.168.192.1/18" ];
          networkConfig = {
            DHCPServer = true;
            IPMasquerade = "ipv4";
          };
          dhcpServerConfig = {
            PoolOffset = 100;
            PoolSize = 150;
            DefaultLeaseTimeSec = 43200;
            DNS = [ "1.1.1.1" "9.9.9.9" ];
          };
          linkConfig.RequiredForOnline = "no";
        };
      };

      proxmox = {
        qemuConf = {
          cores = 4;
          memory = (1024 * 8);
          name = config.networking.hostName;
        };
        cloudInit.enable = false;
      };

      services.grafana = {
        enable = true;
        openFirewall = true;
        settings.security.secret_key = "SW2YcwTIb9zpOOhoPsMm";
        settings.server.http_port = 80;
        settings.server.http_addr = "0.0.0.0";
      };

      users.users.root.openssh.authorizedKeys.keys = [ self.publicKey ];

      services.getty.autologinUser = "root";
    };
  };

  flake.nixosConfigurations.harbourmaster = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.modules.nixos; [
      harbourmaster
    ];
  };
}
