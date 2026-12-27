{ inputs, self, ... }:
{
  flake.modules.nixos.openwrtOne =
    {
      lib,
      pkgs,
      config,
      ...
    }:
    {
      imports = [
        ./nixos-bootstrap.openwrt-one
      ];
      config = {
        nixpkgs = {
          hostPlatform = "aarch64-linux";
          overlays = [
            self.overlays.openwrtOne
          ];
        };
        boot = {
          kernelPackages = lib.mkDefault (pkgs.linuxPackagesFor pkgs.openwrtOneKernel);
          initrd = {
            includeDefaultModules = lib.mkDefault false;
            availableKernelModules = lib.mkForce [ ];
            kernelModules = lib.mkForce [ ];
          };
          loader = {
            generic-extlinux-compatible.enable = true;
            grub.enable = lib.mkForce false;
          };
        };
        hardware = {
          enableAllHardware = lib.mkForce false;
          deviceTree =
            let
              dtbName = "mt7981b-openwrt-one.dtb";
            in
            {
              name = lib.mkDefault "mediatek/${dtbName}";
              filter = lib.mkDefault dtbName;
            };
        };
        system.build.openwrtOneInstallBootLoader =
          let
            cfg = config.hardware.openwrtOne;
          in
          pkgs.writeShellApplication {
            name = "openwrt-one-install-bootloader";
            runtimeInputs = with pkgs; [
              coreutils
              gawk
              gnugrep
              mtdutils
            ];
            text = ''
              bl2_bin="${cfg.bl2}"
              fip_bin="${cfg.fip}"
              ${builtins.readFile ./openwrt-one-install-bootloader.sh}
            '';
          };
      };
      options.hardware.openwrtOne = {
        bl2 = lib.mkOption {
          type = lib.types.path;
          default = "${pkgs.openwrtOneArmTrustedFirmware}/bl2.img";
          description = "Path to the SPI-NAND/UBI BL2 image for OpenWrt One.";
        };
        fip = lib.mkOption {
          type = lib.types.path;
          default = "${pkgs.openwrtOneArmTrustedFirmware}/fip.bin";
          description = "Path to the SPI-NAND/UBI FIP image for OpenWrt One.";
        };
      };
    };

  flake.nixosConfigurations.openwrtOneTest = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.modules.nixos.openwrtOne
      inputs.disko.nixosModules.disko
      {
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

  perSystem =
    { system, ... }:
    {
      packages =
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            crossSystem.config = "aarch64-linux";
            overlays = [
              self.overlays.openwrtOne
            ];
          };
        in
        {
          inherit (pkgs) openwrtOneKernel openwrtOneUBoot openwrtOneArmTrustedFirmware;
        };
    };

  flake.overlays.openwrtOne = (
    final: prev:
    let
      openwrtSrc = prev.fetchFromGitHub {
        owner = "openwrt";
        repo = "openwrt";
        rev = "v25.12.6";
        hash = "sha256-BsZuOH7MP3x9W6upca9XV3AI71iVAuWM8hEXe7HZCYM=";
      };
    in
    {
      openwrtOneKernel = final.callPackage ./kernel.openwrt-one {
        inherit openwrtSrc;
      };
      openwrtOneUBoot = final.callPackage ./uboot.openwrt-one {
        inherit openwrtSrc;
      };
      openwrtOneArmTrustedFirmware = final.callPackage ./atf.openwrt-one.nix {
        inherit openwrtSrc;
      };
    }
  );
}
