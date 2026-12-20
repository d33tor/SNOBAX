{ ... }: {
  perSystem = { pkgs, system, lib, ... }: {
    packages = lib.optionalAttrs (system == "x86_64-linux") {

      systemd-repart-dualboot =
        pkgs.callPackage ./nixos/btrfs/systemd-repart-dualboot.pkg.nix {};

      mnt-btrfs-subvols =
        pkgs.callPackage ./nixos/btrfs/mnt-subvols.pkg.nix {};
    };
  };
}
