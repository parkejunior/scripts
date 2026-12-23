#!/bin/sh
set -eu

REPO_URL="https://github.com/Grumbel/jstest-gtk.git"
TMP_DIR=""

cleanup() {
    if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT INT TERM

remove_flatpak_if_present() {
    if ! command -v flatpak >/dev/null 2>&1; then
        return 0
    fi

    FLATPAK_IDS=$(flatpak list --app --columns=application 2>/dev/null | grep -i 'jstest' || true)
    if [ -z "$FLATPAK_IDS" ]; then
        return 0
    fi

    printf 'Found legacy Flatpak package(s):\n%s\n' "$FLATPAK_IDS"
    printf 'Uninstall them now? [y/N]: '
    read -r ANSWER || ANSWER=""
    case "$ANSWER" in
        [yY]|[yY][eE][sS])
            for APP_ID in $FLATPAK_IDS; do
                flatpak uninstall -y "$APP_ID"
            done
            ;;
        *)
            printf 'Skipping Flatpak removal.\n'
            ;;
    esac
}

main() {
    if [ "$(id -u)" -eq 0 ]; then
        printf 'Error: run this script as your normal user, not as root/sudo.\n' >&2
        exit 1
    fi

    if ! command -v eopkg >/dev/null 2>&1; then
        printf 'Error: eopkg not found. This script is intended for Solus OS.\n' >&2
        exit 1
    fi

    remove_flatpak_if_present

    printf 'Installing build dependencies via eopkg...\n'
    sudo eopkg install -y -c system.devel
    sudo eopkg install -y git cmake libgtkmm-3-devel libsigc++-devel libx11-devel

    TMP_DIR=$(mktemp -d)
    SRC_DIR="$TMP_DIR/jstest-gtk"

    if command -v nproc >/dev/null 2>&1; then
        JOBS=$(nproc)
    else
        JOBS=1
    fi

    printf 'Cloning and building jstest-gtk...\n'
    git clone --depth 1 "$REPO_URL" "$SRC_DIR"
    cmake -S "$SRC_DIR" -B "$SRC_DIR/build" -DCMAKE_INSTALL_PREFIX=/usr
    cmake --build "$SRC_DIR/build" -j"$JOBS"
    sudo cmake --install "$SRC_DIR/build"

    printf '\nDone! jstest-gtk is installed in /usr.\n'
}

main
