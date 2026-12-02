{
  ...
}:
{
  flake.modules.homeManager.zsh =
    { pkgs, lib, ... }:
    {
      programs = {
        direnv = {
          enable = true;
          enableZshIntegration = true;
        };
        starship = {
          enable = true;
          enableZshIntegration = true;
          presets = [
            "plain-text-symbols"
          ];
          settings =
            let
              sepcol = "cyan";
              sep = "[ - ](${sepcol})";
              lbr = ''[\[](${sepcol})'';
              rbr = ''[\]](${sepcol})'';
            in
            {
              add_newline = false;
              format = lib.concatStrings [
                "[┌─](${sepcol})"
                "$directory"
                "$git_branch"
                "$git_status"
                "$nix_shell"
                "$line_break"
                "[└─](${sepcol})"
                "$character"
              ];
              nix_shell = {
                style = "blue";
                symbol = "";
                format = ''${sep + lbr} [$symbol$state( \($name\))]($style) ${rbr}'';
              };
              git_branch = {
                symbol = "";
                style = "yellow";
                format = "${sep + lbr} [$symbol$branch(:$remote_branch)]($style)";
              };
              git_status = {
                style = "yellow";
                format = ''( [\($all_status$ahead_behind\)]($style)) ${rbr}'';
              };
              directory = {
                style = "default";
                format = "${lbr} [$path]($style)[$read_only]($read_only_style) ${rbr}";
                truncation_length = 0;
                truncate_to_repo = true;
                home_symbol = "~";
                repo_root_format = "${lbr} [+$repo_root]($repo_root_style)[$path]($style)[$read_only]($read_only_style) ${rbr}";
                repo_root_style = "purple";
              };
              character = {
                success_symbol = ''${lbr}[\$](green)${rbr}'';
                error_symbol = "${lbr}[!](bold red)${rbr}";
                vimcmd_symbol = "${lbr}[^](green)${rbr}";
                vimcmd_visual_symbol = "${lbr}[^](yellow)${rbr}";
                vimcmd_replace_symbol = "${lbr}[^](purple)${rbr}";
                vimcmd_replace_one_symbol = "${lbr}[^](purple)${rbr}";
              };
            };
        };
        zsh = {
          enable = true;
          enableCompletion = true;
          autosuggestion = {
            enable = true;
            strategy = [
              "history"
              "completion"
            ];
            highlight = "fg=4";
          };
          syntaxHighlighting.enable = true;
          initContent = ''
            autoload -Uz up-line-or-beginning-search
            autoload -Uz down-line-or-beginning-search

            zle -N up-line-or-beginning-search
            zle -N down-line-or-beginning-search

            bindkey '^[[A' up-line-or-beginning-search
            bindkey '^[[B' down-line-or-beginning-search

            bindkey '^[OA' up-line-or-beginning-search
            bindkey '^[OB' down-line-or-beginning-search
          '';
        };
      };
    };
}
