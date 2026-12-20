# MOUNTS BTRFS DEFAULT SUBVOLS DEFINED IN LAYOUT + EMPTY SNAPSHOT FOR DARLING ERASURE
#
# This expects that the core subvolumes have already been
# created (in this collection done via systemd-repart) and that
# the machine is using LUKS encryption.
#
# https://wiki.nixos.org/wiki/Btrfs
# https://mt-caret.github.io/blog/posts/2020-06-29-optin-state.html
{ pkgs, lib }: let
  layout = import ./layout.pkg.nix;
in pkgs.writeShellApplication {
  name = "mnt-subvols";

  runtimeInputs = with pkgs; [
    btrfs-progs
    coreutils
    util-linux
  ];

  text = ''
    DEVICE="''${1:?Provide unlocked BTRFS partition}"
    ESP="''${2:?Provide EFI system partition}"
    TARGET="/mnt"
    OPTIONS="compress=zstd,noatime"

    if mountpoint -q "$TARGET"; then
      echo "$TARGET is already mounted" >&2
      exit 1
    fi

    mkdir -p "$TARGET"
    mount -o subvolid=5 "$DEVICE" "$TARGET"

    trap 'umount "$TARGET"' EXIT

    if [ ! -e "$TARGET/@root-blank" ]; then
      btrfs subvolume snapshot -r \
        "$TARGET/@root"  "$TARGET/@root-blank"
    fi

    umount "$TARGET"
    trap - EXIT

    mount_subvolume() {
      local subvolume="$1" path="$2"
      mkdir -p "$path"
      mount -o "subvol=$subvolume,$OPTIONS" "$DEVICE" "$path"
    }

    # Mount root before creating mountpoints for the remaining subvolumes.
    mount_subvolume '@root' "$TARGET"

    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: path:
        ''mount_subvolume ${lib.escapeShellArg name} "$TARGET"${lib.escapeShellArg path}''
      ) (builtins.removeAttrs layout [ "@root" ])
    )}

    mkdir -p "$TARGET/boot"
    mount "$ESP" "$TARGET/boot"
  '';
}
