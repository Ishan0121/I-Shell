#!/usr/bin/env bash
set -euo pipefail

SHELL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FONT_DIR="$SHELL_DIR/assets/fonts"
LOCAL_BIN="${HOME}/.local/bin"
SYSTEMD_USER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
QS_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"

SKIP_DEPS=false
AUTO_YES=false

for arg in "$@"; do
    case "$arg" in
        --skip-deps) SKIP_DEPS=true ;;
        -y|--yes)    AUTO_YES=true ;;
        -h|--help)
            cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Prepares I-Shell for out-of-the-box use (fonts, icons, helper scripts,
default config, state directories, and systemd unit link) WITHOUT enabling
autostart or modifying your current desktop shell / compositor config.

Options:
  -y, --yes        Install missing packages without prompting
  --skip-deps      Skip system package installation checks
  -h, --help       Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

info()  { printf '\033[1;34m[INFO]\033[0m  %s\n' "$*"; }
ok()    { printf '\033[1;32m[OK]\033[0m    %s\n' "$*"; }
warn()  { printf '\033[1;33m[WARN]\033[0m  %s\n' "$*"; }
err()   { printf '\033[1;31m[ERR]\033[0m   %s\n' "$*" >&2; }

# ── 1. System dependencies ──────────────────────────────────────────────────
check_deps() {
    info "Checking required commands..."
    local missing_cmds=()
    local required=(qs curl python3 wl-copy cliphist wtype grim slurp qalc nmcli bluetoothctl wpctl)
    for cmd in "${required[@]}"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing_cmds+=("$cmd")
        fi
    done

    local optional_cmds=(wlsunset satty ddcutil brightnessctl cava gcc pkg-config)
    local missing_opt=()
    for cmd in "${optional_cmds[@]}"; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            missing_opt+=("$cmd")
        fi
    done

    if ((${#missing_cmds[@]} == 0)); then
        ok "All core runtime commands are installed."
    else
        warn "Missing core commands: ${missing_cmds[*]}"
        if [[ "$SKIP_DEPS" == "false" ]] && command -v pacman >/dev/null 2>&1; then
            local pkgs=(curl python wl-clipboard cliphist wtype grim slurp libqalculate networkmanager bluez-utils pipewire wireplumber wayland libjpeg-turbo)
            local do_install=false
            if [[ "$AUTO_YES" == "true" ]]; then
                do_install=true
            else
                read -rp "Install missing Arch packages via pacman? [y/N] " ans
                [[ "$ans" =~ ^[Yy]$ ]] && do_install=true
            fi
            if [[ "$do_install" == "true" ]]; then
                sudo pacman -S --needed "${pkgs[@]}"
                if ! command -v qs >/dev/null 2>&1; then
                    local aur=""
                    command -v paru >/dev/null 2>&1 && aur="paru"
                    command -v yay >/dev/null 2>&1 && aur="yay"
                    if [[ -n "$aur" ]]; then
                        info "Installing quickshell-git via $aur..."
                        "$aur" -S --needed quickshell-git || warn "Failed to install quickshell-git via $aur."
                    else
                        warn "'qs' (quickshell-git) must be installed from the AUR (e.g. yay -S quickshell-git)."
                    fi
                fi
            fi
        elif [[ "$SKIP_DEPS" == "false" ]]; then
            warn "Please install the missing tools with your distro's package manager (and quickshell >= 0.3.2)."
        fi
    fi

    if ((${#missing_opt[@]} > 0)); then
        info "Optional tools not found (only needed for extra features): ${missing_opt[*]}"
    fi
}

# ── 2. Fonts & Material Symbols icons ───────────────────────────────────────
download_font() {
    local dest="$1"
    local url="$2"
    if [[ -s "$dest" ]]; then
        ok "Font present: $(basename "$dest")"
        return 0
    fi
    if ! command -v curl >/dev/null 2>&1; then
        warn "'curl' not found; skipping download of $(basename "$dest")."
        return 1
    fi
    info "Downloading $(basename "$dest")..."
    mkdir -p "$(dirname "$dest")"
    if curl -fsSL "$url" -o "${dest}.tmp" && [[ -s "${dest}.tmp" ]]; then
        mv -f "${dest}.tmp" "$dest"
        ok "Downloaded $(basename "$dest")"
    else
        rm -f "${dest}.tmp"
        warn "Failed to download $(basename "$dest") from $url"
        return 1
    fi
}

setup_fonts() {
    info "Checking bundled fonts & Material Symbols icons in $FONT_DIR..."
    mkdir -p "$FONT_DIR"

    download_font "$FONT_DIR/MaterialSymbolsSharp.ttf" \
        "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsSharp%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" || true
    download_font "$FONT_DIR/MaterialSymbolsRounded.ttf" \
        "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" || true
    download_font "$FONT_DIR/IBMPlexSans.ttf" \
        "https://github.com/IBM/plex/raw/master/packages/plex-sans/fonts/complete/ttf/IBMPlexSans-Regular.ttf" || true
    download_font "$FONT_DIR/IBMPlexMono-Regular.ttf" \
        "https://github.com/IBM/plex/raw/master/packages/plex-mono/fonts/complete/ttf/IBMPlexMono-Regular.ttf" || true
    download_font "$FONT_DIR/IBMPlexMono-Medium.ttf" \
        "https://github.com/IBM/plex/raw/master/packages/plex-mono/fonts/complete/ttf/IBMPlexMono-Medium.ttf" || true
    download_font "$FONT_DIR/IBMPlexMono-SemiBold.ttf" \
        "https://github.com/IBM/plex/raw/master/packages/plex-mono/fonts/complete/ttf/IBMPlexMono-SemiBold.ttf" || true
}

build_helpers() {
    local src="$SHELL_DIR/scripts/toplevel-capture.c"
    local bin="$SHELL_DIR/scripts/toplevel-capture"
    [[ -f "$src" ]] || return 0

    if [[ -x "$bin" && "$bin" -nt "$src" ]]; then
        ok "Helper binary present: scripts/toplevel-capture"
        return 0
    fi

    if command -v gcc >/dev/null 2>&1 && command -v pkg-config >/dev/null 2>&1 \
        && pkg-config --exists wayland-client libturbojpeg; then
        info "Building native window-capture helper (scripts/toplevel-capture)..."
        if gcc -O2 -Wall -Wextra -o "$bin" "$src" \
            "$SHELL_DIR/scripts/proto/ext-foreign-toplevel-list-v1-protocol.c" \
            "$SHELL_DIR/scripts/proto/ext-image-capture-source-v1-protocol.c" \
            "$SHELL_DIR/scripts/proto/ext-image-copy-capture-v1-protocol.c" \
            $(pkg-config --cflags --libs wayland-client libturbojpeg); then
            ok "Built scripts/toplevel-capture"
        else
            warn "Failed to build scripts/toplevel-capture (window previews will fall back to icons on non-Hyprland compositors)."
        fi
    elif [[ -x "$bin" ]]; then
        ok "Using prebuilt scripts/toplevel-capture"
    else
        warn "Skipping scripts/toplevel-capture build (requires gcc, pkg-config, wayland-client, libturbojpeg)."
    fi
}

# ── 3. Default config, state dirs & helper binaries ─────────────────────────
setup_shell_files() {
    if [[ ! -f "$SHELL_DIR/config.json" ]]; then
        cp "$SHELL_DIR/config.example.json" "$SHELL_DIR/config.json"
        ok "Created default $SHELL_DIR/config.json"
    else
        ok "Existing config.json preserved."
    fi

    mkdir -p \
        "${XDG_STATE_HOME:-$HOME/.local/state}/i-shell" \
        "${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper" \
        "${XDG_STATE_HOME:-$HOME/.local/state}/scheme" \
        "${HOME}/Pictures/Wallpapers"
    ok "State and wallpaper directories ready."

    mkdir -p "$LOCAL_BIN"
    chmod +x "$SHELL_DIR"/bin/i-shell "$SHELL_DIR"/bin/i-shell-calendar "$SHELL_DIR"/bin/scheme "$SHELL_DIR"/bin/localsend-bridge.py
    install -Dm755 "$SHELL_DIR/bin/scheme" "$SHELL_DIR/bin/i-shell-calendar" "$SHELL_DIR/bin/i-shell" -t "$LOCAL_BIN/"
    ok "Installed helper binaries into $LOCAL_BIN"

    if [[ ":${PATH}:" != *":${LOCAL_BIN}:"* ]]; then
        warn "$LOCAL_BIN is not in your current PATH. Add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to your shell profile."
    fi

    mkdir -p "$QS_CONFIG_DIR"
    if [[ ! -e "$QS_CONFIG_DIR/i-shell" ]]; then
        ln -s "$SHELL_DIR" "$QS_CONFIG_DIR/i-shell"
        ok "Linked $QS_CONFIG_DIR/i-shell -> $SHELL_DIR"
    else
        ok "Quickshell config entry $QS_CONFIG_DIR/i-shell already exists."
    fi

    mkdir -p "$SYSTEMD_USER_DIR"
    ln -sf "$SHELL_DIR/systemd/i-shell.service" "$SYSTEMD_USER_DIR/i-shell.service"
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user daemon-reload || true
    fi
    ok "Linked systemd user unit (NOT enabled or started)."
}

# ── Run ─────────────────────────────────────────────────────────────────────
check_deps
setup_fonts
build_helpers
setup_shell_files

cat <<EOF

========================================================================
 I-Shell setup complete!
 Your current shell / compositor autostart was NOT modified.
========================================================================

1. TURN OFF YOUR CURRENT SHELL (e.g. Noctalia / Waybar) before starting:
     - If Noctalia is running as a systemd service:
         systemctl --user disable --now noctalia.service   # or noctalia-shell
     - Or stop any running Quickshell / bar process:
         pkill -x qs || true
     - And comment out or remove your old shell's autostart line from
       your compositor config (e.g. exec-once / spawn-at-startup).

2. TEST I-SHELL MANUALLY:
     Foreground (logs in terminal):
       qs -p "$SHELL_DIR"
     Background (detached from terminal):
       qs -d -p "$SHELL_DIR"

3. ENABLE AUTOSTART MANUALLY (choose ONE when you are ready):

   • Systemd user service (recommended):
       systemctl --user enable --now i-shell.service

   • Umbriel (~/.config/umbriel/config.toml) — add these lines:
       [include.optional]
       files = ["$SHELL_DIR/umbriel/i-shell.toml"]

   • Niri (~/.config/niri/config.kdl) — add this line:
       include "$SHELL_DIR/niri/i-shell.kdl"

   • Hyprland (~/.config/hypr/hyprland.conf) — add this line:
       source = $SHELL_DIR/hypr/i-shell.conf

========================================================================
EOF
