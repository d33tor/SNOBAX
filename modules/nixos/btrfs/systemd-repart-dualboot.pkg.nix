{ pkgs, lib }: let
  layout = import ./layout.pkg.nix;

  subvols = lib.concatStringsSep " " (
    map (name: "/${name}") (builtins.attrNames layout)
  );

  ini = pkgs.formats.ini {};

  # systemd-repart matches .conf files to existing partitions. In order to prevent
  # any changes to Windows existing EFI partition, this creates a placeholder
  # so that it correctly matches it and skips past it without expanding it.
  windowsEsp = ini.generate "windows-esp.conf" {
    Partition = {
      Type = "esp";
      Weight = 0;
    };
  };

  # second EFI system partition to hold nixos generations, separately from windows ESP.
  nixosEsp = ini.generate "nixos-esp.conf" {
    Partition = {
      Type = "esp";
      Label = "nixos-esp";
      Format = "vfat";

      SizeMinBytes = "2G";
      SizeMaxBytes = "2G";
    };
  };

  # main partition for nixos system
  nixosRoot = ini.generate "nixos-root.conf" {
    Partition = {
      Type = "root";
      Label = "nixos";
      Format = "btrfs";
      Encrypt = "key-file";

      # omit `SizeMaxBytes` to allow the partition to occupy the remaining
      # unalloacted disk space in dual boot environment. `Weight` is also 
      # absent since it is redundant since this assumes 1 partition.
      SizeMinBytes = "64G";

      MakeDirectories = subvols;
      Subvolumes = subvols;
    };
  };
in
pkgs.runCommand "nixos-repart-definitions" {} ''
  mkdir -p $out
  cp ${windowsEsp} $out/00-windows-esp.conf
  cp ${nixosEsp} $out/10-nixos-esp.conf
  cp ${nixosRoot} $out/20-nixos-root.conf
''
