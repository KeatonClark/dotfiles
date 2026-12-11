{
  inputs,
  self,
  ...
}:
{
  flake.nixosConfigurations.harbourmaster = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.modules.nixos; [
      harbourmaster
      inputs.disko.nixosModules.default
      ({ pkgs, ... }: {
        nixpkgs.hostPlatform = "x86_64-linux";
        system.stateVersion = "26.11";

        networking = {
          hostName = "harbourmaster";
          domain = "internal";
        };

        users.users.root.openssh.authorizedKeys.keys = [ self.publicKey ];
        services.getty.autologinUser = "root";

        environment.systemPackages = with pkgs; [
          tcpdump
        ];

        boot.loader.systemd-boot.enable = true;

        disko.devices = {
          disk = {
            my-disk = {
              device = "/dev/disk/by-id/nvme-CT1000P3SSD8_24484CA5152D";
              type = "disk";
              content = {
                type = "gpt";
                partitions = {
                  ESP = {
                    type = "EF00";
                    size = "500M";
                    content = {
                      type = "filesystem";
                      format = "vfat";
                      mountpoint = "/boot";
                      mountOptions = [ "umask=0077" ];
                    };
                  };
                  root = {
                    size = "100%";
                    content = {
                      type = "filesystem";
                      format = "ext4";
                      mountpoint = "/";
                    };
                  };
                };
              };
            };
          };
        };

        harbourmaster = {
          vlans = {
            admin = {
              id = 2;
              ipv4 = "192.168.192.1/24";
              allowedTo = [
                "standard"
                "vpn"
                "iot"
              ];
              dhcp = {
                addrLow = "192.168.192.100";
                addrHigh = "192.168.192.200";
              };
            };
            standard = {
              id = 4;
              ipv4 = "192.168.194.1/24";
              allowedTo = [
                "vpn"
                "iot"
              ];
              dhcp = {
                addrLow = "192.168.194.100";
                addrHigh = "192.168.194.200";
              };
            };
            vpn = {
              id = 6;
              ipv4 = "192.168.196.1/24";
              allowedTo = [ ];
              dhcp = {
                addrLow = "192.168.196.100";
                addrHigh = "192.168.196.200";
              };
            };
            iot = {
              id = 8;
              ipv4 = "192.168.198.1/24";
              allowedTo = [ ];
              internet = false;
              dhcp = {
                addrLow = "192.168.198.100";
                addrHigh = "192.168.198.200";
              };
            };
          };
          firewall = {
            sshVlans = [
              "admin"
            ];
          };
          interfaces = {
            wan = {
              mac = "a8:b8:e0:06:e1:6b";
            };
            lans = {
              lan0 = {
                mac = "a8:b8:e0:06:e1:6c";
                vlans = [ "admin" ];
                untagged = "admin";
              };
              lan1 = {
                mac = "a8:b8:e0:06:e1:6d";
                vlans = [
                  "iot"
                  "vpn"
                  "standard"
                ];
                untagged = "standard";
              };
              lan2 = {
                mac = "a8:b8:e0:06:e1:6e";
                vlans = [
                  "iot"
                  "vpn"
                  "standard"
                ];
                untagged = "standard";
              };
            };
          };
        };
      })
    ];
  };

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
        ./dnsmasq.harbourmaster.nix
        ./firewall.harbourmaster.nix
        ./networking.harbourmaster.nix
        ./options.harbourmaster.nix
      ];

      config = {
        time.timeZone = "UTC";
        services.openssh = {
          openFirewall = lib.mkForce false;
          enable = true;
        };
      };
    };
}
