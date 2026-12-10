{
  inputs,
  self,
  ...
}:
{
  flake.nixosConfigurations.harbourmaster = inputs.nixpkgs.lib.nixosSystem {
    modules = with self.modules.nixos; [
      harbourmaster
      {
        nixpkgs.hostPlatform = "x86_64-linux";
        system.stateVersion = "26.11";

        users.users.root.openssh.authorizedKeys.keys = [ self.publicKey ];
        services.getty.autologinUser = "root";

        environment.systemPackages = with pkgs; [
          tcpdump
        ];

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
            sshVlans = [ "admin" "iot" ];
          };
          interfaces = {
            wan = {
              mac = "a8:b8:e0:06:e2:6b";
            };
            lans = {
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
      }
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
        (modulesPath + "/virtualisation/proxmox-image.nix")
        ./dnsmasq.harbourmaster.nix
        ./firewall.harbourmaster.nix
        ./networking.harbourmaster.nix
        ./options.harbourmaster.nix
      ];

      config = {
        time.timeZone = "UTC";
        services.openssh.openFirewall = lib.mkForce false;

        proxmox = {
          qemuConf = {
            cores = 4;
            memory = (1024 * 8);
            name = config.networking.hostName;
          };
          cloudInit.enable = false;
        };
      };
    };
}
