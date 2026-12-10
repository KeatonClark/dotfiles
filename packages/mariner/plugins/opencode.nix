{ lib, pkgs, ... }:
let
  opencode_api_keymap = key: desc: lua: {
    inherit key;
    mode = [
      "n"
      "v"
    ];
    action = lib.mkLuaInline "function() require('opencode.api').${lua} end";
    options = { inherit desc; };
  };
in
{
  extraPlugins = [
    {
      plugin = pkgs.vimUtils.buildVimPlugin {
        pname = "opencode.nvim";
        version = "0-unstable-2026-12-09";
        src = pkgs.fetchFromGitHub {
          owner = "sudo-tee";
          repo = "opencode.nvim";
          rev = "7bd3c2e115591723dff58b0f007051914acbcb66";
          hash = "sha256-T3Xa+DLKUVr2O/xZhR146TRDwyXOrSbRdVPdHYe8VME=";
        };
      };
      config = ''
        lua << EOF
          require("opencode").setup({
            preferred_picker = "telescope",
            -- The plugin sets its global keymaps before nixvim sets `mapleader`,
            -- so bind them below instead.
            default_global_keymaps = false,
          })
        EOF
      '';
    }
  ];
  plugins.render-markdown.settings.file_types = [
    "opencode_output"
  ];
  plugins.which-key.settings.spec = [
    {
      __unkeyed = "<leader>o";
      group = "OpenCode";
    }
  ];
  keymaps = [
    # Panel and navigation
    (opencode_api_keymap "<leader>oi" "Open input" "open_input()")
    (opencode_api_keymap "<leader>oo" "Toggle" "toggle()")
    (opencode_api_keymap "<leader>oz" "Toggle zoom" "toggle_zoom()")

    # Agents and models
    (opencode_api_keymap "<leader>om" "Select Model" "configure_provider()")
    (opencode_api_keymap "<leader>ob" "Build Agent" "agent_build()")
    (opencode_api_keymap "<leader>op" "Plan Agent" "agent_plan()")

    # Sessions and tabs
    (opencode_api_keymap "<leader>oI" "Open input (new session)" "open_input_new_session()")
    (opencode_api_keymap "<leader>os" "Select session" "select_session()")
    (opencode_api_keymap "<leader>oN" "New session tab" "open_session_tab()")
    (opencode_api_keymap "<leader>od" "Close session tab" "close_session_tab()")
  ];
}
