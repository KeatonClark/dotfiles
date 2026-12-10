{ pkgs, ... }:
{
  extraPlugins = [
    {
      plugin = pkgs.vimUtils.buildVimPlugin {
        pname = "live-autoread.nvim";
        version = "0-unstable-2025-12-28";
        src = pkgs.fetchFromGitHub {
          owner = "diegok";
          repo = "live-autoread.nvim";
          rev = "4703b54c0692588b78b74f5c0e6b5a4d4f957ebe";
          hash = "sha256-YWpSn1Y1rMzZntH6HZ/gAgcURCVWE4KHM78yWS03Ujg=";
        };
      };
      config = ''
        lua << EOF
          require("live-autoread").setup()
        EOF
      '';
    }
  ];
}
