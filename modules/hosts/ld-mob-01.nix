{ config, inputs, ...}: let
  inventory = import ../../machines/inventory.nix;
  machine = inventory.ld-mob-01;
  flakeConfig = config;
in {
  flake.modules.nixos.ld-mob-01 = { config, lib, pkgs, ... }: {
    imports = [
      ../../machines/ld-mob-01/hardware-configuration.nix
      flakeConfig.flake.modules.nixos.home-manager
      flakeConfig.flake.modules.nixos.niri
      flakeConfig.flake.modules.nixos.firefox
    ];

    environment.systemPackages = with pkgs; [
      git
      gh
      ghostty.terminfo
      vim
    ];

    networking.hostName = "ld-mob-01";
    networking.networkmanager.enable = true;
    environment.etc."machine-info".text = ''
      PRETTY_HOSTNAME="${machine.alias}"
    '';

    nix = {
      gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 7d";
      };
      settings = {
        experimental-features = [ "nix-command" "flakes" ];
        auto-optimise-store = true;
      };
    };
    nixpkgs.hostPlatform = { system = machine.system; };
    nixpkgs.config.allowUnfree = true;

    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;
    boot.supportedFilesystems = {
      btrfs = true;
      zfs = lib.mkForce false;
    };

    users.users.d33tor = {
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" ];
    };

    home-manager = {
      backupFileExtension = "hm-backup";
      useGlobalPkgs = true;
      users.d33tor = {
        home.stateVersion = "26.11";
        imports = [
          flakeConfig.flake.modules.homeManager.niri-config
          flakeConfig.flake.modules.homeManager.jujutsu
        ];
      };
    };

    system.stateVersion = "26.11";
  };

  flake.nixosConfigurations.ld-mob-01 = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      config.flake.modules.nixos.ld-mob-01
    ];
  };
}
