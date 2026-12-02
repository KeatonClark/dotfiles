{
  lib,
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
}
