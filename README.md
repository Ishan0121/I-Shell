# I-Shell (Umbriel, Niri & Hyprland)

A standalone desktop shell built with upstream [Quickshell](https://quickshell.org) (`quickshell-git`) in a Swiss/industrial paper-and-ink design language.

## Highlights

- **Window Overview (`Mod+Tab`):** Five selectable layouts (`Architectural Rail`, `Coverflow Carousel`, `Contact Grid`, `Indexed Ledger`, `Stepped Dossier`) with native Wayland `ext-image-copy-capture-v1` previews (`scripts/toplevel-capture`) on Umbriel/Niri and `ScreencopyView` on Hyprland.
- **Lock, Startup & Desktop Clock Variants:** Selectable styles in Settings → Appearance for the Lock Screen (`Split Lab`, `Centered Monolith`, `Minimal Console`), Startup Reveal (`Split Doors`, `Vertical Curtain`, `Aperture Fade`), and Desktop Clock (`Editorial`, `Stacked Slab`, `Chrono Panel`, `Minimal Rule`), plus synced `Desk Lyrics`.
- **Wallhaven Browser:** Built-in online wallpaper search with categories, purity (`SFW` / `Sketchy` / `NSFW`), sorting (`Toplist` including `All Time`), resolution/aspect/color filters, favorites, and per-display apply.
- **Launcher, Clipboard, K-Grid & Transfers:** Fuzzy app/window/action/calc/emoji launcher, `cliphist` clipboard manager, K-Grid quick workspace switcher, Night Light, OSD, notifications, and LocalSend/AirDrop file transfer.

## Requirements

- **Compositor:** Umbriel `0.1.0+`, Niri, or Hyprland
- **Shell:** `quickshell-git` (`0.3.2+`)
- **Core Utilities:** `curl`, `python3`, `wl-clipboard`, `cliphist`, `wtype`, `grim`, `slurp`, `libqalculate` (`qalc`), NetworkManager (`nmcli`), BlueZ (`bluetoothctl`), PipeWire (`wpctl`)
- **Native Window Previews (optional build):** `gcc`, `pkg-config`, `wayland-client`, `libturbojpeg`
- **Optional:** `wlsunset` (Night Light), `satty` (screenshot annotation), `ddcutil` (external monitor brightness), `brightnessctl` (internal backlight), `cava` (audio visualizer)

## Install

Run the setup script (checks dependencies, downloads bundled fonts/icons, builds `scripts/toplevel-capture`, creates `config.json`, and links the Quickshell config and systemd user unit without touching your compositor autostart):

```sh
./setup.sh
```

### Compositor Includes

- **Umbriel** (`~/.config/umbriel/config.toml`):
  ```toml
  [include.optional]
  files = ["/path/to/I-Shell/umbriel/i-shell.toml"]
  ```
- **Niri** (`~/.config/niri/config.kdl`):
  ```kdl
  include "/path/to/I-Shell/niri/i-shell.kdl"
  ```
- **Hyprland** (`~/.config/hypr/hyprland.conf`):
  ```ini
  source = /path/to/I-Shell/hypr/i-shell.conf
  ```

Start the shell manually:

```sh
qs -p /path/to/I-Shell
```

## Keybinds

| Keys | Action |
|---|---|
| `Mod` (Umbriel) / `Mod+Space` (Niri) | Launcher |
| `Mod+Tab` | Window Overview (cycle & focus) |
| `Mod+V` | Clipboard history (`cliphist`) |
| `Mod+D` | Dashboard |
| `Mod+N` | Notification center |
| `Mod+L` | Lock screen |
| `Mod+Shift+S` | Screenshot region |
| `Mod+X` | Control center & session power |
| `XF86AudioRaiseVolume` / `LowerVolume` / `Mute` | Output volume + OSD + sound feedback |
| `XF86AudioMicMute` | Microphone mute + OSD |
| `XF86MonBrightnessUp` / `Down` | Focused monitor / backlight brightness + OSD |

In the launcher, `>` opens actions, `=` calculates, `;` searches clipboard history, `:` searches emoji, and `@` switches open windows.

## Credits & Inspiration

The Swiss/industrial paper-and-ink **design language** and visual aesthetic of I-Shell are inspired by **[x-shell](https://github.com/Ishan0121/x-shell)** by [Ishan0121](https://github.com/Ishan0121). I-Shell keeps that design language as its visual foundation while reworking and expanding the features, compositor integrations, and interactive behavior.
