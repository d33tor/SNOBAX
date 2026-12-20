{ pkgs }: pkgs.writeShellApplication {
  name = "snobax-dualboot-install";

  runtimeInputs = with pkgs; [
    btrfs-progs
    coreutils
    cryptsetup
    git
    nix
    nixos-install-tools
    systemd
    util-linux
    fzf
    gawk

    (callPackage ../../btrfs/mnt-subvols.pkg.nix {})
  ];

  text = ''
    if [[ "$EUID" -ne 0 ]]; then
      echo "Run this command with sudo." >&2
      exit 1
    fi

    if [[ "$#" -ne 3 ]]; then
      echo "Usage: snobax-dualboot-install DISK REPOSITORY HOST" >&2
      echo "Example: snobax-dualboot-install /dev/nvme0n1 https://github.com/you/config my-machine"
      exit 1
    fi

    DISK="$(readlink -f "$1")"
    REPOSITORY="$2"
    HOST="$3"

    if [[ ! -b "$DISK" ]]; then
      echo "Not a block device: $DISK" >&2
      exit 1
    fi

    if [[ "$(lsblk -dnro TYPE "$DISK")" != disk ]]; then
      echo "Select a whole disk, not a partition." >&2
      exit 1
    fi

    if mountpoint -q /mnt; then
      echo "/mnt is already mounted. Inspect and unmount it first." >&2
      exit 1
    fi

    if [[ ! -d /sys/firmware/efi ]]; then
      echo "Reboot the installer in UEFI mode." >&2
      exit 1
    fi

    umask 077
    WORK="$(mktemp -d /run/snobax-dualboot-install.XXXXXX)"
    KEY="$WORK/root.key"

    head -c 64 /dev/urandom > "$KEY"

    cleanup() {
      rm -f "$KEY"
    }
    trap cleanup EXIT

    echo "======================="
    echo "Current disk layout:   "
    echo "======================="
    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS "$DISK"

    echo "Proposed repart changes:"
    systemd-repart \
      --definitions=/etc/snobax-dualboot-repart.d \
      --key-file="$KEY" \
      --dry-run=yes \
      "$DISK"

    echo "This script does not delete old Linux partitions."
    read -r -p "Type the full target disk path to apply: " CONFIRM_DISK

    if [[ "$CONFIRM_DISK" != "$DISK" ]]; then
      echo "Cancelled."
      exit 1
    fi

    systemd-repart \
      --definitions=/etc/snobax-dualboot-repart.d \
      --key-file="$KEY" \
      --dry-run=no \
      "$DISK"

    udevadm settle

    echo
    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS "$DISK"
    echo

    echo "=========================================="
    echo "Select the newly created Linux partitions."
    echo "=========================================="

    select_partition() {
      local prompt="$1"
      local fstype="$2"
      local label="$3"

      lsblk -nrpo NAME,SIZE,FSTYPE,PARTLABEL,TYPE "$DISK" |
        awk -v fs="$fstype" -v label="$label" \
          '$NF == "part" && $3 == fs && $4 == label' |
        fzf \
          --prompt="$prompt: " \
          --height=40% \
          --reverse \
          --border \
          --no-multi |
        awk '{print $1}'
    }

    ROOT=$(select_partition "Encrypted Linux root partition" "crypto_LUKS" "nixos") || exit 1
    ESP=$(select_partition "Linux EFI partition" "vfat" "nixos-esp") || exit 1

    if [[ ! -b "$ROOT" || ! -b "$ESP" ]]; then
      echo "Invalid partition selection."
      exit 1
    fi

    if [[ "$ROOT" == "$ESP" ]]; then
      echo "Root and EFI must be different partitions." >&2
      exit 1
    fi

    if [[ "$(blkid -s TYPE -o value "$ROOT")" != crypto_LUKS ]] ||
      [[ "$(blkid -s PARTLABEL -o value "$ROOT")" != nixos ]]; then
      echo "Root does not match the expected encrypted nixos partition." >&2
      exit 1
    fi

    if [[ "$(blkid -s TYPE -o value "$ESP")" != vfat ]] ||
      [[ "$(blkid -s PARTLABEL -o value "$ESP")" != nixos-esp ]]; then
      echo "EFI does not match the expected nixos-esp partition." >&2
      exit 1
    fi

    echo "==========================================="
    echo "Create the permanent disk-unlock passphrase."
    echo "==========================================="

    cryptsetup luksAddKey "$ROOT" --key-file "$KEY"

    echo "Verify that passphrase before continuing."
    cryptsetup open --test-passphrase "$ROOT"

    cryptsetup luksRemoveKey "$ROOT" "$KEY"
    rm -f "$KEY"

    cryptsetup open "$ROOT" enc

    echo "============================="
    echo "Mounting Linux filesystems..."
    echo "============================="

    mnt-subvols /dev/mapper/enc "$ESP"

    echo "Preparation complete. Filesystems are mounted at /mnt."
    echo "NixOS has NOT been installed; cloning and installation are not implemented yet."
    printf 'Planned repository: %s\nPlanned host: %s\n' "$REPOSITORY" "$HOST"
    echo "When finished inspecting, run: umount -R /mnt && cryptsetup close enc"
  '';
}
