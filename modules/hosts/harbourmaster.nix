{
  inputs,
  self,
  ...
}:
{
  flake.modules.nixos.harbourmaster =
    {
      config,
      modulesPath,
      lib,
      ...
    }:
    {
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
          firewall = lib.mkForce {
            enable = true;
            allowedTCPPorts = [ ];
            allowedTCPPortRanges = [ ];
            allowedUDPPorts = [ ];
            allowedUDPPortRanges = [ ];
            interfaces = {
              lan0 = {
                allowedUDPPorts = [ 67 ];
                allowedTCPPorts = [
                  22
                  80
                ];
              };
              wan0 = lib.mkForce {
              };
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
            address = [ "192.168.192.1/20" ];
            networkConfig = {
              DHCPServer = false;
              IPMasquerade = "ipv4";
            };
            linkConfig.RequiredForOnline = "no";
          };
        };

        services.kea.dhcp4 = {
          enable = true;
          settings = {
            interfaces-config.interfaces = [ "lan0" ];
            lease-database = {
              type = "memfile";
              persist = true;
              name = "/var/lib/kea/dhcp4.leases";
            };
            valid-lifetime = 4000;
            renew-timer = 1000;
            rebind-timer = 2000;
            subnet4 = [
              {
                id = 1;
                subnet = "192.168.192.0/20";
                pools = [ { pool = "192.168.200.0 - 192.168.200.255"; } ];

                option-data = [
                  {
                    name = "routers";
                    data = "192.168.192.1";
                  }
                  {
                    name = "domain-name-servers";
                    data = "192.168.192.1, 1.1.1.1";
                  }
                  {
                    name = "domain-name";
                    data = "internal";
                  }
                ];
              }
            ];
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
          settings = {
            auth = {
              disable_login_form = true;
            };

            "auth.anonymous" = {
              enabled = true;
              org_name = "Main Org.";
              org_role = "Editor";
            };

            security.secret_key = "SW2YcwTIb9zpOOhoPsMm";

            server = {
              http_port = 80;
              http_addr = "192.168.192.1";
            };
          };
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
