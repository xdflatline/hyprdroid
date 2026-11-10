# hyprdroid

The latest [Hyprland](https://hypr.land) on the Android Linux Terminal (Debian VM), built with Nix, plus a Catppuccin Mocha rice.

![Screenshot](docs/screenshot.png)

Debian trixie only ships Hyprland 0.55 in backports. This flake builds **Hyprland 0.57.2** (Lua config) against a pinned nixpkgs and wraps it so it can find graphics drivers on a non-NixOS host.

## What you get

| Piece | Source | Notes |
|---|---|---|
| Hyprland 0.57.2 | Nix (`.#default`) | compiled from source |
| Hyprland 0.57.1 | Nix (`.#cached`) | prebuilt from cache.nixos.org, no compiling |
| `hyprdroid` | Nix | launcher: sets up Mesa for the Nix-built compositor |
| `hyprdroid-session` | Nix | swaps the VM display between Weston and Hyprland |
| waybar, foot, fuzzel, mako, swaybg, grim, slurp, cliphist | apt | themed by `config/` |
| JetBrainsMono Nerd Font | GitHub release | bar icons |

## Requirements

- Debian 13 (trixie) or similar with `apt` and `sudo`; tested on aarch64 in the Android Terminal VM
- [Nix](https://nixos.org/download) (single-user is fine)
- About 2 GB of disk; for the source build, 15-30 minutes and around 4 GB of free RAM

## Install

```sh
git clone https://github.com/xdflatline/hyprdroid ~/src/hyprdroid
cd ~/src/hyprdroid

./install.sh            # latest Hyprland (0.57.2), compiled from source
./install.sh --cached   # or: prebuilt 0.57.1, ready in a couple of minutes
```

The installer:

1. installs the companion apps with `apt`
2. downloads JetBrainsMono Nerd Font into `~/.local/share/fonts`
3. adds the Hyprland bundle to your Nix profile
4. symlinks `config/*` into `~/.config` (existing directories are renamed to `*.bak-<timestamp>`)

It is safe to re-run, and switching between the two variants is just a matter of running it again with or without `--cached`.

### Source build tips (Android VM)

- Keep the Terminal app in the foreground. Android kills the VM when it is backgrounded or under memory pressure, and an interrupted compile starts over.
- The build uses 3 parallel jobs by default. Lower it if the compiler crashes: `HYPRDROID_CORES=2 ./install.sh`.
- If it keeps getting killed, use `--cached` and retry the source build later.

## Usage

Hyprland cannot run nested inside the VM's Weston session (Weston 14 is too old for it), so it takes over the display instead:

```sh
hyprdroid-session start    # stop Weston, start Hyprland on the display
hyprdroid-session stop     # quit Hyprland, Weston comes back
hyprdroid-session status
```

Open the Terminal app's display view to see it. **Nothing is enabled at boot**: after a VM restart you are back on Weston until you run `hyprdroid-session start` again.

### Keys

`SUPER` is the modifier; every bind also works with `ALT` for keyboards where SUPER never reaches the VM.

| Keys | Action |
|---|---|
| `SUPER + Return` | terminal (foot) |
| `SUPER + D` | launcher (fuzzel) |
| `SUPER + Q` | close window |
| `SUPER + V` | toggle floating |
| `SUPER + J` | toggle split direction |
| `SUPER + arrows` | move focus |
| `SUPER + 1..0` | switch workspace |
| `SUPER + SHIFT + 1..0` | move window to workspace |
| `SUPER + S` / `SUPER + SHIFT + M` | scratchpad / send window to it |
| `SUPER + C` | clipboard history |
| `SUPER + SHIFT + S` | region screenshot to clipboard |
| `Print` | full screenshot to `~` |
| `SUPER + SHIFT + E` | exit Hyprland (back to Weston) |
| `SUPER + drag LMB / RMB` | move / resize window |

## Layout

```
flake.nix                 Hyprland build, launcher and session packages
install.sh                apt packages, font, Nix profile, config symlinks
bin/hypr-run              runs spawned apps with Debian's graphics drivers
bin/hyprdroid-session     Weston <-> Hyprland display swap
config/hypr/              hyprland.lua, colors.lua, wallpaper.png
config/{waybar,foot,fuzzel,mako}/
scripts/gen-wallpaper.py  regenerates the wallpaper
```

## Customising

- **Colours**: `config/hypr/colors.lua`, plus the palette at the top of `config/waybar/style.css` and the `[colors]` sections of the foot, fuzzel and mako configs.
- **Scale**: the VM display changes resolution with the host window. `hyprland.lua` uses 2x when the display is at least 2000 px wide and 1x otherwise; change `HIDPI_MIN_WIDTH` to taste.
- **Effects**: blur is off and animations are short because the VM renders in software (llvmpipe). On a real GPU, set `blur.enabled = true` in `hyprland.lua`.
- **Wallpaper**: `python3 scripts/gen-wallpaper.py 3840 1600 config/hypr/wallpaper.png` (needs `python3-numpy python3-pil`). Any size works; the default is ultrawide.

Hyprland reloads `hyprland.lua` on save. Restart waybar with `pkill waybar; hypr-run waybar &`.

## How the Nix part works

- `nixpkgs` is pinned to a nixpkgs-unstable revision whose Hyprland dependencies are all in the binary cache.
- `nixpkgs-hyprland-src` is a newer nixpkgs revision used only for the Hyprland 0.57.2 source. (Its own Hyprland package did not build at the time because of a `hyprtoolkit` / `hyprgraphics` mismatch.)
- Nix programs cannot see Debian's Mesa, so `hyprdroid` points `__EGL_VENDOR_LIBRARY_DIRS`, `GBM_BACKENDS_PATH` and `LIBGL_DRIVERS_PATH` at the Mesa from the same nixpkgs revision. `hypr-run` unsets them again for the Debian apps that Hyprland launches.

To move to a newer Hyprland, bump the two revisions in `flake.nix` and run `nix flake update`.

## Uninstall

```sh
nix profile remove hyprdroid cached
rm ~/.config/{hypr,waybar,foot,fuzzel,mako}   # removes the symlinks only
```
