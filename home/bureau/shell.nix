# Noctalia : barre, lanceur, notifications, OSD, centre de contrôle, fond d'écran, verrouillage et veille.
# Couleurs, police et fond viennent de Stylix (cible noctalia) ; l'accent et l'icône suivent la saison.
# Les réglages faits dans l'interface de Noctalia sont temporaires : les reporter ici.
{ config, lib, ... }:

let
  accent = "#${config.bureau.accent}";
  # Icône Tabler de la saison, en tête de barre (ouvre le lanceur)
  icone = {
    "8fb8e8" = "snowflake";
    "f0a6c8" = "flower";
    "e8c46a" = "sun";
    "e8883e" = "leaf";
  }.${config.bureau.accent} or "trees";
in
{
  # Le fond d'écran est dessiné par Noctalia (transitions) : pas de hyprpaper en double
  stylix.targets.hyprpaper.enable = lib.mkForce false;
  services.hyprpaper.enable = lib.mkForce false;

  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    customPalettes.stylix.dark = {
      mPrimary = lib.mkForce accent;
      mHover = lib.mkForce accent;
    };

    settings = {
      shell = {
        setup_wizard_enabled = false;
        telemetry_enabled = false;
        polkit_agent = true; # fenêtres de mot de passe (gparted, etc.)
        avatar_path = "";
        date_format = "%A %e %B";
        time_format = "{:%H:%M}";
        corner_radius_scale = 1.15;
        launcher = { app_grid = false; sort_by_usage = true; };
        panel.transparency_mode = "soft";
        greeter_sync.auto_sync = true; # écran de connexion aux couleurs de la saison
        screenshot.directory ="${config.home.homeDirectory}/Images/Captures";
      };

      # Pas de thèmes générés par Noctalia pour les autres applis : Stylix s'en charge
      theme.templates = {
        enable_builtin_templates = false;
        enable_community_templates = false;
      };
      # Pas d'extensions téléchargées à l'exécution (rien hors de ce dépôt)
      plugins.auto_update = "none";

      bar.default = {
        position = "top";
        thickness = 38;
        margin_edge = 8; # barre flottante
        margin_ends = 14;
        radius = 16;
        background_opacity = 0.78;
        compositor_blur = true;
        capsule = true;
        capsule_opacity = 0.85;
        shadow = true;
        start = [ "saison" "workspaces" "active_window" ];
        center = [ "date" "clock" "weather" ];
        end = [ "media" "tray" "notifications" "clipboard" "network" "bluetooth" "volume" "control-center" "session" ];
      };

      widget = {
        saison = { type = "launcher"; glyph = icone; };
        workspaces = {
          style = "regular";
          labels_only_when_occupied = true;
          empty_color = "surface_variant";
        };
        date = { type = "clock"; format = "{:%a %d %b}"; };
        clock = { format = "{:%H:%M}"; tooltip_format = "{:%A %d %B %Y}"; };
      };

      notification = { position = "top_right"; width = 380; };
      osd.position = "bottom_center";

      # Le bureau est dessiné par hyprlax (panorama qui défile avec les bureaux).
      # Noctalia garde le chemin pour le greeter ; il ne peint plus le fond lui-même.
      wallpaper = {
        enabled = false;
        transition = [ "fade" "disc" ];
        transition_duration = 1200.0;
      };

      # Verrouillage : fond de la saison flouté
      lockscreen = {
        enabled = true;
        blurred_desktop = true;
        blur_intensity = 0.6;
        transition = [ "fade" ];
      };

      # Veille : verrouiller à 10 min, éteindre l'écran à 11 min. Jamais de mise en veille du PC
      # (Sunshine/Moonlight et Wake-on-LAN).
      idle.behavior = {
        lock.enabled = true;
        screen-off.enabled = true;
        lock-and-suspend.enabled = false;
      };

      # Lumière nocturne : écran plus chaud du coucher au lever du soleil (calculés pour la position
      # de la météo). Bouton « Lumière nocturne » dans le centre de contrôle pour la couper (jeux, photo).
      nightlight = {
        enabled = true;
        temperature_day = 6500;
        temperature_night = 4000;
      };

      # Météo (Open-Meteo) avec effets animés (neige, pluie…) sur le bureau.
      # Position : ville de la machine (bureau.ville, réglée dans hosts/<machine>/) ; sinon, à donner
      # ponctuellement dans Noctalia (Paramètres → Lieu, ou localisation auto par IP), gardé sur la machine.
      weather = { enabled = true; effects = true; unit = "metric"; };
      location = {
        auto_locate = false; # pas d'envoi de l'adresse IP par défaut
      } // lib.optionalAttrs (config.bureau.ville != null) { address = config.bureau.ville; };
    };
  };
}
