{ pkgs, ... }:

let
  # FHS du lanceur. appimage-run n'a pas /lib/ld-linux.so.2 (Wine sort avec le
  # code 70). steam-run l'a, mais pas GTK ni NSS, donc Electron ne démarre pas.
  # multiArch pose le lien du chargeur 32 bits ; les libs graphiques restent en 64 bits.
  xodus-run = pkgs.buildFHSEnv {
    name = "xodus-run";
    multiArch = true;
    targetPkgs = pkgs: with pkgs; [
      bash
      coreutils
      gtk3
      nss
      nspr
      atk
      at-spi2-atk
      at-spi2-core
      libxcomposite
      pango
      cairo
      gdk-pixbuf
      glib
      zlib
      freetype
      fontconfig
      alsa-lib
      cups
      dbus
      expat
      openssl
      libx11
      libxcb
      udev
      libxext
      libxfixes
      libxrandr
      libxrender
      libxi
      libxcursor
      libxdamage
      libdrm
      wayland
      libxkbcommon
      libgbm
      vulkan-loader
    ];
    # Wine charge les polices et le chiffrement (bcrypt) en 32 et 64 bits.
    # FreeType ouvre libharfbuzz au démarrage ; sans GnuTLS l'enregistrement du jeu échoue.
    multiPkgs = pkgs: with pkgs; [
      glibc
      libGL
      vulkan-loader
      freetype
      harfbuzz
      gnutls
    ];
    runScript = pkgs.writeShellScript "xodus-run" ''
      exec "$@"
    '';
  };
  # Lanceur Microsoft Store. L'AppImage vit dans ~/.local (mis à jour à la main).
  # On l'extrait : le binfmt NixOS renverrait sinon vers appimage-run.
  xodus-nexus = pkgs.writeShellScriptBin "xodus-nexus" ''
    export VK_DRIVER_FILES="''${VK_DRIVER_FILES:-/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json}"
    # Le script proton du runtime commence par #!/usr/bin/env python3 et importe ctypes.
    export PATH="${pkgs.python3}/bin:''${PATH}"
    # Electron du lanceur refuse Wayland + Vulkan. Les jeux héritent quand même de l'ICD.
    unset NIXOS_OZONE_WL
    export ELECTRON_OZONE_PLATFORM_HINT=x11
    img="$HOME/.local/opt/xodus-nexus/Xodus-Nexus.AppImage"
    root="$HOME/.local/share/xodus-nexus/launcher"
    stamp="$root/.source-stamp"
    if [ ! -f "$img" ]; then
      printf 'AppImage introuvable : %s\n' "$img" >&2
      exit 1
    fi
    sig=$(stat -c '%s-%Y' "$img")
    if [ ! -x "$root/xodus-nexus" ] || [ "$(cat "$stamp" 2>/dev/null || true)" != "$sig" ]; then
      tmp="$root.tmp"
      rm -rf "$tmp"
      mkdir -p "$tmp"
      offset=
      while IFS=: read -r cand _; do
        if ${pkgs.squashfsTools}/bin/unsquashfs -s -o "$cand" "$img" >/dev/null 2>&1; then
          offset=$cand
          break
        fi
      done < <(${pkgs.gnugrep}/bin/grep -aob hsqs "$img")
      if [ -z "$offset" ]; then
        printf 'Squashfs introuvable dans %s\n' "$img" >&2
        exit 1
      fi
      ${pkgs.squashfsTools}/bin/unsquashfs -q -o "$offset" -d "$tmp" "$img"
      printf '%s\n' "$sig" > "$tmp/.source-stamp"
      rm -rf "$root"
      mv "$tmp" "$root"
    fi
    export LD_LIBRARY_PATH="$root/usr/lib''${LD_LIBRARY_PATH:+:}$LD_LIBRARY_PATH"
    exec ${xodus-run}/bin/xodus-run "$root/xodus-nexus" --ozone-platform=x11 "$@"
  '';

  # Le wrapper d'OBS ne voit pas les libs du pilote : obs-nvenc-test échoue sur
  # « Cannot load libnvidia-encode.so.1 » et NVENC disparaît des encodeurs.
  # obs-multi-rtmp : diffusion simultanée Twitch + YouTube + TikTok.
  obs-studio = pkgs.symlinkJoin {
    name = "obs-studio-nvenc";
    paths = [
      (pkgs.wrapOBS {
        plugins = with pkgs.obs-studio-plugins; [ obs-multi-rtmp ];
      })
    ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for prog in obs obs-nvenc-test; do
        wrapProgram $out/bin/$prog --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib
      done
    '';
  };
in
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

  # Tailscale : icône dans la barre (zone de notification), à l'ouverture de session.
  services.tailscale-systray.enable = true;

  # Logitech : garde la molette en résolution normale. Le noyau rallume le mode
  # haute résolution (×8) à chaque réveil de la souris ; Solaar réapplique le réglage.
  systemd.user.services.solaar = {
    Unit = {
      Description = "Solaar (molette Logitech)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.solaar}/bin/solaar -w hide";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # KDE Connect : icône dans la zone de notification. Le démon est activé côté système
  # (`programs.kdeconnect`, `configuration.nix`) et démarre tout seul par D-Bus, mais sans
  # l'indicateur il n'y a ni retour visuel ni accès rapide depuis la barre.
  # iPhone : le presse-papiers ne remonte que du téléphone vers le PC, via « Push clipboard »
  # dans l'app — iOS interdit à une app de lire le presse-papiers en arrière-plan.
  systemd.user.services.kdeconnect-indicator = {
    Unit = {
      Description = "KDE Connect (icône de la barre)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnect-indicator";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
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

    xodus-nexus
  ];

  # Session RDP Wayland vers l'hôte distant. Identifiants demandés à la connexion.
  xdg.desktopEntries.xodus-nexus = {
    name = "Nexus Launcher";
    genericName = "Microsoft Store";
    comment = "Jeux Microsoft Store et PC Game Pass (compte déjà acheté)";
    exec = "${xodus-nexus}/bin/xodus-nexus";
    icon = "applications-games";
    terminal = false;
    categories = [ "Game" ];
  };

  xdg.desktopEntries.rdp-109 = {
    name = "Bureau distant";
    genericName = "RDP";
    comment = "Connexion vers 109.199.122.90";
    # Le serveur refuse NLA et TLS. Résolution dynamique et son coupent la session. Le presse-papiers tient sans eux.
    exec = "sdl-freerdp /v:109.199.122.90 /sec:rdp /cert:ignore /size:1280x720 /bpp:32 +clipboard /audio-mode:2";
    icon = "network-workgroup";
    terminal = false;
    categories = [ "Network" "RemoteAccess" ];
  };
}
