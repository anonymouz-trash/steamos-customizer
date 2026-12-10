#!/usr/bin/env bash
# iso-mount - "Mount ISO" / "Unmount ISO" entries for the Dolphin context menu
#
# Usage:
#   ./iso-mount install            install script + service menu (current user)
#   ./iso-mount uninstall          remove both again
#   iso-mount mount   FILE.iso...  mount one or more images
#   iso-mount unmount FILE.iso...  unmount them and release the loop device
#
# Uses udisks2, so no root/sudo is required in a local desktop session.

set -euo pipefail

BIN="$HOME/.local/bin/iso-mount"
MENU="${XDG_DATA_HOME:-$HOME/.local/share}/kio/servicemenus/iso-mount.desktop"

# Show a desktop notification (fall back to stdout)
notify() {
    if command -v notify-send >/dev/null; then
        notify-send -a "ISO Mount" -i media-optical "ISO Mount" "$1" || true
    fi
    echo "$1"
}

# All loop devices currently backed by the given file
loops_for() {
    losetup -n -O NAME -j "$1"
}

# Block devices (loop device or its partitions) that carry a filesystem
fs_devices() {
    lsblk -lnpo NAME,FSTYPE "$1" | awk 'NF > 1 { print $1 }'
}

mount_iso() {
    local iso dev part target out
    iso=$(realpath -- "$1")

    # Reuse an existing loop device instead of attaching the image twice
    dev=$(loops_for "$iso" | head -n1)
    if [[ -z $dev ]]; then
        out=$(udisksctl loop-setup --read-only --file "$iso" 2>&1) || { notify "Setup failed: $out"; return 1; }
        dev=$(grep -o '/dev/loop[0-9]*' <<<"$out" | head -n1)
    fi
    udevadm settle 2>/dev/null || true

    # Hybrid ISOs expose partitions too; the first filesystem is the whole image
    part=$(fs_devices "$dev" | head -n1)
    [[ -n $part ]] || { notify "No filesystem found in ${iso##*/}"; udisksctl loop-delete -b "$dev" || true; return 1; }

    # The desktop automounter may have been faster, so check first
    target=$(findmnt -nro TARGET --source "$part" | head -n1 || true)
    if [[ -z $target ]]; then
        out=$(udisksctl mount -b "$part" 2>&1) || { notify "Mount failed: $out"; return 1; }
        target=$(findmnt -nro TARGET --source "$part" | head -n1)
    fi
    # findmnt -r escapes spaces as \x20, decode them
    target=$(printf '%b' "$target")

    notify "Mounted ${iso##*/} at $target"
    xdg-open "$target" >/dev/null 2>&1 &
}

unmount_iso() {
    local iso dev part out loops
    iso=$(realpath -- "$1")
    loops=$(loops_for "$iso")
    [[ -n $loops ]] || { notify "${iso##*/} is not mounted"; return 0; }

    for dev in $loops; do
        for part in $(fs_devices "$dev"); do
            findmnt -n --source "$part" >/dev/null || continue
            out=$(udisksctl unmount -b "$part" 2>&1) || { notify "Unmount failed (still in use?): $out"; return 1; }
        done
        # udisks may have auto-cleared the loop device already
        udisksctl loop-delete -b "$dev" >/dev/null 2>&1 || true
    done
    notify "Unmounted ${iso##*/}"
}

install_menu() {
    command -v udisksctl >/dev/null || { echo "udisks2 is missing: sudo pacman -S udisks2" >&2; exit 1; }

    install -Dm755 -- "$(realpath -- "${BASH_SOURCE[0]}")" "$BIN"
    mkdir -p "$(dirname "$MENU")"
    cat >"$MENU" <<EOF
[Desktop Entry]
Type=Service
MimeType=application/vnd.efi.iso;application/x-cd-image;application/x-iso9660-image;
Actions=mountIso;unmountIso;
X-KDE-Priority=TopLevel

[Desktop Action mountIso]
Name=Mount ISO
Name[de]=ISO mounten
Icon=media-mount
Exec="$BIN" mount %F

[Desktop Action unmountIso]
Name=Unmount ISO
Name[de]=ISO unmounten
Icon=media-eject
Exec="$BIN" unmount %F
EOF
    # Plasma 6 only trusts user service menus that are executable
    chmod +x "$MENU"
    kbuildsycoca6 >/dev/null 2>&1 || true
    echo "Installed. Restart Dolphin if the entries do not show up."
}

uninstall_menu() {
    rm -f -- "$MENU" "$BIN"
    kbuildsycoca6 >/dev/null 2>&1 || true
    echo "Removed."
}

case "${1:-}" in
    install)   install_menu ;;
    uninstall) uninstall_menu ;;
    mount|unmount)
        action=$1; shift
        rc=0
        for f in "$@"; do
            # Run in a subshell so one broken image does not stop the others
            set +e; ( set -e; "${action}_iso" "$f" ); (( $? == 0 )) || rc=1; set -e
        done
        exit $rc
        ;;
    *) echo "Usage: $0 {install|uninstall|mount FILE...|unmount FILE...}" >&2; exit 1 ;;
esac
