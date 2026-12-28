{
  /**
    Configure the bootloader for nixos bootstrapping
  */
  nixosBootstrap ? false,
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
  postPatch = ''
    cp ${./defenvs}/* ./defenvs/
    cp ${./configs}/* ./configs/
    substituteInPlace scripts/Makefile.lib \
      --replace-warn "-Wno-graph_child_address" ""

    cat ${./openwrt-one-enable-nvme.dts.append} >> arch/arm/dts/openwrt-one.dts
  '';
  defconfig =
    if nixosBootstrap then
      "mt7981_openwrt-one-nixos-bootstrap_defconfig"
    else
      "mt7981_openwrt-one-nixos-nvme_defconfig";
  filesToInstall = [ "*.bin" ];
}
