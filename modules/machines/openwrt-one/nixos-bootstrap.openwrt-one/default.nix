{
  config,
  pkgs,
  lib,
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
in
{
  config = {
    system.build = {
      inherit nixosBootstrap;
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
