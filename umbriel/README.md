# Umbriel integration

`I-Shell` is configured to run on **Umbriel** (`umbriel 0.1.0+`).

## Setup

Include `umbriel/i-shell.toml` in your `~/.config/umbriel/config.toml`:

```toml
[include.optional]
files = ["/mnt/nexus/Documents/Codes/Aetheris/QuickShell-git/I-Shell/umbriel/i-shell.toml"]
```

You can also validate your Umbriel config at any time with:

```sh
umbriel config validate
```

## Notes

- Layer blur rules are configured for `^i-shell-.*$` namespaces.
- Keybinds invoke `qs ipc call` targets (`launcher`, `overview`, `clipboard`, `session`, `screenshot`, `dashboard`, `popout`, `deck`, `summon`).
- If you run I-Shell via path (`qs -p /path/to/I-Shell`), update the `qs -c i-shell` commands in `umbriel/i-shell.toml` to `qs -p /path/to/I-Shell`.
