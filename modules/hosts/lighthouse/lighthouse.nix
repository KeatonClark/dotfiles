{ inputs, self, ... }:
{
  flake.nixosConfigurations.lighthouse = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.modules.nixos.openwrtOne
      inputs.disko.nixosModules.disko
      {
        services.openssh.enable = true;
        networking.hostName = "lighthouse";
        users.users.root.openssh.authorizedKeys.keys = [ self.publicKey ];
        services.getty.autologinUser = "root";
        nixpkgs.buildPlatform = "x86_64-linux";
        disko.devices.disk.nvme = {
          device = "/dev/disk/by-id/nvme-SKHynix_HFM512GD3HX015N_FYB5N002213805412";
          type = "disk";
          content = {
            type = "gpt";
            partitions = {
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
      }
    ];
  };
}
