{ pkgs, ... }:

{
  home.username = "neyqoh";
  home.homeDirectory = "/home/neyqoh";
  home.stateVersion = "26.05";

  programs.git = {
    enable = true;
    settings.user = {
      name = "guillu97";
      email = "guillaume.farge@efrei.net";
    };
  };
  programs.gh.enable = true;
  programs.bash.enable = true;

  # Dossiers utilisateur en français (Vidéos, Téléchargements…), créés au besoin
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };

  # VS Code : réglages repris de Windows (settings.json est géré ici, plus dans l'appli)
  programs.vscode = {
    enable = true;
    profiles.default.userSettings = {
      "github.copilot.nextEditSuggestions.enabled" = true;
      "[rust]"."editor.defaultFormatter" = "rust-lang.rust-analyzer";
      "git.autofetch" = true;
      "claudeCode.preferredLocation" = "panel";
    };
  };

  # OneDrive : montage rclone à l'ouverture de session.
  # Prérequis, une fois à la main (le jeton est un secret) : `rclone config` -> remote « onedrive ».
  systemd.user.services.rclone-onedrive = {
    Unit = {
      Description = "OneDrive (rclone mount)";
      After = [ "network-online.target" ];
      ConditionPathExists = "%h/.config/rclone/rclone.conf";
    };
    Service = {
      Type = "notify";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/OneDrive";
      ExecStart = "${pkgs.rclone}/bin/rclone mount onedrive: %h/OneDrive --vfs-cache-mode full";
      ExecStop = "/run/wrappers/bin/fusermount3 -u %h/OneDrive";
      Restart = "on-failure";
      RestartSec = 30;
    };
    Install.WantedBy = [ "default.target" ];
  };

  # ---------- Bureau Hyprland : le fichier à modifier pour personnaliser ----------
  wayland.windowManager.hyprland = {
    # stateVersion 26.05 => Lua par défaut ; nos settings sont au format hyprlang
    configType = "hyprlang";
    enable = true;
    settings = {
      "$mod" = "SUPER";
      monitor = ",preferred,auto,1";
      exec-once = [ "waybar" "mako" "hyprpaper" ];
      input.kb_layout = "fr";
      general = {
        gaps_in = 6;
        gaps_out = 12;
        border_size = 2;
        "col.active_border" = "rgba(89b4faff) rgba(cba6f7ff) 45deg";
        "col.inactive_border" = "rgba(313244ff)";
        layout = "dwindle";
      };
      decoration = {
        rounding = 12;
        blur = {
          enabled = true;
          size = 6;
          passes = 3;
        };
        shadow.enabled = true;
      };
      animations.enabled = true;
      bind = [
        "$mod, Return, exec, kitty"
        "$mod, D, exec, fuzzel"
        "$mod, Q, killactive"
        "$mod, F, fullscreen"
        "$mod, V, togglefloating"
        "$mod SHIFT, E, exit"
        ", Print, exec, grim -g \"$(slurp)\" - | wl-copy"
      ];
      bindm = [
        "$mod, mouse:272, movewindow"
        "$mod, mouse:273, resizewindow"
      ];
    };
  };
  programs.waybar.enable = true;
  programs.kitty.enable = true;
  services.mako.enable = true;
  services.hyprpaper.enable = true;

  home.packages = with pkgs; [
    # --- Bureau Hyprland ---
    fuzzel
    grim
    slurp
    wl-clipboard
    hyprlock
    hyprpicker
    brightnessctl
    pavucontrol
    nautilus
    nerd-fonts.jetbrains-mono
    inter
    papirus-icon-theme
    catppuccin-gtk

    # --- Dev ---
    claude-code
    ghostty
    nodejs
    fnm
    uv
    go
    rustup
    dotnet-sdk_8
    ffmpeg
    mkcert
    nssTools
    ngrok
    rclone
    openssl

    # --- Jeux ---
    heroic
    lutris
    protonup-qt
    mangohud
    moonlight-qt

    # --- Internet / communication ---
    brave
    google-chrome
    discord
    qbittorrent
    tailscale

    # --- Multimédia ---
    obs-studio
    reaper
    yabridge
    yabridgectl
    vlc
    spotify
    pinta
    qpwgraph
    flameshot

    # --- Bureautique / utilitaires ---
    libreoffice
    onlyoffice-desktopeditors
    kdePackages.okular
    pdfarranger
    gparted
    baobab
    bleachbit
    fsearch
    solaar
    piper
    p7zip
    ledger-live-desktop
    unrar
    simple-scan
  ];
}
