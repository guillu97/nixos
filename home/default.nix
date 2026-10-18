{ pkgs, ... }:

{
  imports = [ ./bureau/hyprland.nix ];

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

  # Fichiers (Nautilus) n'affiche pas les volumes système. Dolphin, si.
  # Ces signets les mettent dans la barre latérale.
  xdg.configFile."gtk-3.0/bookmarks" = {
    force = true;
    text = ''
      file:///mnt/donnees Disque Données
      file:///mnt/ssd SSDgames
      file:///mnt/jeux Disque Jeux
    '';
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

  home.packages = with pkgs; [
    # --- Bureau Hyprland ---
    fuzzel
    grim
    slurp
    wl-clipboard
    playerctl
    hyprlock
    hyprpicker
    brightnessctl
    pavucontrol
    nautilus

    # --- Dev ---
    claude-code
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
    baobab
    bleachbit
    fsearch
    solaar
    piper
    p7zip
    ledger-live-desktop
    unrar
    simple-scan
    freerdp
  ];

  # Session RDP Wayland vers l'hôte distant. Identifiants demandés à la connexion.
  xdg.desktopEntries.rdp-109 = {
    name = "Bureau distant";
    genericName = "RDP";
    comment = "Connexion vers 109.199.122.90";
    # Le serveur refuse NLA et TLS. Taille fixe : /dynamic-resolution et le son coupaient la session juste après la connexion.
    exec = "sdl-freerdp /v:109.199.122.90 /sec:rdp /cert:ignore /size:1920x1080 /bpp:32 +clipboard /audio-mode:2";
    icon = "network-workgroup";
    terminal = false;
    categories = [ "Network" "RemoteAccess" ];
  };
}
