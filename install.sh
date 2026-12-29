#!/bin/sh
set -eu

RELEASE_BASE='https://github.com/ReneKrewinkel/sntx.0/releases/latest/download'

os=$(uname -s)
arch=$(uname -m)

case "$os" in
    Darwin)
        # Prefer the native Apple Silicon build when this shell runs under Rosetta.
        if [ "$arch" = 'x86_64' ] && command -v sysctl >/dev/null 2>&1; then
            native_arm=$(sysctl -n hw.optional.arm64 2>/dev/null || true)
            [ "$native_arm" != '1' ] || arch='arm64'
        fi
        case "$arch" in
            arm64|aarch64) platform='macos-arm64' ;;
            *)
                echo "sntx0: no macOS release is published for $arch" >&2
                exit 1
                ;;
        esac
        executable_suffix=''
        ;;
    Linux)
        case "$arch" in
            x86_64|amd64) platform='linux-x86_64' ;;
            *)
                echo "sntx0: no Linux release is published for $arch" >&2
                exit 1
                ;;
        esac
        executable_suffix=''
        ;;
    MINGW*|MSYS*|CYGWIN*)
        case "$arch" in
            x86_64|amd64) platform='windows-x86_64' ;;
            *)
                echo "sntx0: no Windows release is published for $arch" >&2
                exit 1
                ;;
        esac
        executable_suffix='.exe'
        ;;
    *)
        echo "sntx0: unsupported operating system: $os" >&2
        echo 'Supported platforms: macOS arm64, Linux x86_64, Windows x86_64 (Git Bash).' >&2
        exit 1
        ;;
esac

printf 'Detected platform: %s\n' "$platform"

if [ -z "${HOME:-}" ]; then
    echo 'sntx0: HOME is not set; set SNTX0_INSTALL_DIR to choose an install directory' >&2
    exit 1
fi
install_dir=${SNTX0_INSTALL_DIR:-"$HOME/.local/bin"}

if ! command -v curl >/dev/null 2>&1; then
    echo 'sntx0: curl is required' >&2
    exit 1
fi
if ! command -v install >/dev/null 2>&1; then
    echo 'sntx0: install is required' >&2
    exit 1
fi

temporary_dir=$(mktemp -d "${TMPDIR:-/tmp}/sntx0-install.XXXXXX")
cleanup() {
    rm -rf "$temporary_dir"
}
trap cleanup 0
trap 'exit 1' HUP INT TERM

cli_asset="sntx0-$platform$executable_suffix"
lsp_asset="sntx0-lsp-$platform$executable_suffix"
printf 'Downloading %s...\n' "$cli_asset"
curl --fail --location --show-error --progress-bar \
    "$RELEASE_BASE/$cli_asset" \
    --output "$temporary_dir/$cli_asset"
printf 'Downloading %s...\n' "$lsp_asset"
curl --fail --location --show-error --progress-bar \
    "$RELEASE_BASE/$lsp_asset" \
    --output "$temporary_dir/$lsp_asset"

if [ ! -s "$temporary_dir/$cli_asset" ] || [ ! -s "$temporary_dir/$lsp_asset" ]; then
    echo 'sntx0: the latest release did not provide both required binaries' >&2
    exit 1
fi

mkdir -p "$install_dir"
printf 'Installing CLI and language server to %s...\n' "$install_dir"
install -m 755 "$temporary_dir/$cli_asset" "$install_dir/sntx0$executable_suffix"
install -m 755 "$temporary_dir/$lsp_asset" "$install_dir/sntx0-lsp$executable_suffix"

printf 'Installed sntx0 and sntx0-lsp (%s) to %s\n' "$platform" "$install_dir"
case ":${PATH:-}:" in
    *":$install_dir:"*) ;;
    *)
        printf 'Add this directory to PATH to run the commands directly:\n  %s\n' "$install_dir"
        ;;
esac
