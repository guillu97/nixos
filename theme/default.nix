# Thème « forêt des saisons » (module NixOS).
# - Stylix applique palette, polices, curseur et fond à tout le système et aux applis.
# - L'hiver est la configuration de base ; printemps, été et automne sont des « spécialisations »
#   Home Manager (variantes complètes du bureau, construites d'avance).
# - La commande `saison` active la bonne variante selon la date : après chaque rebuild/démarrage
#   et chaque jour à 00:05. `saison <hiver|printemps|ete|automne>` pour en essayer une (jusqu'au lendemain).
{ config, lib, pkgs, ... }:

let
  saisons = import ./saisons.nix { inherit pkgs lib; };

  # Mettre une saison ici (ex. "automne") pour la garder toute l'année ; null = suit le calendrier.
  saisonForcee = null;

  hm = config.home-manager.users.neyqoh.home.activationPackage;

  saison = pkgs.writeShellScriptBin "saison" ''
    set -eu
    # Au démarrage, ce script tourne avant l'ouverture de session : /run/user n'existe pas.
    # Pointer dconf vers ce bus absent le fait échouer, et le service Home Manager avec.
    # Sans bus, l'activation en ouvre un à elle (dbus-run-session).
    runtime="/run/user/$(id -u)"
    if [ -S "$runtime/bus" ]; then
      export XDG_RUNTIME_DIR="$runtime"
      export DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus"
    else
      unset XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS
    fi
    choix="''${1:-${if saisonForcee == null then "auto" else saisonForcee}}"
    if [ "$choix" = auto ]; then
      j=$((10#$(date +%m%d)))   # équinoxes et solstices (à un jour près)
      if   [ $j -ge 1221 ] || [ $j -lt 320 ]; then choix=hiver
      elif [ $j -lt 621 ]; then choix=printemps
      elif [ $j -lt 922 ]; then choix=ete
      else choix=automne
      fi
    fi
    case "$choix" in
      hiver) cible=${hm} ;;
      printemps|ete|automne) cible=${hm}/specialisation/$choix ;;
      *) echo "usage : saison [auto|hiver|printemps|ete|automne]" >&2; exit 1 ;;
    esac
    actuelle=$(readlink -f "$HOME/.local/state/home-manager/gcroots/current-home" || true)
    if [ "$actuelle" = "$(readlink -f "$cible")" ]; then echo "Saison : $choix (déjà active)"; exit 0; fi
    echo "Saison : $choix"
    "$cible/activate"
  '';
in
{
  stylix = {
    enable = true;
    polarity = "dark";
    base16Scheme = saisons.hiver.schema;
    image = saisons.hiver.fond;
    fonts = {
      sansSerif = { package = pkgs.inter; name = "Inter"; };
      serif = config.stylix.fonts.sansSerif;
      monospace = { package = pkgs.nerd-fonts.jetbrains-mono; name = "JetBrainsMono Nerd Font"; };
      emoji = { package = pkgs.noto-fonts-color-emoji; name = "Noto Color Emoji"; };
      sizes = { applications = 11; desktop = 11; terminal = 12; popups = 11; };
    };
    cursor = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Ice"; size = 24; };
    icons = { enable = true; package = saisons.hiver.icones; dark = "Papirus-Dark"; light = "Papirus-Light"; };
    opacity.terminal = 0.92;
    targets.grub.enable = false; # écran de démarrage : phase 5 du plan
  };

  home-manager.users.neyqoh = {
    imports = [ ./accent.nix ./moments.nix ./webcams.nix ];
    bureau.accent = lib.mkDefault saisons.hiver.accent;
    bureau.fonds = lib.mkDefault saisons.hiver.fonds;
    bureau.heures = lib.mkDefault saisons.hiver.heures;

    specialisation = lib.mapAttrs (_: s: {
      configuration = {
        stylix.base16Scheme = lib.mkForce s.schema;
        stylix.image = lib.mkForce s.fond;
        stylix.icons.package = lib.mkForce s.icones;
        bureau.accent = lib.mkForce s.accent;
        bureau.fonds = lib.mkForce s.fonds;
        bureau.heures = lib.mkForce s.heures;
      };
    }) (removeAttrs saisons [ "hiver" ]);
  };

  environment.systemPackages = [ saison ];

  # Après chaque activation de Home Manager (rebuild, démarrage) : passer à la saison du jour
  systemd.services.home-manager-neyqoh.serviceConfig.ExecStartPost = "${saison}/bin/saison";

  # Changement de saison automatique à minuit passé
  systemd.user.services.saison = {
    description = "Thème de la saison";
    unitConfig.ConditionUser = "neyqoh";
    serviceConfig = { Type = "oneshot"; ExecStart = "${saison}/bin/saison"; };
  };
  systemd.user.timers.saison = {
    wantedBy = [ "timers.target" ];
    unitConfig.ConditionUser = "neyqoh";
    timerConfig = { OnCalendar = "*-*-* 00:05:00"; Persistent = true; };
  };
}
