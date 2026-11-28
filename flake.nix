{
  description = "hyprdroid — latest Hyprland on Debian (Android Linux Terminal VM) via Nix, plus a Catppuccin rice";

  inputs = {
    # Dependency set: nixpkgs-unstable, fully cached on cache.nixos.org.
    nixpkgs.url = "github:NixOS/nixpkgs/4fe25e12eb9f4c744966dd3de5a05246cf098601";

    # Only used for the Hyprland source + version. nixpkgs master already has
    # v0.57.2, but its hyprtoolkit currently fails to build, so we take the
    # source from here and everything else from the pin above.
    nixpkgs-hyprland-src.url = "github:NixOS/nixpkgs/bb299c59596e12971e04ac9a0c6b0bec4ba0de54";
  };

  outputs = { self, nixpkgs, nixpkgs-hyprland-src }:
    let
      systems = [ "aarch64-linux" "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          newer = nixpkgs-hyprland-src.legacyPackages.${system};

          hyprland = pkgs.hyprland.overrideAttrs (_: {
            inherit (newer.hyprland) version src;
          });

          mesa = pkgs.mesa;

          # Debian's fuzzel (1.12) only understands mouse clicks, so on the
          # phone's touchscreen nothing in the launcher can be picked. Newer
          # releases handle wl_touch; it draws with cairo, so it needs no Mesa setup.
          fuzzel = pkgs.fuzzel;

          # File manager; ranger only scrolls by touch. The unwrapped build
          # leaves out the ~450 MB of optional previewers (ffmpeg, ImageMagick...).
          yazi = pkgs.yazi-unwrapped;

          # Touchscreen gestures. Runs on Debian's python3 with python3-evdev.
          gestures = pkgs.writeTextFile {
            name = "hyprdroid-gestures";
            destination = "/bin/hyprdroid-gestures";
            executable = true;
            text = builtins.readFile ./bin/hyprdroid-gestures;
          };

          # Nix binaries cannot see Debian's GPU drivers, so the launcher points
          # EGL/GBM at the Mesa from the same nixpkgs revision before starting
          # Hyprland. hypr-run is its counterpart, used by hyprland.lua: it
          # drops those overrides again so the Debian apps Hyprland spawns load
          # Debian's own drivers.
          hypr-run = pkgs.writeShellScriptBin "hypr-run" (builtins.readFile ./bin/hypr-run);

          session = pkgs.writeShellScriptBin "hyprdroid-session" (builtins.readFile ./bin/hyprdroid-session);

          mkBundle = hypr:
            let
              launcher = pkgs.writeShellScriptBin "hyprdroid" ''
                # Hyprland cannot nest inside the VM's Weston (it needs a newer
                # wl_compositor than Weston 14 offers). When started from a
                # terminal inside Weston, hand over to the display swap instead.
                if [ -n "''${WAYLAND_DISPLAY:-}" ] && systemctl --user is-active -q weston.service 2>/dev/null; then
                  echo "Running inside Weston: switching the display to Hyprland (hyprdroid-session start)." >&2
                  exec "$(dirname "$0")/hyprdroid-session" start
                fi

                export __EGL_VENDOR_LIBRARY_DIRS="${mesa}/share/glvnd/egl_vendor.d"
                export GBM_BACKENDS_PATH="${mesa}/lib/gbm"
                export LIBGL_DRIVERS_PATH="${mesa}/lib/dri"
                # yazi's share/ holds its .desktop file, so it shows up in fuzzel
                export XDG_DATA_DIRS="''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}:${yazi}/share"
                export PATH="${hypr-run}/bin:${hypr}/bin:${fuzzel}/bin:${yazi}/bin:${gestures}/bin:$PATH"
                exec ${hypr}/bin/Hyprland "$@"
              '';
            in
            pkgs.symlinkJoin {
              name = "hyprdroid-${hypr.version}";
              paths = [ launcher session hypr-run hypr fuzzel yazi gestures ];
              meta.mainProgram = "hyprdroid";
            };
        in
        {
          inherit hyprland mesa;

          # Latest release, compiled from source (needs ~15-30 min and several GB of RAM).
          default = mkBundle hyprland;

          # Previous point release straight from cache.nixos.org: no compiling.
          cached = mkBundle pkgs.hyprland;
        });

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.default}/bin/hyprdroid";
        };
      });
    };
}
