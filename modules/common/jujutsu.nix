{
  flake.modules.homeManager.jujutsu = {
    programs.jujutsu = {
      enable = true;
      
      settings = {
        ui = { editor = "vim"; };
        user = {
          name = "d33tor";
          email = "371251128+d33tor@users.noreply.github.com";
        };
      };
    };
  };
}
