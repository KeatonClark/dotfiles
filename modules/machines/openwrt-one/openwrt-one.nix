{ inputs, self, ... }:
let
  commonModule = { pkgs, lib, ... }: {
    config = {
      nixpkgs = {
        buildPlatform = "x86_64-linux";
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
      };
      hardware.enableAllHardware = lib.mkForce false;
      hardware.deviceTree =
        let
          dtbName = "mt7981b-openwrt-one.dtb";
        in
        {
          name = lib.mkDefault "mediatek/${dtbName}";
          filter = lib.mkDefault dtbName;
        };
    };
  };
in
{
  flake.modules.nixos.openwrtOne =
    {
      lib,
      pkgs,
      config,
      ...
    }:
    let
      cfg = config.hardware.openwrtOne;
      buildPkgs = pkgs.buildPackages;
      mtk-uartboot-args = lib.escapeShellArgs [
        "--aarch64"
        "--brom-load-baudrate"
        "115200"
        "--bl2-load-baudrate"
        "115200"
        "--payload"
        "${cfg.uartBootPackage}/bl2.bin"
        "--fip"
        "${cfg.uartBootPackage}/fip.bin"
      ];
      uartBootScript = buildPkgs.writeShellScriptBin "openwrt-one-uart-boot-script" ''
        set -euo pipefail

        if [ "$#" -lt 1 ]; then
          echo "Usage: $0 </dev/tty*>"
          exit 1
        fi

        echo "=== Starting mtk_uartboot ==="
        ${buildPkgs.mtk-uartboot}/bin/mtk_uartboot ${mtk-uartboot-args} --serial $1
        ${buildPkgs.minicom}/bin/minicom -D $1 -b 115200 
      '';
    in
    {
      imports = [
        commonModule
      ];
      options.hardware.openwrtOne = {
        uartBootPackage = lib.mkOption {
          type = lib.types.package;
          description = ''
            Package with bl2.bin and fip.bin used in the mtk_uartboot call.
          '';
          default = pkgs.openwrtOneArmTrustedFirmware.override { uartBoot = true; };
        };
      };
      config = {
        system.build = {
          inherit uartBootScript;
        };
        boot = {
          loader = {
            generic-extlinux-compatible.enable = true;
            grub.enable = lib.mkForce false;
          };
        };
      };
    };
  flake.nixosConfigurations.openwrtOneTest = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.modules.nixos.openwrtOne
    ];
  };
  flake.nixosConfigurations.openwrtOneInstaller = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      "${inputs.nixpkgs}/nixos/modules/installer/netboot/netboot-minimal.nix"
      commonModule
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
      openwrtOneKernel = final.callPackage ./kernel.openwrt-one.nix {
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
