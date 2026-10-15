# Hyprland : fenêtres, animations, raccourcis. Les couleurs viennent de Stylix et de la saison (bureau.accent).
{ config, lib, ... }:

let
  c = config.lib.stylix.colors;
  accent = config.bureau.accent;
in
{
  wayland.windowManager.hyprland = {
    # stateVersion 26.05 => Lua par défaut ; nos settings sont au format hyprlang
    configType = "hyprlang";
    enable = true;
    settings = {
      "$mod" = "SUPER";
      monitor = ",preferred,auto,1";
      input.kb_layout = "fr";

      general = {
        gaps_in = 6;
        gaps_out = 14;
        border_size = 2;
        "col.active_border" = lib.mkForce "rgb(${accent}) rgb(${c.base0E}) 45deg";
        layout = "dwindle";
      };

      decoration = {
        rounding = 14;
        active_opacity = 1.0;
        inactive_opacity = 0.96;
        blur = {
          enabled = true;
          size = 8;
          passes = 3;
          vibrancy = 0.2;
          noise = 0.02;
        };
        shadow = {
          enabled = true;
          range = 24;
          render_power = 3;
          color = lib.mkForce "rgba(00000066)";
        };
      };

      animations = {
        enabled = true;
        bezier = [
          "doux, 0.25, 1, 0.5, 1"
          "rebond, 0.34, 1.4, 0.64, 1"
          "lin, 0, 0, 1, 1"
        ];
        animation = [
          "windowsIn, 1, 5, rebond, popin 85%"
          "windowsOut, 1, 4, doux, popin 90%"
          "windowsMove, 1, 5, doux"
          "fade, 1, 6, doux"
          "layers, 1, 5, doux, fade"
          "workspaces, 1, 6, doux, slidefade 15%"
          "border, 1, 10, doux"
          "borderangle, 1, 80, lin, loop"
        ];
      };

      dwindle = {
        preserve_split = true;
      };

      # Règles (syntaxe Hyprland ≥ 0.53 : « match:… , effet on »)
      windowrule = [
        # Jeux : plein écran net, sans flou ni transparence, tearing autorisé (latence minimale)
        "match:class ^(steam_app_.*|gamescope|.*\\.exe)$, immediate on, no_blur on, opaque on"
        "match:class ^(steam)$, no_blur on"
        # Petits utilitaires flottants et centrés
        "match:class ^(org.pulseaudio.pavucontrol|org.rncbc.qpwgraph|blueman-manager|nm-connection-editor|solaar)$, float on, center on, size 960 640"
        "match:title ^(Picture-in-Picture|Picture in picture)$, float on, pin on, keep_aspect_ratio on"
        "match:title ^(Ouvrir un fichier|Enregistrer sous|Open File|Save As).*$, float on, center on"
      ];
      # Flou derrière la barre et les panneaux Noctalia
      layerrule = [ "match:namespace ^(noctalia-(bar|panel|launcher|notification|osd).*)$, blur on, ignore_alpha 0.3" ];
      # Tearing pour les règles « immediate » ci-dessus
      general.allow_tearing = true;

      misc = {
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
      };

      bind = [
        "$mod, Return, exec, ghostty"
        "$mod SHIFT, Return, exec, kitty"
        "$mod, D, exec, noctalia msg panel-toggle launcher"
        "$mod, N, exec, noctalia msg panel-toggle control-center"
        "$mod, X, exec, noctalia msg panel-toggle session"
        "$mod, C, exec, noctalia msg panel-toggle clipboard"
        "$mod, L, exec, noctalia msg session lock"
        "ALT, Tab, exec, noctalia msg window-switcher"
        "$mod, E, exec, nautilus"
        "$mod, Q, killactive"
        "$mod, F, fullscreen"
        "$mod, V, togglefloating"
        "$mod, P, pseudo"
        "$mod, J, layoutmsg, togglesplit"
        "$mod, S, togglespecialworkspace, bloc"
        "$mod SHIFT, S, movetoworkspace, special:bloc"
        "$mod SHIFT, E, exit"
        "$mod, left, movefocus, l"
        "$mod, right, movefocus, r"
        "$mod, up, movefocus, u"
        "$mod, down, movefocus, d"
        ", Print, exec, noctalia msg screenshot-region"
        "SHIFT, Print, exec, noctalia msg screenshot-fullscreen"
      ]
      # SUPER + 1..9/0 : aller à l'espace ; SUPER + MAJ + chiffre : y envoyer la fenêtre (touches AZERTY)
      ++ lib.concatLists (lib.imap1 (i: touche: [
        "$mod, ${touche}, workspace, ${toString i}"
        "$mod SHIFT, ${touche}, movetoworkspace, ${toString i}"
      ]) [ "ampersand" "eacute" "quotedbl" "apostrophe" "parenleft" "minus" "egrave" "underscore" "ccedilla" "agrave" ]);

      binde = [
        ", XF86AudioRaiseVolume, exec, noctalia msg volume-up"
        ", XF86AudioLowerVolume, exec, noctalia msg volume-down"
      ];
      bindl = [
        ", XF86AudioMute, exec, noctalia msg volume-mute"
        ", XF86AudioPlay, exec, playerctl play-pause"
        ", XF86AudioNext, exec, playerctl next"
        ", XF86AudioPrev, exec, playerctl previous"
      ];
      bindm = [
        "$mod, mouse:272, movewindow"
        "$mod, mouse:273, resizewindow"
      ];
    };
  };

  imports = [ ./shell.nix ./terminal.nix ];
}
