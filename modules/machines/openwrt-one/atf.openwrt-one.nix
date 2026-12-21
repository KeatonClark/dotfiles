{
  buildArmTrustedFirmware,
  fetchFromGitHub,
  openwrtSrc,
  openwrtOneUBoot,
  ubootTools,
  openssl,
  dtc,
}:
buildArmTrustedFirmware {
  src = fetchFromGitHub {
    owner = "mtk-openwrt";
    repo = "arm-trusted-firmware";
    rev = "78a0dfd927bb00ce973a1f8eb4079df0f755887a";
    hash = "sha256-m9ApkBVf0I11rNg68vxofGRJ+BcnlM6C+Zrn8TfMvbY=";
  };
  nativeBuildInputs = [
    openssl
    dtc
  ];
  platform = "mt7981";
  extraMakeFlags = [
    "BOOT_DEVICE=ram"
    "BL33=${openwrtOneUBoot}/u-boot-dtb.bin"
    "USE_MKIMAGE=1"
    "MKIMAGE=${ubootTools}/bin/mkimage"
    "DRAM_USE_DDR4=1"
    "RAM_BOOT_UART_DL=1"
    "bl2"
    "fip"
  ];

  prePatch = ''
    for patch in \
      ${openwrtSrc}/package/boot/arm-trusted-firmware-mediatek/patches/*.patch \
    ; do
      patches+=("$patch")
    done
  '';

  filesToInstall = [
    "build/mt7981/release/bl31.bin"
    "build/mt7981/release/bl2.bin"
    "build/mt7981/release/fip.bin"
  ];
}
