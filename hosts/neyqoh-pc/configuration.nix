{ config, lib, pkgs, ... }:

{
  # ---------- Démarrage ----------
  # Le PC démarre en BIOS legacy (pas d'UEFI) : GRUB sur le SSD Samsung (chemin stable, pas /dev/sdX)
  boot.loader.grub = {
    enable = true;
    device = "/dev/disk/by-id/ata-Samsung_SSD_850_EVO_250GB_S3R0NF0JB03798Y";
    fsIdentifier = "provided"; # requis pour les sous-volumes btrfs
    configurationLimit = 10;
  };
  # Noyau récent : pilote Wi-Fi RTL8851BU (TP-Link TX10UB) inclus à partir de 6.17
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # ---------- Réseau ----------
  networking.hostName = "neyqoh-pc";
  networking.networkmanager.enable = true;
  services.tailscale.enable = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  # Wake-on-LAN (Intel I218-V, MAC AC:9E:17:83:4C:CA) : magic packet, à chaque apparition de l'interface
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", NAME=="eno1", RUN+="${pkgs.ethtool}/bin/ethtool -s eno1 wol g"
    # Écran débranché en cours de route : réessayer l'écran virtuel
    ACTION=="change", SUBSYSTEM=="drm", TAG+="systemd", ENV{SYSTEMD_WANTS}="ecran-virtuel.service"
  '';

  # ---------- Région ----------
  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "fr_FR.UTF-8";
  console.keyMap = "fr";
  services.xserver.xkb.layout = "fr";

  # ---------- Bureau : Hyprland (configuré dans home/bureau) + KDE Plasma en secours ----------
  programs.hyprland.enable = true;
  programs.hyprland.xwayland.enable = true;
  services.desktopManager.plasma6.enable = true; # session de secours, à choisir sur l'écran de connexion
  # Écran de connexion : Noctalia Greeter (greetd). Il reprend le fond et les couleurs de Noctalia,
  # donc la saison, à chaque changement (shell.greeter_sync.auto_sync dans home/bureau/shell.nix).
  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordlessSyncUsers = [ "neyqoh" ]; # synchro de l'apparence sans mot de passe (rien d'autre)
    cursorTheme = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Ice"; };
    settings.keyboard.layout = "fr";
  };
  services.displayManager.defaultSession = "hyprland";
  # Sans écran physique, l'écran virtuel pose /run/ecran-virtuel avant greetd.
  # La session s'ouvre alors toute seule (Sunshine démarre avec elle).
  # Avec l'écran branché, ce script se termine et le greeter Noctalia s'affiche.
  services.greetd.settings.initial_session = {
    user = "neyqoh";
    command = pkgs.writeShellScript "session-si-ecran-virtuel" ''
      if [ -f /run/ecran-virtuel ]; then
        exec ${config.programs.hyprland.package}/bin/start-hyprland
      fi
      exit 0
    '';
  };
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1"; # applis Electron/Chromium en Wayland natif
    LIBVA_DRIVER_NAME = "nvidia";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };
  xdg.portal.enable = true;
  services.gvfs.enable = true; # Fichiers (Nautilus) : volumes de disques.nix dans la barre latérale
  security.polkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;
  hardware.bluetooth.enable = true;

  # ---------- NVIDIA RTX 5060 (Blackwell : pilote « open » obligatoire) ----------
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  # Le pilote open reste coincé dans sa coupure PCI (écran déjà noir, ventilateurs
  # allumés, l'ACPI n'est jamais atteint). Les journaux montrent un arrêt utilisateur
  # complet. Décharger les modules une fois la session graphique arrêtée contourne ça.
  systemd.services.nvidia-unload-on-shutdown = {
    description = "Décharge NVIDIA avant l'extinction";
    wantedBy = [ "multi-user.target" ];
    before = [
      "display-manager.service"
      "sunshine.service"
      "docker.service"
      "shutdown.target"
    ];
    after = [ "umount.target" ];
    conflicts = [ "shutdown.target" ];
    unitConfig.DefaultDependencies = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStopSec = 20;
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = pkgs.writeShellScript "nvidia-unload" ''
        modprobe=${pkgs.kmod}/bin/modprobe
        for _ in 1 2 3 4 5 6 7 8 9 10; do
          if "$modprobe" -r nvidia_drm nvidia_modeset nvidia_uvm nvidia; then
            echo "Modules NVIDIA déchargés"
            exit 0
          fi
          sleep 0.5
        done
        echo "Modules NVIDIA encore utilisés, extinction quand même" >&2
        exit 0
      '';
    };
  };

  # ---------- Utilisateur ----------
  users.users.neyqoh = {
    isNormalUser = true;
    description = "Guillaume";
    extraGroups = [ "wheel" "networkmanager" "video" "input" "lp" "scanner" "docker" ];
  };

  # ---------- Nix ----------
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  # Claude Code, Steam, Discord, VS Code, REAPER, Spotify, Chrome, ngrok… sont propriétaires
  nixpkgs.config.allowUnfree = true;

  # Exécuter les binaires génériques (outils téléchargés, AppImage…)
  programs.nix-ld.enable = true;
  services.flatpak.enable = true;
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  # ---------- Jeux ----------
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    gamescopeSession.enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true;

  # Streaming : Sunshine (serveur). Sans écran branché, ecran-virtuel (plus bas)
  # présente la prise HDMI comme connectée pour que la capture KMS ait une image.
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true; # capture KMS
    openFirewall = true;
    # Réglages repris de Windows (sans adapter_name). Gérés ici : l'interface web ne peut plus les changer.
    settings = {
      encoder = "nvenc";
      locale = "fr";
      min_threads = 4;
      nvenc_h264_cavlc = "enabled";
      nvenc_preset = 1;
    };
    applications.apps = [
      { name = "Desktop"; image-path = "desktop.png"; }
      {
        name = "Steam Big Picture";
        image-path = "steam.png";
        detached = [ "setsid steam steam://open/bigpicture" ];
        prep-cmd = [ { do = ""; undo = "setsid steam steam://close/bigpicture"; } ];
      }
    ];
  };

  # Aucune sortie DRM connectée : réinjecter l'EDID du Samsung sur HDMI-A-1 et
  # forcer la prise. Sunshine capture alors cet écran, et Moonlight peut s'y connecter.
  systemd.services.ecran-virtuel = {
    description = "Écran virtuel quand aucun écran n'est branché";
    wantedBy = [ "display-manager.service" ];
    before = [ "display-manager.service" ];
    after = [ "systemd-udevd.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "ecran-virtuel" ''
        set -u
        flag=/run/ecran-virtuel
        edid=${./edid-s27d390.bin}
        for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
          if ls /sys/class/drm/card*-HDMI-A-1/status >/dev/null 2>&1; then
            break
          fi
          sleep 1
        done
        for st in /sys/class/drm/card*-*/status; do
          [ -e "$st" ] || continue
          if [ "$(cat "$st")" = connected ]; then
            echo "Un écran est branché ($st)"
            exit 0
          fi
        done
        if [ ! -d /sys/kernel/debug/dri ]; then
          mount -t debugfs none /sys/kernel/debug || true
        fi
        force=""
        for d in /sys/kernel/debug/dri/*/HDMI-A-1 /sys/kernel/debug/dri/*/DP-1; do
          if [ -e "$d/edid_override" ] && [ -e "$d/force" ]; then
            force=$d
            break
          fi
        done
        if [ -z "$force" ]; then
          echo "Pas de prise à forcer dans debugfs ; Hyprland créera une sortie headless" >&2
          touch "$flag"
          exit 0
        fi
        cat "$edid" > "$force/edid_override"
        echo on > "$force/force"
        echo "Écran virtuel sur $force"
        touch "$flag"
      '';
    };
  };

  # ---------- Services ----------
  # Ollama (IA locale) retiré : la compilation CUDA est très longue. À remettre plus tard :
  # services.ollama = { enable = true; package = pkgs.ollama-cuda; };
  virtualisation.docker.enable = true;
  hardware.nvidia-container-toolkit.enable = true;
  services.printing = {
    enable = true;
    drivers = [ pkgs.hplip ];
  };
  hardware.logitech.wireless.enable = true; # Solaar (récepteurs Bolt/Unifying)
  programs.kdeconnect.enable = true;
  hardware.ledger.enable = true; # règles udev pour Ledger Live
  services.openssh.enable = false;

  # ---------- Paquets système ----------
  environment.systemPackages = with pkgs; [
    # Le greeter lit les sessions dans XDG_DATA_DIRS : y exposer toutes les sessions (Plasma de secours, Steam…)
    config.services.displayManager.sessionData.desktops
    # Session « Hyprland (uwsm-managed) » masquée : UWSM n'est pas utilisé (la session classique suffit)
    (lib.hiPrio (writeTextDir "share/wayland-sessions/hyprland-uwsm.desktop" "[Desktop Entry]\nName=Hyprland (uwsm-managed)\nType=Application\nExec=false\nHidden=true\nNoDisplay=true\n"))
    git
    vim
    curl
    wget
    pciutils
    usbutils
    ethtool
    ntfs3g
    nvtopPackages.nvidia
  ];

  # Bureau : réglages propres à cette machine (le reste du bureau est commun, voir home/ et theme/)
  home-manager.users.neyqoh.bureau.ville = "Fontenay-aux-Roses, France";

  # Ne jamais changer après l'installation : version de NixOS de la première installation
  system.stateVersion = "26.05";
}
