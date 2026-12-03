{ config, ... }:
{
  flake.moduleBuilders.homeManager.git =
    {
      email,
      name,
      publicKey ? null,
    }:
    { ... }: {
      imports = [
        (config.flake.moduleBuilders.homeManager.git-signing { inherit publicKey; })
      ];
      config = {
        programs = {
          git = {
            enable = true;
            settings.user = {
              inherit email name;
            };
          };
          difftastic = {
            git.enable = true;
            enable = true;
          };
        };
      };
    };

  flake.moduleBuilders.homeManager.git-signing =
    {
      publicKey ? null,
    }:
    { lib, ... }: {
      config = lib.mkIf (publicKey != null) {
        assertions = [
          {
            assertion = builtins.isString publicKey;
            message = "publicKey must be a string or null.";
          }
        ];
        programs.git.signing = {
          format = "ssh";
          key = publicKey;
          signByDefault = true;
        };
      };
    };
}
