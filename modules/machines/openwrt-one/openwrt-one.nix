{ inputs, self, ... }:
{
  flake.modules.nixos.openwrtOne =
    { ... }:
    {

    };
  flake.overlays.openwrtOne = (
    final: prev:
    let
      openwrtSrc = prev.fetchFromGitHub {
        owner = "openwrt";
        repo = "openwrt";
        rev = "v25.12.6";
        hash = "sha256-BsZuOH7MP3x9W6upca9XV3AI71iVAuWM8hEXe7HZCYM=";
      };
    in
    {
      openwrtOneKernel = final.callPackage ./kernel.openwrt-one.nix {
        inherit openwrtSrc;
      };
      openwrtOneUBoot = final.callPackage ./uboot.openwrt-one.nix {
        inherit openwrtSrc;
      };
      openwrtOneArmTrustedFirmware = final.callPackage ./atf.openwrt-one.nix {
        inherit openwrtSrc;
      };
    }
  );
  perSystem =
    { system, ... }:
    {
      packages =
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            crossSystem.config = "aarch64-linux";
            overlays = [
              self.overlays.openwrtOne
            ];
          };
        in
        {
          inherit (pkgs) openwrtOneKernel openwrtOneUBoot openwrtOneArmTrustedFirmware;
        };
    };
}
