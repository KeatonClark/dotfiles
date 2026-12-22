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
      nixosBootstrapScript =
        let
          pythonEnv = buildPkgs.python3.withPackages (
            ps: with ps; [
              click
              pexpect
            ]
          );
          bootstrap-args = lib.escapeShellArgs [
            "--nixos-bootstrap-bl2"
            "${cfg.nixosBootstrapPackage}/bl2.bin"
            "--nixos-bootstrap-fip"
            "${cfg.nixosBootstrapPackage}/fip.bin"
          ];
        in
        buildPkgs.writeShellApplication {
          name = "nixos-bootstrap-script";
          runtimeInputs = with buildPkgs; [
            mtk-uartboot
          ];
          text = ''
            ${pythonEnv}/bin/python ${./openwrt-one-nixos-bootstrap.py} ${bootstrap-args} "$@"
          '';
        };
    in
    {
      imports = [
        commonModule
      ];
      options.hardware.openwrtOne = {
        nixosBootstrapPackage = lib.mkOption {
          type = lib.types.package;
          description = ''
            Package with bl2.bin and fip.bin used in the mtk_uartboot call.
          '';
          default = pkgs.openwrtOneArmTrustedFirmware.override { nixosBootstrap = true; };
        };
      };
      config = {
        system.build = {
          inherit nixosBootstrapScript;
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
