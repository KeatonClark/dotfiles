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
      pkgs,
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

        services.prometheus.exporters.kea = {
          enable = true;
          port = 9547;
          listenAddress = "127.0.0.1";
          controlSocketPaths = [ "/run/kea/dhcp4.sock" ];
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
            control-socket = {
              socket-type = "unix";
              socket-name = "/run/kea/dhcp4.sock";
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
              job_name = "kea";
              static_configs = [
                {
                  targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.kea.port}" ];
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

  flake.nixosConfigurations.harbourmaster = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.modules.nixos; [
      harbourmaster
    ];
  };
}
