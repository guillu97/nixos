# Logiciels communs à toutes les machines : Flatpak (mode système) et Steam.
# Les réglages propres à une machine (session gamescope, Sunshine…) restent dans hosts/.
{ pkgs, ... }:

{
  # ---------- Flatpak ----------
  # Mode système : dépôt dans /var/lib/flatpak via flatpak-system-helper, les
  # applications sont donc installées pour tous les utilisateurs (pas en --user).
  services.flatpak.enable = true;
  xdg.portal.enable = true;

  # Flathub déclaré côté système, une fois pour toutes. Pas d'option déclarative
  # dans NixOS pour les dépôts : un oneshot au démarrage fait le travail.
  systemd.services.flathub-systeme = {
    description = "Déclarer le dépôt Flathub (système)";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flatpak-system-helper.service" ];
    path = [ pkgs.flatpak ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      flatpak remote-add --system --if-not-exists \
        flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    '';
  };

  # ---------- Steam ----------
  # Demande hardware.graphics.enable32Bit (réglé dans chaque hôte).
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true;
}
