# Hyprland : fenêtres, animations, raccourcis, règles — au format Lua (le format .conf disparaît en 0.57).
# Référence de l'API : $(Hyprland)/share/hypr/hyprland.lua et share/hypr/stubs/hl.meta.lua.
# Couleurs : Stylix (config.lib.stylix.colors) et accent de la saison (config.bureau.accent).
# Vérifier un changement : Hyprland --verify-config -c ~/.config/hypr/hyprland.lua
{ config, lib, pkgs, ... }:

let
  c = config.lib.stylix.colors;
  accent = config.bureau.accent;

  # Espaces de travail 1..10 sur la rangée de chiffres AZERTY
  touchesChiffres = [ "ampersand" "eacute" "quotedbl" "apostrophe" "parenleft" "minus" "egrave" "underscore" "ccedilla" "agrave" ];
  espaces = lib.concatStrings (lib.imap1 (i: t: ''
    hl.bind(mod .. " + ${t}", hl.dsp.focus({ workspace = ${toString i} }))
    hl.bind(mod .. " + SHIFT + ${t}", hl.dsp.window.move({ workspace = ${toString i} }))
  '') touchesChiffres);
in
{
  # Couleurs de Hyprland gérées ici (la cible Stylix ne produit que l'ancien format)
  stylix.targets.hyprland.enable = false;

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    extraConfig = ''
      local mod = "SUPER"

      -- ---------- Écran, clavier ----------
      hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
      hl.monitor({ output = "HEADLESS-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
      hl.on("hyprland.start", function ()
        hl.exec_cmd("${pkgs.writeShellScript "ecran-headless" ''
          sleep 1
          if [ ! -f /run/ecran-virtuel ]; then
            exit 0
          fi
          if hyprctl monitors -j | grep -q '"name"'; then
            exit 0
          fi
          hyprctl output create headless
          # Config en Lua : `hyprctl keyword` est refusé, il faut passer par `hyprctl eval`.
          hyprctl eval 'hl.monitor({ output = "HEADLESS-1", mode = "1920x1080@60", position = "0x0", scale = 1 })'
        ''}")
        ${lib.optionalString (config.bureau.modeEcran != null) ''
        -- Mode d'affichage imposé par la machine (bureau.modeEcran) : voir ecrans.nix.
          hl.exec_cmd("${pkgs.writeShellScript "ecran-mode-par-defaut" ''
          sleep 2
          exec ecrans ${config.bureau.modeEcran}
        ''}")''}
      end)
      -- Clavier : AZERTY (fr) puis QWERTY (us). Les raccourcis restent calés sur le fr.
      -- Super + Espace bascule entre les deux dispositions. Verr Num est allumé à l'ouverture.
      hl.config({ input = { kb_layout = "fr,us", follow_mouse = 1, numlock_by_default = true } })
      hl.bind(mod .. " + SPACE", hl.dsp.exec_cmd("hyprctl switchxkblayout current next"))

      -- ---------- Apparence ----------
      hl.config({
        general = {
          gaps_in = 6,
          gaps_out = 14,
          border_size = 2,
          layout = "dwindle",
          allow_tearing = true, -- pour les jeux (règle « immediate » plus bas)
          col = {
            active_border = { colors = { "rgb(${accent})", "rgb(${c.base0E})" }, angle = 45 },
            inactive_border = "rgb(${c.base03})",
          },
        },
        decoration = {
          rounding = 14,
          active_opacity = 1.0,
          inactive_opacity = 0.96,
          blur = { enabled = true, size = 8, passes = 3, vibrancy = 0.2, noise = 0.02 },
          shadow = { enabled = true, range = 24, render_power = 3, color = "rgba(00000066)" },
        },
        group = {
          col = { border_active = "rgb(${accent})", border_inactive = "rgb(${c.base03})" },
          groupbar = { text_color = "rgb(${c.base05})", col = { active = "rgb(${accent})", inactive = "rgb(${c.base03})" } },
        },
        dwindle = { preserve_split = true },
        misc = {
          disable_hyprland_logo = true,
          disable_splash_rendering = true,
          background_color = "rgb(${c.base00})",
        },
        animations = { enabled = true },
      })

      -- ---------- Animations ----------
      hl.curve("doux",   { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
      hl.curve("rebond", { type = "bezier", points = { {0.34, 1.4}, {0.64, 1} } })
      hl.curve("lin",    { type = "bezier", points = { {0, 0}, {1, 1} } })
      hl.animation({ leaf = "windowsIn",   enabled = true, speed = 5,  bezier = "rebond", style = "popin 85%" })
      hl.animation({ leaf = "windowsOut",  enabled = true, speed = 4,  bezier = "doux",   style = "popin 90%" })
      hl.animation({ leaf = "windowsMove", enabled = true, speed = 5,  bezier = "doux" })
      hl.animation({ leaf = "fade",        enabled = true, speed = 6,  bezier = "doux" })
      hl.animation({ leaf = "layers",      enabled = true, speed = 5,  bezier = "doux",   style = "fade" })
      hl.animation({ leaf = "workspaces",  enabled = true, speed = 6,  bezier = "doux",   style = "slidefade 15%" })
      hl.animation({ leaf = "border",      enabled = true, speed = 10, bezier = "doux" })
      hl.animation({ leaf = "borderangle", enabled = true, speed = 80, bezier = "lin",    style = "loop" })

      -- ---------- Règles ----------
      -- Jeux : net, sans flou ni transparence, tearing autorisé (latence minimale)
      hl.window_rule({ name = "jeux", match = { class = "^(steam_app_.*|gamescope|.*\\.exe)$" }, immediate = true, no_blur = true, opaque = true })
      hl.window_rule({ name = "steam", match = { class = "^(steam)$" }, no_blur = true })
      -- Petits utilitaires flottants et centrés
      hl.window_rule({
        name = "utilitaires",
        match = { class = "^(org.pulseaudio.pavucontrol|org.rncbc.qpwgraph|blueman-manager|nm-connection-editor|solaar)$" },
        float = true, center = true, size = "960 640",
      })
      hl.window_rule({ name = "pip", match = { title = "^(Picture-in-Picture|Picture in picture)$" }, float = true, pin = true, keep_aspect_ratio = true })
      hl.window_rule({ name = "dialogues", match = { title = "^(Ouvrir un fichier|Enregistrer sous|Open File|Save As).*$" }, float = true, center = true })
      -- Flou derrière la barre et les panneaux Noctalia
      hl.layer_rule({ name = "noctalia", match = { namespace = "^(noctalia-(bar|panel|launcher|notification|osd).*)$" }, blur = true, ignore_alpha = 0.3 })
      -- Menu des écrans (Super + P) : fuzzel pose son calque sous le namespace « launcher »
      hl.layer_rule({ name = "fuzzel", match = { namespace = "^(launcher)$" }, blur = true, ignore_alpha = 0.3 })
      -- Fond panorama : pas de flou, l'animation de défilement est celle de hyprlax
      hl.layer_rule({ name = "hyprlax", match = { namespace = "^(hyprlax.*)$" }, blur = false })

      -- ---------- Raccourcis ----------
      local noctalia = function(cmd) return hl.dsp.exec_cmd("noctalia msg " .. cmd) end
      hl.bind(mod .. " + Return",         hl.dsp.exec_cmd("ghostty"))
      hl.bind(mod .. " + SHIFT + Return", hl.dsp.exec_cmd("kitty"))
      hl.bind(mod .. " + E",              hl.dsp.exec_cmd("nautilus"))
      hl.bind(mod .. " + D", noctalia("panel-toggle launcher"))
      hl.bind(mod .. " + N", noctalia("panel-toggle control-center"))
      hl.bind(mod .. " + X", noctalia("panel-toggle session"))
      hl.bind(mod .. " + C", noctalia("panel-toggle clipboard"))
      hl.bind(mod .. " + L", noctalia("session lock"))
      hl.bind("ALT + Tab",   noctalia("window-switcher"))
      hl.bind("Print",         noctalia("screenshot-region"))
      hl.bind("SHIFT + Print", noctalia("screenshot-fullscreen"))

      hl.bind(mod .. " + Q", hl.dsp.window.close())
      hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
      hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
      -- Super + P : menu des écrans, comme Windows + P (voir ecrans.nix). Pseudo-tuilage : Super + Maj + P.
      hl.bind(mod .. " + P",         hl.dsp.exec_cmd("ecrans"))
      hl.bind(mod .. " + SHIFT + P", hl.dsp.window.pseudo())
      -- Écran verrouillé : le menu serait invisible (la surface de verrouillage couvre tout et garde
      -- le clavier). Ce raccourci-ci applique directement le mode suivant, sans rien afficher —
      -- à l'aveugle, on appuie jusqu'à voir le verrouillage. « locked » le laisse passer.
      hl.bind(mod .. " + CTRL + P", hl.dsp.exec_cmd("ecrans suivant"), { locked = true })
      hl.bind(mod .. " + J", hl.dsp.layout("togglesplit"))
      hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
      hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
      hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
      hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
      hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))

      -- Espaces de travail (SUPER + chiffre ; SUPER + MAJ + chiffre pour y envoyer la fenêtre)
      ${espaces}
      hl.bind(mod .. " + S",         hl.dsp.workspace.toggle_special("bloc"))
      hl.bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:bloc" }))
      hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
      hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

      -- Souris : SUPER + clic gauche déplace, clic droit redimensionne
      hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
      hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

      -- Son et média (fonctionnent aussi écran verrouillé)
      hl.bind("XF86AudioRaiseVolume", noctalia("volume-up"),   { locked = true, repeating = true })
      hl.bind("XF86AudioLowerVolume", noctalia("volume-down"), { locked = true, repeating = true })
      hl.bind("XF86AudioMute",        noctalia("volume-mute"), { locked = true })
      hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set +5%"), { locked = true, repeating = true })
      hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),  { locked = true, repeating = true })
      hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
      hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"),       { locked = true })
      hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
    '';
  };

  imports = [ ./shell.nix ./terminal.nix ./ecrans.nix ];
}
