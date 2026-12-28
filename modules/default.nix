{
  lib,
  config,
  ...
}:
{
  options.flake.moduleBuilders.nixos = lib.mkOption {
    type = lib.types.attrsOf lib.types.unspecified;
    description = ''
      A special kind of module that takes an argument and returns a nixos module
    '';
    default = { };
  };
  options.flake.moduleBuilders.homeManager = lib.mkOption {
    type = lib.types.attrsOf lib.types.unspecified;
    description = ''
      A special kind of module that takes an argument and returns a home manager module
    '';
    default = { };
  };

  options.flake.publicKey = lib.mkOption {
    type = lib.types.str;
    description = ''
      My public ssh key
    '';
    readOnly = true;
    default = builtins.replaceStrings [ "\n" ] [ "" ] (builtins.readFile ../assets/id_ed25519.pub);
  };
}
