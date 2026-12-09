{ lib, pkgs, ... }:
let
  opencode_api_keymap =
    key: desc: lua:
    {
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
    "markdown"
    "opencode_output"
  ];
  opts.autoread = true;

  plugins.which-key.settings.spec = [
    {
      __unkeyed = "<leader>o";
      group = "OpenCode";
    }
  ];
  keymaps = [
    # Panel and navigation
    (opencode_api_keymap "<leader>og" "Toggle OpenCode" "toggle()")
    (opencode_api_keymap "<leader>oi" "Open input" "open_input()")
    (opencode_api_keymap "<leader>oo" "Open output" "open_output()")
    (opencode_api_keymap "<leader>ot" "Toggle focus" "toggle_focus()")
    (opencode_api_keymap "<leader>oq" "Close OpenCode" "close()")
    (opencode_api_keymap "<leader>ox" "Swap position" "swap_position()")
    (opencode_api_keymap "<leader>oz" "Toggle zoom" "toggle_zoom()")
    (opencode_api_keymap "<leader>oh" "Select from history" "select_history()")

    # Sessions and tabs
    (opencode_api_keymap "<leader>oI" "Open input (new session)" "open_input_new_session()")
    (opencode_api_keymap "<leader>os" "Select session" "select_session()")
    (opencode_api_keymap "<leader>oR" "Rename session" "rename_session()")
    (opencode_api_keymap "<leader>oN" "New session tab" "open_session_tab()")
    (opencode_api_keymap "<leader>o?" "Select session tab" "select_session_tab()")
    (opencode_api_keymap "<leader>o1" "Select session tab 1" "select_session_tab(1)")
    (opencode_api_keymap "<leader>o2" "Select session tab 2" "select_session_tab(2)")
    (opencode_api_keymap "<leader>o3" "Select session tab 3" "select_session_tab(3)")
    (opencode_api_keymap "<leader>o4" "Select session tab 4" "select_session_tab(4)")
    (opencode_api_keymap "<leader>o5" "Select session tab 5" "select_session_tab(5)")
    (opencode_api_keymap "<leader>o6" "Select session tab 6" "select_session_tab(6)")
    (opencode_api_keymap "<leader>o7" "Select session tab 7" "select_session_tab(7)")
    (opencode_api_keymap "<leader>o8" "Select session tab 8" "select_session_tab(8)")
    (opencode_api_keymap "<leader>o9" "Select session tab 9" "select_session_tab(9)")
    (opencode_api_keymap "<leader>o<" "Previous session tab" "prev_session_tab()")
    (opencode_api_keymap "<leader>o>" "Next session tab" "next_session_tab()")
    (opencode_api_keymap "<leader>oQ" "Close session tab" "close_session_tab()")
    (opencode_api_keymap "<leader>oT" "Session timeline" "timeline()")
    (opencode_api_keymap "<leader>oS" "Select child session" "navigate_session_tree('child', 'picker')")
    (opencode_api_keymap "<leader>oP" "Go to parent session" "navigate_session_tree('parent')")
    (opencode_api_keymap "<leader>oB" "Select sibling session" "navigate_session_tree('sibling', 'picker')")
  ];
}
