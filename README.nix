# ─────────────────────────────────────────────────────────────────────────────
# README.nix — brave-origin-nix
#
# Brave Origin (nightly) browser packaged as a Nix flake.
# Yes, the README is a .nix file. Everything is a .nix file.
# ─────────────────────────────────────────────────────────────────────────────
{
  # ── Updating ─────────────────────────────────────────────────────────────
  # Bump to the latest nightly. Patches pkgs/brave-origin.nix then commit and push.
  update = ''
    nix run .#update
  '';

  # ─────────────────────────────────────────────────────────────────────────
  # ── Run without installing ───────────────────────────────────────────────
  run = ''
    nix run github:legendarymsr/brave-origin-nix --no-write-lock-file --refresh
  '';

  # ─────────────────────────────────────────────────────────────────────────
  # ── On another distro (Nix as a package manager) ─────────────────────────
  # No NixOS needed; works on any x86_64 Linux distro with Nix installed.
  # Log out and back in once after installing so the app menu shows it.
  # Without the NixOS module the launcher uses --no-sandbox; see
  # sandboxing.manualSetup below (repeat after each reboot).
  otherDistro = {
    # 1. Official multi-user installer (nixos.org/download):
    installNix = ''
      sh <(curl -L https://nixos.org/nix/install) --daemon
    '';

    # 2. Turn on flakes, then open a new terminal:
    enableFlakes = ''
      mkdir -p ~/.config/nix
      echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
    '';

    # 3. Install into your profile and start it:
    install = ''
      nix profile install github:legendarymsr/brave-origin-nix
      brave-origin
    '';

    # Update later:
    update = ''
      nix profile upgrade --all --refresh
    '';
  };

  # ─────────────────────────────────────────────────────────────────────────
  # ── home-manager ─────────────────────────────────────────────────────────
  homeManager = {
    # Add to flake inputs:
    input = ''
      inputs.brave-origin.url = "github:legendarymsr/brave-origin-nix";
    '';

    # Add to home-manager configuration:
    config = ''
      imports = [ inputs.brave-origin.homeModules.brave-origin ];

      # Breaking change: was programs.brave-origin (now taken by home-manager's
      # own Chromium-family module). Rename to programs.brave-origin-nightly.
      programs.brave-origin-nightly = {
        enable          = true;
        defaultBrowser  = true;                              # optional
        extensions      = [ "cjpalhdlnbpafiamejdnhcphjbkeiagm" ]; # optional — CWS ID
        commandLineArgs = [ "--force-dark-mode" ];           # optional
      };
    '';

    options = {
      enable          = { type = "bool";            default = false; description = "Install brave-origin"; };
      defaultBrowser  = { type = "bool";            default = false; description = "Set as default browser for http/https/HTML"; };
      extensions      = { type = "list of strings"; default = [];    description = "Chrome Web Store extension IDs to install (External Extensions; user-removable)"; };
      commandLineArgs = { type = "list of strings"; default = [];    description = "Extra flags passed to the browser on startup"; };
    };
  };

  # ─────────────────────────────────────────────────────────────────────────
  # ── NixOS ────────────────────────────────────────────────────────────────
  # Sets up the chrome-sandbox setuid wrapper automatically via security.wrappers.
  nixos = ''
    inputs.brave-origin.url = "github:legendarymsr/brave-origin-nix";

    imports = [ inputs.brave-origin.nixosModules.brave-origin ];
    programs.brave-origin.enable = true;
  '';

  # ─────────────────────────────────────────────────────────────────────────
  # ── XFCE ─────────────────────────────────────────────────────────────────
  # The point of this flake is Brave Origin. XFCE is here purely so you don't
  # have to mess with multiple flakes. Stock XFCE, stays out of the way.
  # If you already have a desktop just ignore this.
  xfce = {
    keybindings = {
      "Super+b"       = "brave-origin";
      "Super+t"       = "terminal";
      "Super+e"       = "file manager (Thunar)";
      "Super+d"       = "desktop menu";
      "Super+Escape"  = "lock screen";
      "Super+h"       = "tile left";
      "Super+l"       = "tile right";
      "Super+k"       = "maximise";
      "Super+j"       = "minimise";
      "Super+Tab"     = "cycle windows";
      "Super+Shift+h" = "move to prev workspace";
      "Super+Shift+l" = "move to next workspace";
      "Print"         = "screenshot";
    };

    # One flake, one nixos-rebuild switch — browser + desktop + editor.
    oneFlakeExample = ''
      {
        inputs = {
          nixpkgs.url      = "github:nixos/nixpkgs/nixos-unstable";
          home-manager.url = "github:nix-community/home-manager";
          brave-origin.url = "github:legendarymsr/brave-origin-nix";
          # nixvim is re-exported by brave-origin — no extra input needed
        };

        outputs = { nixpkgs, home-manager, brave-origin, ... }: {
          nixosConfigurations.mymachine = nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            modules = [
              ./hardware-configuration.nix
              brave-origin.nixosModules.brave-origin
              brave-origin.nixosModules.xfce
              home-manager.nixosModules.home-manager
              {
                programs.brave-origin.enable = true;
                desktop.xfce.enable          = true;

                home-manager.users.youruser = {
                  imports = [
                    brave-origin.homeModules.brave-origin
                    brave-origin.homeModules.xfce
                    brave-origin.homeModules.nixvim
                  ];
                  programs.brave-origin-nightly.enable         = true;
                  programs.brave-origin-nightly.defaultBrowser = true;
                  desktop.xfce.enable                          = true;
                  programs.nixvim-simple.enable                = true;
                  home.stateVersion                            = "24.11";
                };
              }
            ];
          };
        };
      }
    '';
  };

  # ─────────────────────────────────────────────────────────────────────────
  # ── Sandboxing ────────────────────────────────────────────────────────────
  # NixOS module handles this automatically via security.wrappers.
  # Standalone nix run: never escalates itself; if /run/wrappers/bin/chrome-sandbox
  # is missing it warns on stderr and falls back to --no-sandbox.
  # Manual setup (/run is a tmpfs, so repeat after each reboot):
  sandboxing.manualSetup = ''
    sudo install -D -m 4755 -o root -g root \
      "$(nix build github:legendarymsr/brave-origin-nix --no-link --print-out-paths)/libexec/brave-origin-nightly/chrome-sandbox" \
      /run/wrappers/bin/chrome-sandbox
  '';

  # ─────────────────────────────────────────────────────────────────────────
  # ── Text editor ───────────────────────────────────────────────────────────
  # Minimal nixvim — no extra flake input needed, re-exported by this flake.
  textEditor = {
    enable = ''
      imports = [ inputs.brave-origin.homeModules.nixvim ];
      programs.nixvim-simple.enable = true;
    '';

    features = [ "relative numbers" "nixd (Nix LSP)" ];
  };
  # ─────────────────────────────────────────────────────────────────────────
}
