# hyprdroid

The latest [Hyprland](https://hypr.land) on the Android Linux Terminal (Debian VM), built with Nix, plus a Catppuccin Mocha rice.

![Screenshot](docs/screenshot.png)

Debian trixie only ships Hyprland 0.55 in backports. This flake builds **Hyprland 0.57.2** (Lua config) against a pinned nixpkgs and wraps it so it can find graphics drivers on a non-NixOS host.

## What you get

| Piece | Source | Notes |
|---|---|---|
| Hyprland 0.57.2 | Nix (`.#default`) | compiled by GitHub Actions, downloaded as an artifact |
| Hyprland 0.57.1 | Nix (`.#cached`) | prebuilt from cache.nixos.org, no compiling |
| `hyprdroid` | Nix | launcher: sets up Mesa for the Nix-built compositor |
| `hyprdroid-session` | Nix | swaps the VM display between Weston and Hyprland |
| fuzzel 1.15 | Nix | launcher menu; newer than Debian's so it works with touch |
| yazi | Nix | file manager; tap to highlight, tap again to open |
| `hyprdroid-gestures` | this repo | multi-finger touchscreen gestures (needs `python3-evdev`) |
| waybar, foot, mako, swaybg, grim, slurp, cliphist | apt | themed by `config/` |
| JetBrainsMono Nerd Font | GitHub release | bar icons |

## Requirements

- Debian 13 (trixie) or similar with `apt` and `sudo`; tested on aarch64 in the Android Terminal VM
- [Nix](https://nixos.org/download) (single-user is fine)
- The [GitHub CLI](https://cli.github.com) (`gh`), logged in, to download the prebuilt Hyprland
- About 2 GB of disk

## Install

```sh
git clone https://github.com/xdflatline/hyprdroid ~/src/hyprdroid
cd ~/src/hyprdroid

./install.sh            # latest Hyprland (0.57.2), prebuilt by this repo's GitHub Actions
./install.sh --cached   # or: 0.57.1 straight from cache.nixos.org
./install.sh --build    # or: compile 0.57.2 locally (slow, needs ~4 GB free RAM)
```

The installer:

1. installs the companion apps with `apt`
2. downloads JetBrainsMono Nerd Font into `~/.local/share/fonts`
3. downloads the Hyprland build artifact from the latest successful `build` workflow run, imports it into the Nix store, and adds the bundle to your Nix profile
4. symlinks `config/*` into `~/.config` (existing directories are renamed to `*.bak-<timestamp>`)

It is safe to re-run, and you can switch variants by running it again with a different flag.

### How the prebuilt Hyprland gets made

Compiling Hyprland inside the Android VM uses enough memory that Android kills the VM, so `.github/workflows/build.yml` does it on a GitHub arm64 runner instead:

- it runs on every push that touches `flake.nix` or `flake.lock`, and on demand (`gh workflow run build.yml`)
- it uploads one artifact, `hyprland-aarch64-linux`, holding the Hyprland store path (dependencies are not included; they come from cache.nixos.org)
- `install.sh` checks that the artifact matches the store path your checkout expects, so a stale artifact is refused instead of silently installed

After changing the flake: push, wait for the workflow (`gh run watch`), then run `./install.sh`. Artifacts are kept for 90 days; re-run the workflow if it has expired.

## Usage

Hyprland cannot run nested inside the VM's Weston session (Weston 14 is too old for it), so it takes over the display instead:

```sh
hyprdroid-session start    # stop Weston, start Hyprland on the display
hyprdroid-session stop     # quit Hyprland, Weston comes back
hyprdroid-session status
```

Running plain `hyprdroid` from a terminal inside Weston does the same swap. Do not start `Hyprland` or `start-hyprland` directly: nested, they abort with `invalid version for global wl_compositor` / `CBackend::create() failed`.

Open the Terminal app's display view to see it. **Nothing is enabled at boot**: after a VM restart you are back on Weston until you run `hyprdroid-session start` again.

### Controls

`SUPER` is the modifier; every shortcut also works with `ALT` in place of `SUPER`, for keyboards where SUPER never reaches the VM.

One-finger touches always go to the app, so gestures use two or three fingers. Gestures and window shortcuts act on the focused window; tap a window to focus it. "Bar" means a tappable button on waybar.

| Action | Keyboard | Touch |
|---|---|---|
| Launcher (fuzzel) | `SUPER + D` | 3 fingers swipe up, or 2 fingers draw a circle, or bar: droplet |
| New terminal (foot) | `SUPER + Return` | bar: `>_` |
| Close window | `SUPER + Q` | 3 fingers swipe down, or 2 fingers draw an X (two strokes), or bar: `×` |
| Next / previous workspace | `SUPER + CTRL + right / left` | 3 fingers swipe left / right |
| Switch to workspace 1..10 | `SUPER + 1..0` | bar: workspace dots |
| Move focus | `SUPER + arrows` | tap the window |
| Move window | `SUPER + SHIFT + arrows` | 2 fingers swipe in that direction |
| Move window to previous / next workspace | `SUPER + SHIFT + left / right` from the edge of the workspace | 2 fingers swipe left / right from the edge |
| Move window to workspace 1..10 | `SUPER + SHIFT + 1..0` | |
| Bigger / smaller window | `SUPER + =` / `SUPER + -` | 2 fingers pinch out / in |
| Toggle split direction | `SUPER + J` | bar: split icon |
| Next layout (dwindle / master / scrolling) | `SUPER + L` | bar: layout icon |
| Toggle floating | `SUPER + V` | bar: floating icon |
| Toggle fullscreen | `SUPER + F` | bar: fullscreen icon |
| Scratchpad / send window to it | `SUPER + S` / `SUPER + SHIFT + M` | |
| Clipboard history | `SUPER + C` | |
| Region screenshot to clipboard | `SUPER + SHIFT + S` | |
| Full screenshot to `~` | `Print` | |
| Move / resize with the mouse | `SUPER + drag LMB / RMB` | |
| Exit Hyprland (back to Weston) | `SUPER + SHIFT + E` | |

For typing, use Android's own keyboard.

The gestures come from `hyprdroid-gestures`, which reads the touchscreen directly. `install.sh` adds a udev rule (`config/udev/`) so the logged-in user may read it. Run `hyprdroid-gestures -v` to see what it recognises.

## Layout

```
flake.nix                 Hyprland build, launcher and session packages
.github/workflows/build.yml  compiles Hyprland on GitHub and uploads it
install.sh                apt packages, font, Nix profile, config symlinks
bin/hypr-run              runs spawned apps with Debian's graphics drivers
bin/hyprdroid-session     Weston <-> Hyprland display swap
bin/hyprdroid-gestures    touchscreen gestures
config/hypr/              hyprland.lua, colors.lua, wallpaper.png
config/{waybar,foot,fuzzel,mako,yazi}/
config/udev/              touchscreen access for the gestures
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

To move to a newer Hyprland, bump the two revisions in `flake.nix`, run `nix flake update`, push, and let the workflow build it.

## Uninstall

```sh
nix profile remove hyprdroid cached
rm ~/.config/{hypr,waybar,foot,fuzzel,mako,yazi}   # removes the symlinks only
```
