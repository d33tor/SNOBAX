{ config, inputs, ...}: let
  inventory = import ../../machines/inventory.nix;
  machine = inventory.ld-mob-01;
in {
  flake.modules.nixos.ld-mob-01 = { config, lib, pkgs, ... }: {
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

    system.stateVersion = "26.11";
  };

  flake.nixosConfigurations.ld-mob-01 = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      config.flake.modules.nixos.ld-mob-01
    ];
  };
}
