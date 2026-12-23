{
  config,
  pkgs,
  lib,
  modulesPath,
  ...
}:
let
  inherit (lib)
    mkOption
    ;
  inherit (lib.types)
    path
    ;
  cfg = config.hardware.openwrtOne.nixosBootstrap;
  buildPkgs = pkgs.buildPackages;
  nixosBootstrap =
    let
      pythonEnv = buildPkgs.python3.withPackages (
        ps: with ps; [
          click
          pexpect
        ]
      );
      bootstrap-args = lib.escapeShellArgs [
        "--nixos-bootstrap-bl2"
        "${cfg.bl2}"
        "--nixos-bootstrap-bootloader-fip"
        "${cfg.fip}"
        "--nixos-bootstrap-kernel-fip"
        "${cfg.fit}"
      ];
    in
    buildPkgs.writeShellApplication {
      name = "nixos-bootstrap-script";
      runtimeInputs = with buildPkgs; [
        mtk-uartboot
      ];
      text = ''
        ${pythonEnv}/bin/python ${./openwrt-one-nixos-bootstrap.py} ${bootstrap-args} "$@"
        ${buildPkgs.minicom}/bin/minicom -D /dev/ttyACM0
      '';
    };
    openwrtOneArmTrustedFirmwareNixosBootstrap = pkgs.openwrtOneArmTrustedFirmware.override { nixosBootstrap = true; };
    bootstrapSystem = import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        "${modulesPath}/installer/netboot/netboot-minimal.nix"
        {
          nixpkgs.pkgs = pkgs;

          system.stateVersion = config.system.stateVersion;

          boot = {
            kernelPackages = pkgs.linuxPackagesFor pkgs.openwrtOneKernel;
            initrd = {
              includeDefaultModules = false;
              availableKernelModules = [ ];
              kernelModules = [ ];
            };
          };

          hardware.enableAllHardware = lib.mkForce false;

          networking = {
            hostName = "openwrt-one-bootstrap";
            useDHCP = lib.mkForce false;
            firewall.enable = false;
          };

          services.openssh = {
            enable = true;
            settings = {
              PermitRootLogin = lib.mkForce "yes";
              PermitEmptyPasswords = lib.mkForce "yes";
              PasswordAuthentication = lib.mkForce true;
            };
          };
          security.pam.services.sshd.allowNullPassword = true;
          users.users.root.initialHashedPassword = lib.mkForce "";

          nix = {
            enable = true;
            settings.experimental-features = [
              "nix-command"
              "flakes"
            ];
          };

          documentation.enable = false;
        }
      ];
    };
in
{
  config = {
    system.build = {
      inherit nixosBootstrap;
      nixosBootstrapSystem = bootstrapSystem.config.system.build;
    };
  };
  options.hardware.openwrtOne.nixosBootstrap = {
    bl2 = mkOption {
      type = path;
      default = "${openwrtOneArmTrustedFirmwareNixosBootstrap}/bl2.bin";
    };
    fip = mkOption {
      type = path;
      default = "${openwrtOneArmTrustedFirmwareNixosBootstrap}/fip.bin";
    };
    fit = mkOption {
      type = path;
      default = "";
    };
  };
}
