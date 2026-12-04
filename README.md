# I-Shell (Umbriel & Niri)

A standalone desktop shell for **Umbriel** and **Niri**, built with upstream [Quickshell](https://quickshell.org) (`quickshell-git`) in a Swiss/industrial paper-and-ink design language.

## Requirements

- **Compositor**: Umbriel `0.1.0+` or Niri
- **Shell**: `quickshell-git` (`0.3.2+`)
- **Utilities**: `cliphist`, `wl-clipboard`, `wtype`, `grim`, `slurp`, `qalc`, NetworkManager, BlueZ, PipeWire (`wpctl`/`pw-play`)
- **Optional**: `wlsunset` (Night Light), `satty` (screenshot annotation), `ddcutil` (external monitor brightness), `brightnessctl` (internal backlight)

## Install

```sh
cd /mnt/nexus/Documents/Codes/Aetheris/QuickShell-git/I-Shell
cp config.example.json config.json
install -Dm755 bin/scheme bin/i-shell-calendar bin/i-shell -t ~/.local/bin/
ln -s "$PWD/systemd/i-shell.service" ~/.config/systemd/user/
systemctl --user daemon-reload
```

### Umbriel (`~/.config/umbriel/config.toml`)

```toml
[include.optional]
files = ["/mnt/nexus/Documents/Codes/Aetheris/QuickShell-git/I-Shell/umbriel/i-shell.toml"]
```

### Niri (`~/.config/niri/config.kdl`)

```kdl
include "/mnt/nexus/Documents/Codes/Aetheris/QuickShell-git/I-Shell/niri/i-shell.kdl"
```

Start the shell:

```sh
qs -p /mnt/nexus/Documents/Codes/Aetheris/QuickShell-git/I-Shell
```

## Keybinds

| Keys | Action |
|---|---|
| `Mod` (Umbriel) / `Mod+Space` (Niri) | Launcher |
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
