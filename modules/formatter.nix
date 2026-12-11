{ self, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      formatter = pkgs.nixfmt-tree;

      checks.formatting =
        pkgs.runCommand "formatting"
          {
            nativeBuildInputs = [ pkgs.nixfmt-tree ];
          }
          ''
            treefmt --ci --tree-root ${self}
            touch $out
          '';
    };
}
