{
  /**
    Configure the bootloader for nixos bootstrapping
  */
  nixosBootstrap ? false,
  buildArmTrustedFirmware,
  fetchFromGitHub,
  openwrtSrc,
  openwrtOneUBoot,
  openssl,
  dtc,
  buildPackages,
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
  extraMakeFlags =
    (
      if nixosBootstrap then
        [
          "BOOT_DEVICE=ram"
          "RAM_BOOT_UART_DL=1"
        ]
      else
        [
          "BOOT_DEVICE=spim-nand"
          "UBI=1"
          "OVERRIDE_UBI_START_ADDR=0x100000"
        ]
    )
    ++ [
      "BUILD_SUBTARGET=filogic"
      "BL33=${openwrtOneUBoot.override { inherit nixosBootstrap; }}/u-boot-dtb.bin"
      "USE_MKIMAGE=1"
      "MKIMAGE=${buildPackages.ubootTools}/bin/mkimage"
      "DRAM_USE_DDR4=1"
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
  ]
  ++ (
    if !nixosBootstrap then
      [
        "build/mt7981/release/bl2.img"
      ]
    else
      [ ]
  );
}
