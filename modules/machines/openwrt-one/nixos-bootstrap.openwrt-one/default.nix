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
        "--nixos-bootstrap-fip"
        "${cfg.fip}"
        "--nixos-bootstrap-fit"
        "${cfg.fit}"
        "--disko-script"
        "${config.system.build.diskoScript}"
        "--nixos-system"
        "${config.system.build.toplevel}"
        "--install-bootloader"
        "${config.system.build.openwrtOneInstallBootLoader}"
      ];
    in
    buildPkgs.writeShellApplication {
      name = "nixos-bootstrap-script";
      runtimeInputs = with buildPkgs; [
        mtk-uartboot
        busybox
        openssh
        sshpass
        nixos-anywhere
      ];
      text = ''
        ${pythonEnv}/bin/python ${./openwrt-one-nixos-bootstrap.py} ${bootstrap-args} "$@"
      '';
    };
  openwrtOneArmTrustedFirmwareNixosBootstrap = pkgs.openwrtOneArmTrustedFirmware.override {
    nixosBootstrap = true;
  };
  bootstrapSystem = import "${pkgs.path}/nixos/lib/eval-config.nix" {
    system = null;
    modules = [
      "${modulesPath}/installer/netboot/netboot.nix"
      "${modulesPath}/profiles/minimal.nix"
      {
        nixpkgs.pkgs = pkgs;

        system.stateVersion = config.system.stateVersion;
        services.getty.autologinUser = "root";
        boot = {
          kernelPackages = pkgs.linuxPackagesFor (
            pkgs.openwrtOneKernel.override { nixosBootstrap = true; }
          );
          initrd = {
            systemd = {
              emergencyAccess = true;
              services.initrd-find-nixos-closure.script = lib.mkForce ''
                set -uo pipefail

                closure=
                for o in $(< /proc/cmdline); do
                  case $o in
                    init=*)
                      closure="''${o#init=}"
                      ;;
                  esac
                done

                if [ -z "''${closure:-}" ]; then
                  for candidate in /sysroot/nix/store/*-nixos-system-*/init; do
                    if [ -x "$candidate" ]; then
                      closure="''${candidate#/sysroot}"
                      break
                    fi
                  done
                fi

                if [ -z "''${closure:-}" ]; then
                  echo 'Could not find init= on cmdline or in /sysroot/nix/store' >&2
                  exit 1
                fi

                closure="$(dirname "$closure")"
                ln --symbolic --force "$closure" /nixos-closure
                echo 'NEW_INIT=' > /etc/switch-root.conf
              '';
            };
            includeDefaultModules = lib.mkForce false;
            availableKernelModules = lib.mkForce [ ];
            kernelModules = lib.mkForce [ ];
          };
        };

        hardware = {
          enableAllHardware = lib.mkForce false;
          enableRedistributableFirmware = lib.mkForce false;
        };

        networking = {
          hostName = "openwrt-one-bootstrap";
          useDHCP = lib.mkForce false;
          networkmanager.enable = lib.mkForce false;
          modemmanager.enable = lib.mkForce false;
          wireless.enable = lib.mkForce false;
          firewall.enable = false;
        };

        services.openssh = {
          enable = true;
          settings = {
            PermitRootLogin = lib.mkForce "yes";
            PasswordAuthentication = lib.mkForce true;
          };
        };
        users.users.root.initialPassword = lib.mkForce "bootstrap";

        nix = {
          enable = true;
          channel.enable = false;
          settings.experimental-features = [
            "nix-command"
            "flakes"
          ];
        };

        environment.defaultPackages = lib.mkForce [ ];
        programs.nano.enable = false;

        documentation = {
          enable = false;
          doc.enable = false;
          info.enable = false;
          man.enable = false;
          nixos.enable = false;
        };
      }
    ];
  };
  openwrtOneBootstrapFit =
    let
      kernel = "${bootstrapSystem.config.system.build.kernel}/Image";
      initrd = "${bootstrapSystem.config.system.build.netbootRamdisk}/initrd";
      dtb = "${bootstrapSystem.config.system.build.kernel}/dtbs/mediatek/mt7981b-openwrt-one.dtb";
      its = buildPkgs.writeText "openwrt-one-bootstrap.its" ''
        /dts-v1/;

        / {
            description = "OpenWrt One NixOS Bootstrap FIT";
            #address-cells = <1>;

            images {
                kernel-1 {
                    description = "Linux kernel";
                    data = /incbin/("${kernel}");
                    type = "kernel";
                    arch = "arm64";
                    os = "linux";
                    compression = "none";
                    load = <0x44000000>;
                    entry = <0x44000000>;
                    hash-1 {
                        algo = "sha256";
                    };
                };
                initrd-1 {
                    description = "NixOS netboot ramdisk";
                    data = /incbin/("${initrd}");
                    type = "ramdisk";
                    arch = "arm64";
                    os = "linux";
                    compression = "none";
                    hash-1 {
                        algo = "sha256";
                    };
                };
                fdt-1 {
                    description = "OpenWrt One device tree";
                    data = /incbin/("${dtb}");
                    type = "flat_dt";
                    arch = "arm64";
                    compression = "none";
                    hash-1 {
                        algo = "sha256";
                    };
                };
            };

            configurations {
                default = "config-1";
                config-1 {
                    description = "OpenWrt One NixOS Bootstrap";
                    kernel = "kernel-1";
                    ramdisk = "initrd-1";
                    fdt = "fdt-1";
                };
            };
        };
      '';
    in
    buildPkgs.runCommand "openwrt-one-bootstrap.itb"
      {
        nativeBuildInputs = with buildPkgs; [
          ubootTools
          dtc
        ];
      }
      ''
        mkimage -f ${its} $out
      '';
in
{
  config = {
    system.build = {
      inherit nixosBootstrap openwrtOneBootstrapFit;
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
      default = "${openwrtOneBootstrapFit}";
    };
  };
}
