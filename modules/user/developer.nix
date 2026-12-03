{ inputs, config, ... }:
{
  flake.moduleBuilders.nixos.developer =
    {
      username,
      fullName,
      email,
      isAdmin ? false,
      publicKey ? null,
    }:
    { pkgs, lib, ... }: {
      config = {
        programs.zsh.enable = true;
        users.users.${username} = {
          isNormalUser = true;
          shell = pkgs.zsh;
          extraGroups = if isAdmin then [ "wheel" ] else [ ];
        };
        home-manager.users.${username} = {
          programs = {
            bat.enable = true;
            jq.enable = true;
          };
          home.packages = with pkgs; [
            socat
            htop
            nmap
          ];
          imports = with inputs.self.modules.homeManager; [
            tmux
            zsh
            mariner
            (inputs.self.moduleBuilders.homeManager.git {
              inherit publicKey email;
              name = fullName;
            })
          ];
        };
      };
    };
}
