{ config, lib, pkgs, ... }:

{
  networking.hostName = "neyqoh-laptop";
  networking.networkmanager.enable = true;

  boot.loader = {
    efi = {
      canTouchEfiVariables = true;
      efiSysMountPoint = "/boot";
    };
    systemd-boot = {
      enable = true;
      configurationLimit = 5;
      editor = false;
    };
    timeout = 10;
  };

  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "fr_FR.UTF-8";
  console.keyMap = "fr";
  services.xserver.xkb = {
    layout = "fr,us";
    options = "grp:win_space_toggle";
  };

  programs.hyprland.enable = true;
  programs.hyprland.xwayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordlessSyncUsers = [ "neyqoh" ];
    cursorTheme = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Ice"; };
    settings.keyboard.layout = "fr";
  };
  services.displayManager.defaultSession = "hyprland";

  # Dalle intégrée morte (noir, rétroéclairage HS) : tout passe par l'écran branché en HDMI, que l'on
  # duplique pour voir le bureau en entier. Super + P change de mode à la volée (home/bureau/ecrans.nix).
  home-manager.users.neyqoh.bureau.ecranInterneMort = true;
  home-manager.users.neyqoh.bureau.modeEcran = "dupliquer";

  services.gnome.gnome-keyring.enable = true;
  security.pam.services.login.enableGnomeKeyring = true;
  # sudo sans mot de passe pour neyqoh : les IA (Claude Code, Grok) lancent rebuilds et commandes root seules.
  # Contrepartie : tout programme lancé par neyqoh peut devenir root.
  security.sudo.extraRules = [
    {
      users = [ "neyqoh" ];
      commands = [ { command = "ALL"; options = [ "NOPASSWD" ]; } ];
    }
  ];
  security.polkit.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  hardware.bluetooth.enable = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  # Optimus : Intel UHD 630 pour le bureau, RTX 2070 activée à la demande
  # via `nvidia-offload <commande>`.
  services.xserver.videoDrivers = [ "modesetting" "nvidia" ];
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  users.users.neyqoh = {
    isNormalUser = true;
    description = "Guillaume";
    extraGroups = [ "wheel" "networkmanager" "video" "input" "lp" "scanner" ];
  };

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nixpkgs.config.allowUnfree = true;

  xdg.portal.enable = true;
  services.gvfs.enable = true;
  services.printing.enable = true;
  programs.kdeconnect.enable = true;
  hardware.logitech.wireless.enable = true;

  environment.systemPackages = with pkgs; [
    git vim curl wget pciutils usbutils
  ];

  system.stateVersion = "26.11";
}
