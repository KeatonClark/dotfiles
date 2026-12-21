{
  buildUBoot,
  fetchFromGitHub,
  openwrtSrc,
  xxd,
  flex,
  bison,
  openssl,
  gnutls,
}:
let
  version = "2025.10";
in
buildUBoot {
  inherit version;
  src = fetchFromGitHub {
    owner = "u-boot";
    repo = "u-boot";
    rev = "v${version}";
    hash = "sha256-9y21xYwJ/ATFikCRuhalKjAhpRHmOZv6a7GDkLhbon4=";
  };
  nativeBuildInputs = [
    xxd
    flex
    bison
    openssl
    gnutls
  ];
  prePatch = ''
    for patch in \
      ${openwrtSrc}/package/boot/uboot-mediatek/patches/*.patch \
    ; do
      patches+=("$patch")
    done
  '';
  defconfig = "mt7981_openwrt-one-spi-nand_defconfig";
  filesToInstall = [ "*.bin" ];
}
