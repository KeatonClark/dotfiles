{
  nixosBootstrap ? false,
  openwrtSrc,
  buildLinux,
  stdenv,
  lib,
  fetchurl,
  ...
}:
let
  inherit (builtins)
    concatStringsSep
    splitVersion
    elemAt
    ;
  inherit (lib)
    take
    ;

  version = "6.12.112";
  kernelSrc = fetchurl {
    url =
      let
        versionMajor = elemAt (splitVersion version) 0;
      in
      "https://cdn.kernel.org/pub/linux/kernel/v${versionMajor}.x/linux-${version}.tar.gz";
    hash = "sha256-MTAjvQksrYVnfb+ABgV3NYV9SazR4la7obrmQn3Fjso=";
  };
  defconfig = "mediatek_filogic_defconfig";
  src = stdenv.mkDerivation {
    inherit version;
    src = kernelSrc;
    pname = "openwrt-patched-kernel-src";

    phases = [
      "unpackPhase"
      "patchPhase"
      "installPhase"
    ];

    prePatch =
      let
        versionMajorMinor = (concatStringsSep "." (take 2 (splitVersion version)));
      in
      ''
        for patch in \
          ${openwrtSrc}/target/linux/generic/backport-${versionMajorMinor}/*.patch \
          ${openwrtSrc}/target/linux/generic/pending-${versionMajorMinor}/*.patch \
          ${openwrtSrc}/target/linux/generic/hack-${versionMajorMinor}/*.patch \
          ${openwrtSrc}/target/linux/mediatek/patches-${versionMajorMinor}/*.patch \
        ; do
          patches="$patches $patch"
        done

        cp -r --no-preserve=all \
          ${openwrtSrc}/target/linux/generic/files/. \
          ${openwrtSrc}/target/linux/mediatek/files/. \
          ${openwrtSrc}/target/linux/mediatek/files-${versionMajorMinor}/. \
          .

        cp -r --no-preserve=all ${openwrtSrc}/target/linux/mediatek/dts/. ./arch/arm64/boot/dts/mediatek

        cat \
          ${openwrtSrc}/target/linux/generic/config-${versionMajorMinor} \
          ${openwrtSrc}/target/linux/mediatek/filogic/config-${versionMajorMinor} \
          > ./arch/arm64/configs/${defconfig}
      '';

    postPatch = ''
      # OpenWrt's jffs2/lzma patch uses relative include paths and a
      # case-mismatched Types.h name, which breaks nixpkgs' out-of-tree build.
      substituteInPlace lib/lzma/Makefile \
        --replace-fail '-Iinclude/linux -Iinclude/linux/lzma -include types.h' \
                       '-I$(srctree)/include/linux -I$(srctree)/include/linux/lzma -include $(srctree)/include/linux/lzma/Types.h'

      substituteInPlace fs/jffs2/Makefile \
        --replace-fail '-Iinclude/linux -Ilib/lzma' \
                       '-I$(srctree)/include/linux -I$(srctree)/lib/lzma'

      # Types.h is a 7-Zip SDK header; use the kernel header in this context.
      substituteInPlace include/linux/lzma/Types.h \
        --replace-fail '#include <stddef.h>' '#include <linux/types.h>'

      cat ${./openwrt-one-remove-ubi-fit.dts.append} >> arch/arm64/boot/dts/mediatek/mt7981b-openwrt-one.dts
    ''
    + lib.optionalString nixosBootstrap ''
      cat ${./openwrt-one-writable-bl2.dts.append} >> arch/arm64/boot/dts/mediatek/mt7981b-openwrt-one.dts
    '';

    installPhase = ''
      mkdir $out
      cp -r . $out
    '';
  };
in
buildLinux {
  inherit src version defconfig;

  enableCommonConfig = true;
  autoModules = false;
  ignoreConfigErrors = true;

  structuredExtraConfig =
    with lib.kernel;
    {
      RD_ZSTD = yes;
      SQUASHFS_ZSTD = yes;
      BLK_DEV_NVME = yes;

      NF_TABLES = yes;
      NF_TABLES_INET = yes;
      NF_TABLES_IPV4 = yes;
      NF_TABLES_IPV6 = yes;
      NETFILTER_NETLINK = yes;
      NF_CONNTRACK = yes;

      NFT_CT = yes;
      NFT_LOG = yes;
      NFT_LIMIT = yes;
      NFT_REJECT = yes;
      NFT_NAT = yes;
      NFT_FIB_IPV4 = yes;
      NFT_FIB_IPV6 = yes;
      NFT_FIB_INET = yes;

      NFT_COMPAT = module;
      NETFILTER_XTABLES = module;
      NETFILTER_XT_MATCH_PKTTYPE = module;
      NETFILTER_XT_MATCH_LIMIT = module;
      NETFILTER_XT_MATCH_CONNTRACK = module;
      IP_NF_IPTABLES = module;
      IP_NF_FILTER = module;
      IP_NF_RAW = module;
      IP_NF_MATCH_RPFILTER = module;
      IP_NF_TARGET_REJECT = module;
      IP6_NF_IPTABLES = module;
      IP6_NF_FILTER = module;
      IP6_NF_RAW = module;
      IP6_NF_MATCH_RPFILTER = module;
      IP6_NF_TARGET_REJECT = module;
    }
    // lib.optionalAttrs nixosBootstrap {
      IP_PNP = lib.mkForce yes;
    };
}
