# OpenWrt One

NixOS hardware support for the [OpenWrt One](https://one.openwrt.org/) (MediaTek MT7981B, `aarch64-linux`).

> [!WARNING]
> Not fully tested yet. Bootloader flashing and the bootstrap/install flow may still need manual recovery.

Builds are pinned to OpenWrt `v25.12.6` sources and reuse OpenWrt's patch/config stack instead of a separate fork:

UBoot is configured to boot linux from ext4 on nvme with extlinux.

## NixOS bootstrap

`hardware.openwrtOne.nixosBootstrap` builds a RAM-boot bootstrap chain (ATF + U-Boot + netboot FIT) and exposes `system.build.nixosBootstrap`, a helper script that:

- loads the bootstrap bootloader over UART with `mtk_uartboot`
- serves the bootstrap FIT via U-Boot's TFTP server mode
- installs the target NixOS system over SSH with `nixos-anywhere` (disko + system closure)
- runs `openwrtOneInstallBootloader` on the target to write BL2/FIP to SPI-NAND (UBI)

`system.build.openwrtOneInstallBootloader` is also available on its own for (re)installing the bootloader from a booted system.

[back](/README.md#machine-support)
