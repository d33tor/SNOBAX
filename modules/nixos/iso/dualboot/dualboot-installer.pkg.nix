# custom nixos iso similar to minimal install but with additional pkgs
{ inputs, ... }: {
  flake.nixosConfigurations.dualboot-iso = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";

    modules = [
      "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"

      ({ pkgs, lib, ... }: {
        networking.hostName = "lab-d-dualboot-installer";

        users.motd = lib.mkForce ''
          Welcome to lab-d dualboot installer...

          Install:  sudo lab-d-dualboot-install
          Disks:    lsblk -f
          Repart:   /etc/lab-d-dualboot-repart.d

        '';

        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        environment.systemPackages = with pkgs; [
          git
          jq
          btrfs-progs
          cryptsetup
          parted

          (pkgs.callPackage ../../btrfs/mnt-subvols.pkg.nix {})
          (pkgs.callPackage ./install.pkg.nix {})
        ];

        # ensures the dualboot partition definitions within the installer's
        # /etc/lab-d-dualboot-repart.d environment
        environment.etc."lab-d-dualboot-repart.d".source =
          pkgs.callPackage ../../btrfs/systemd-repart-dualboot.pkg.nix {};
      })
    ];
  };
}
