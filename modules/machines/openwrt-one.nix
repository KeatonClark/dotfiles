{ inputs, ... }:
{
  flake.modules.nixos.openwrtOne =
    { ... }:
    {

    };
  perSystem =
    { system, ... }:
    {
      packages.openwrtOneKernel =
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            crossSystem.config = "aarch64-linux";
          };
          inherit (pkgs)
            stdenv
            buildLinux
            fetchFromGitHub
            fetchurl
          ;
          linuxVersionMajor = "6";
          linuxVersionMinor = "12";
          linuxVersionPatch = "112";
          linuxVersion = "${linuxVersionMajor}.${linuxVersionMinor}.${linuxVersionPatch}";
          linuxVersionMajorMinor = "${linuxVersionMajor}.${linuxVersionMinor}";
          linuxSrc = stdenv.mkDerivation {
            pname = "linux-src";
            version = linuxVersion;
            src = fetchurl {
              url = "https://cdn.kernel.org/pub/linux/kernel/v${linuxVersionMajor}.x/linux-${linuxVersion}.tar.gz";
              hash = "sha256-MTAjvQksrYVnfb+ABgV3NYV9SazR4la7obrmQn3Fjso=";
            };

            prePatch = ''
              for patch in \
                ${openwrtSrc}/target/linux/generic/backport-${linuxVersionMajorMinor}/*.patch \
                ${openwrtSrc}/target/linux/generic/pending-${linuxVersionMajorMinor}/*.patch \
                ${openwrtSrc}/target/linux/generic/hack-${linuxVersionMajorMinor}/*.patch \
                ${openwrtSrc}/target/linux/mediatek/patches-${linuxVersionMajorMinor}/*.patch \
              ; do
                patches="$patches $patch"
              done

              cp -r --no-preserve=all \
                ${openwrtSrc}/target/linux/generic/files/. \
                ${openwrtSrc}/target/linux/mediatek/files/. \
                ${openwrtSrc}/target/linux/mediatek/files-${linuxVersionMajorMinor}/. \
                .

              cp -r --no-preserve=all ${openwrtSrc}/target/linux/mediatek/dts/. ./arch/arm64/boot/dts/mediatek

              cat \
                ${openwrtSrc}/target/linux/mediatek/filogic/config-${linuxVersionMajorMinor} \
                ${openwrtSrc}/target/linux/generic/config-${linuxVersionMajorMinor} \
                > ./arch/arm64/configs/mediatek_filogic_defconfig
            '';

            phases = [
              "unpackPhase"
              "patchPhase"
              "installPhase"
            ];

            installPhase = ''
              mkdir $out
              cp -r . $out
            '';
          };
          openwrtSrc = fetchFromGitHub {
            owner = "openwrt";
            repo = "openwrt";
            rev = "v25.12.6";
            hash = "sha256-BsZuOH7MP3x9W6upca9XV3AI71iVAuWM8hEXe7HZCYM=";
          };
        in
        buildLinux {
          src = linuxSrc;
          version = linuxVersion;
          defconfig = "mediatek_filogic_defconfig";

          enableCommonConfig = true;
          autoModules = false;
          ignoreConfigErrors = true;
          structuredExtraConfig = { };
          
        };
    };
}
