{ inputs, ... }: {
  flake.modules.nixos.niri = { ... }: {
    imports = [
      inputs.niri.nixosModules.niri
    ];

    programs.niri.enable = true;
  };

  flake.modules.homeManager.niri-config = { ... }: let
    mod = "Ctrl+Alt";
  in {
    imports = [
      inputs.niri.homeModules.niri
    ];

    programs.alacritty.enable = true;
    programs.fuzzel.enable = true;

    programs.niri.settings = {
      input.keyboard = {
        xkb.layout = "us";
        numlock = true;
      };

      hotkey-overlay.skip-at-startup = false;

      overview = {
        backdrop-color = "#050510cc";
        workspace-shadow.enable = false;
      };

      layout = {
        default-column-width = { proportion = 0.5; };
        background-color = "transparent";
      };

      binds = {
        "Super+T".action.spawn = [ "alacritty" ];
        "Super+semicolon".action.spawn = [ "fuzzel" ];

        "${mod}+F".action.maximize-column = {};
        "${mod}+Shift+F".action.fullscreen-window = {};

        "${mod}+Q".action.close-window = {};
        "${mod}+O".action.toggle-overview = {};

        "${mod}+H".action.focus-column-left = {};
        "${mod}+L".action.focus-column-right = {};
        "${mod}+K".action.focus-window-up = {};
        "${mod}+J".action.focus-window-down = {};

        "${mod}+U".action.focus-workspace-down = {};
        "${mod}+I".action.focus-workspace-up = {};
        "${mod}+Shift+U".action.move-workspace-down = {};
        "${mod}+Shift+I".action.move-workspace-up = {};

        "${mod}+Shift+H".action.focus-monitor-left = {};
        "${mod}+Shift+L".action.focus-monitor-right = {};

        "${mod}+BracketLeft".action.consume-or-expel-window-left = {};
        "${mod}+BracketRight".action.consume-or-expel-window-right = {};
        "${mod}+Minus".action.set-column-width = "-10%";
        "${mod}+Equal".action.set-column-width = "+10%";
      };
    };
  };
}
