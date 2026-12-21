{ inputs, ... }: {
  flake.modules.nixos.home-manager = 
    inputs.home-manager.nixosModules.home-manager;
}
