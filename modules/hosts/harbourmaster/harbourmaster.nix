{
  inputs,
  self,
  ...
}:
{
  flake.nixosConfigurations.harbourmaster =
    let
      cfg = {
        vlans = {
          admin = {
            id = 2;
            ipv4 = {
              addr = "192.168.192.1";
              cidr = 24;
            };
            dhcp = {
              addrLow = "192.168.192.100";
              addrHigh = "192.168.192.200";
              mask = "255.255.255.0";
            };
          };
          standard = {
            id = 4;
            ipv4 = {
              addr = "192.168.194.1";
              cidr = 24;
            };
            dhcp = {
              addrLow = "192.168.194.100";
              addrHigh = "192.168.194.200";
              mask = "255.255.255.0";
            };
          };
          vpn = {
            id = 6;
            ipv4 = {
              addr = "192.168.196.1";
              cidr = 24;
            };
            dhcp = {
              addrLow = "192.168.196.100";
              addrHigh = "192.168.196.200";
              mask = "255.255.255.0";
            };
          };
          iot = {
            id = 8;
            ipv4 = {
              addr = "192.168.198.1";
              cidr = 24;
            };
            dhcp = {
              addrLow = "192.168.198.100";
              addrHigh = "192.168.198.200";
              mask = "255.255.255.0";
            };
          };
        };
        interfaces = {
          wan = {
            mac = "a8:b8:e0:06:e2:6b";
          };
          lan = {
            lan0 = {
              mac = "a8:b8:e0:06:e2:6c";
              vlans = [ "admin" ];
              untagged = "admin";
            };
            lan1 = {
              mac = "a8:b8:e0:06:e2:6d";
              vlans = [
                "iot"
                "vpn"
                "admin"
                "standard"
              ];
              untagged = "iot";
            };
            lan2 = {
              mac = "a8:b8:e0:06:e2:6e";
              vlans = [
                "iot"
                "vpn"
                "admin"
                "standard"
              ];
              untagged = "iot";
            };
          };
        };
      };
    in
    inputs.nixpkgs.lib.nixosSystem {
      specialArgs = { inherit cfg; };
      modules = with self.modules.nixos; [
        harbourmaster
      ];
    };

  flake.modules.nixos.harbourmaster =
    {
      config,
      modulesPath,
      lib,
      pkgs,
      cfg,
      ...
    }:
    {
      imports = [
        (modulesPath + "/virtualisation/proxmox-image.nix")
        ./dnsmasq.harbourmaster.nix
        ./vlan.harbourmaster.nix
      ];

      config = {
        nixpkgs.hostPlatform = "x86_64-linux";
        system.stateVersion = "26.11";
        time.timeZone = "UTC";

        environment.systemPackages = with pkgs; [
          tcpdump
        ];

        proxmox = {
          qemuConf = {
            cores = 4;
            memory = (1024 * 8);
            name = config.networking.hostName;
          };
          cloudInit.enable = false;
        };

        networking = {
          hostName = "harbourmaster";
          domain = "internal";
          useNetworkd = true;
          firewall = {
            enable = false;
            allowedTCPPorts = lib.mkForce [ ];
            allowedTCPPortRanges = lib.mkForce [ ];
            allowedUDPPorts = lib.mkForce [ ];
            allowedUDPPortRanges = lib.mkForce [ ];
            interfaces = {
              lan0 = {
                allowedTCPPorts = [
                  22
                  80
                ];
              };
              wan0 = lib.mkForce {
                allowedTCPPorts = [
                  22
                ];
              };
            };
          };
        };

        systemd.network.enable = true;
        systemd.network.networks = {
          "10-wan" = {
            matchConfig.Name = "wan";
            linkConfig.RequiredForOnline = "routable";
            networkConfig.DHCP = "ipv4";
          };
        };

        services.prometheus.exporters.node = {
          enable = true;
          port = 9100;
          enabledCollectors = [ "systemd" ];
          listenAddress = "127.0.0.1";
        };

        services.prometheus = {
          enable = true;
          port = 9090;
          listenAddress = "127.0.0.1";
          retentionTime = "30d";

          scrapeConfigs = [
            {
              job_name = "node";
              static_configs = [
                {
                  targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.node.port}" ];
                }
              ];
            }
            {
              job_name = "prometheus";
              static_configs = [
                {
                  targets = [ "127.0.0.1:${toString config.services.prometheus.port}" ];
                }
              ];
            }
          ];
        };

        services.grafana = {
          enable = true;
          openFirewall = true;
          settings = {
            analytics.reporting_enabled = false;
            auth.disable_login_form = true;
            users.allow_sign_up = false;

            "auth.anonymous" = {
              enabled = true;
              org_name = "Main Org.";
              org_role = "Admin";
            };

            security.secret_key = "SW2YcwTIb9zpOOhoPsMm";

            server = {
              http_port = 80;
              http_addr = "192.168.192.1";
            };
          };
          provision = {
            enable = true;
            dashboards.settings.providers =
              let
                rfmoz = pkgs.fetchFromGitHub {
                  owner = "rfmoz";
                  repo = "grafana-dashboards";
                  rev = "379822b9c49a10a3d42c3eec5ed8e6b24271c7bc";
                  sha256 = "sha256-FV7NiNXiPBMBGh/ptqxgOP6v1ADxArb2T6R2GaMOnZg=";
                };

                M0NsTeRRR = pkgs.fetchFromGitHub {
                  owner = "M0NsTeRRR";
                  repo = "grafana-dashboards";
                  rev = "cdca86c6dc42dbc637365f64b66365c6cd7d459a";
                  sha256 = "sha256-mwp7m3YCfDKxQaMFOyHmTgX913xjgL+Al5mAd2Ovqsw=";
                };

                dashboardDir = pkgs.runCommand "grafana-dashboards" { } ''
                  mkdir -p $out
                  cp ${rfmoz}/prometheus/node-exporter-full.json $out/node-exporter-full.json
                  sed 's/''${DS_PROMETHEUS}/Prometheus/g' ${M0NsTeRRR}/dashboards/kea_dhcp.json > $out/kea_dhcp.json
                '';
              in
              [
                {
                  name = "Dashboards";
                  options.path = dashboardDir;
                }
              ];
            datasources.settings.datasources = [
              {
                name = "Prometheus";
                type = "prometheus";
                access = "proxy";
                url = "http://127.0.0.1:${toString config.services.prometheus.port}";
                isDefault = true;
              }
            ];
          };
        };

        users.users.root.openssh.authorizedKeys.keys = [ self.publicKey ];

        services.getty.autologinUser = "root";
      };
    };

}
