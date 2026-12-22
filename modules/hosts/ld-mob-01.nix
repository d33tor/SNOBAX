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

    # Destructive: reset @root on every boot, preserving sibling subvolumes.
    boot.initrd.systemd = {
      enable = true;

      services.root-rollback = {
        description = "Reset the Btrfs root subvolume";
        requiredBy = [ "sysroot.mount" ];
        before = [ "sysroot.mount" ];
        requires = [ "dev-mapper-enc.device" ];
        after = [ "dev-mapper-enc.device" ];
        unitConfig.DefaultDependencies = false;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };

        path = with pkgs; [
          btrfs-progs
          coreutils
          gnugrep
          gnused
          util-linux
        ];

        script = ''
          set -euo pipefail

          if mountpoint -q /sysroot; then
            echo "Refusing rollback: /sysroot is already mounted" >&2
            exit 1
          fi

          top=/run/root-rollback
          mkdir -p "$top"
          mount -o subvolid=5 /dev/mapper/enc "$top"
          trap 'umount "$top"' EXIT

          # Validate the baseline before modifying the current root.
          btrfs subvolume show "$top/@root-blank" >/dev/null
          btrfs property get -ts "$top/@root-blank" ro |
            grep -qx 'ro=true'
          btrfs subvolume show "$top/@root" >/dev/null

          if [ -e "$top/@root-next" ]; then
            echo "Refusing rollback: @root-next already exists; inspect manually" >&2
            exit 1
          fi
          btrfs subvolume snapshot "$top/@root-blank" "$top/@root-next"
          chmod 0755 "$top/@root-next"

          # Paths are relative to the Btrfs top level. Subvolume names must
          # not contain newlines. Never delete sibling persistent subvolumes.
          btrfs subvolume list -o "$top/@root" |
            sed 's/^.* path //' |
            LC_ALL=C sort -r |
            while IFS= read -r subvolume; do
              case "$subvolume" in
                @root/*)
                  btrfs subvolume delete "$top/$subvolume"
                  ;;
                *)
                  echo "Unexpected subvolume path: $subvolume" >&2
                  exit 1
                  ;;
              esac
            done

          btrfs subvolume delete "$top/@root"
          mv "$top/@root-next" "$top/@root"
        '';
      };
    };

    environment.etc = {
      "NetworkManager/system-connections".source = "/persist/etc/NetworkManager/system-connections";
      machine-id.source = "/persist/etc/machine-id";
    };

    systemd = {
      tmpfiles.rules = [
        "L /var/lib/NetworkManager/secret_key - - - - /persist/var/lib/NetworkManager/secret_key"
        "L /var/lib/NetworkManager/seen-bssids - - - - /persist/var/lib/NetworkManager/seen-bssids"
        "L /var/lib/NetworkManager/timestamps - - - - /persist/var/lib/NetworkManager/timestamps"
      ];
    };

    fileSystems."/persist".neededForBoot = true;

    boot.loader.systemd-boot.enable = false;
    boot.loader.efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    boot.loader.limine = {
      enable = true;
      efiSupport = true;
      biosSupport = false;
      maxGenerations = 5;
      enableEditor = false;
    };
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
