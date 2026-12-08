# Fonds d'écran : panoramas des webcams officielles de Valmorel, renouvelés chaque heure.
# Pages : https://skipass.valmorel.com/fr/les-webcams
# Skaping : le JPEG sans /large/ (et /hd/ en repli) est le panorama complet (~14 000×2160).
# Webcam-HD : dernière image « mega » (souvent 7–10 000 px de large).
# Une webcam différente chaque heure. Si une source échoue, on passe à la suivante
# et le fond déjà en place reste. Saint-François-Longchamp village, Combelouvière
# et Doucy sont absents de la page affichée (hors Valmorel, ou masqués).
#
# Le fond est un panorama entier (plus de recadrage 16:9). hyprlax le fait défiler
# horizontalement avec les bureaux 1→10 : le bureau 1 montre la gauche de la vallée,
# le 10 la droite.
{ config, lib, pkgs, ... }:

let
  outils = lib.makeBinPath [
    pkgs.curl
    pkgs.imagemagick
    pkgs.coreutils
    pkgs.gnused
    pkgs.gnugrep
    pkgs.findutils
    pkgs.gawk
    pkgs.jq
    pkgs.hyprlax
    pkgs.hyprland
  ];
  noctalia = lib.getExe config.programs.noctalia.package;
  hyprlaxBin = lib.getExe pkgs.hyprlax;
  cacheDir = "${config.home.homeDirectory}/.cache/fonds-valmorel";
  currentFond = "${cacheDir}/current.jpg";
  fondSaison = config.bureau.fonds.jour;
  # 10 bureaux (SUPER+chiffres). Le panorama est parcouru d'un bord à l'autre.
  bureaux = 10;

  poserFond = pkgs.writeShellScriptBin "poser-fond" ''
    set -u
    export PATH="${outils}:$PATH"
    img="''${1:-}"
    if [ -z "$img" ] || [ ! -f "$img" ]; then
      echo "usage : poser-fond <image>" >&2
      exit 1
    fi
    cache="${cacheDir}"
    current="${currentFond}"
    mkdir -p "$cache"
    noctalia=${noctalia}
    hyprlax=${hyprlaxBin}

    # Même fichier que le cache hyprlax : on recopie pour que le démon relise un JPEG.
    if [ "$(readlink -f "$img")" != "$(readlink -f "$current" 2>/dev/null || true)" ]; then
      magick "$img" -auto-orient -strip -quality 92 "$current"
    fi

    runtime="/run/user/$(id -u)"
    if [ -S "$runtime/bus" ]; then
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-$runtime}"
      export DBUS_SESSION_BUS_ADDRESS="''${DBUS_SESSION_BUS_ADDRESS:-unix:path=$runtime/bus}"
      "$noctalia" msg wallpaper-set "$current" || true
    fi

    # Décalage par bureau : toute la largeur « en trop » du panorama (fit cover)
    # est parcourue entre le bureau 1 (gauche) et le bureau ${toString bureaux} (droite).
    mon_w=1920
    mon_h=1080
    if command -v hyprctl >/dev/null && [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" -o -n "''${WAYLAND_DISPLAY:-}" ]; then
      lu=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused==true) | "\(.width) \(.height)"' | head -1 || true)
      if [ -n "$lu" ]; then
        mon_w=''${lu%% *}
        mon_h=''${lu##* }
      fi
    fi
    read -r img_w img_h < <(magick identify -format '%w %h' "$current")
    shift_pct=$(awk -v iw="$img_w" -v ih="$img_h" -v mw="$mon_w" -v mh="$mon_h" -v n=${toString bureaux} 'BEGIN {
      if (iw < 1 || ih < 1 || mw < 1 || mh < 1) { print "0.30"; exit }
      sw = mw / iw
      sh = mh / ih
      s = (sw > sh) ? sw : sh
      extra = iw * s - mw
      if (extra < 8) { print "0.02"; exit }
      pct = extra / (n - 1) / mw
      if (pct < 0.02) pct = 0.02
      if (pct > 1.50) pct = 1.50
      printf "%.4f", pct
    }')

    if "$hyprlax" ctl status >/dev/null 2>&1; then
      "$hyprlax" ctl reload || true
      "$hyprlax" ctl set shift "$shift_pct" || true
      id=$("$hyprlax" ctl list --json 2>/dev/null | jq -r '.[0].id // empty' || true)
      [ -z "$id" ] && id=1
      "$hyprlax" ctl modify "$id" fit cover || true
      "$hyprlax" ctl modify "$id" content_scale 1.0 || true
      "$hyprlax" ctl modify "$id" align_x 0 || true
      "$hyprlax" ctl modify "$id" align_y 0.5 || true
      "$hyprlax" ctl modify "$id" visible true || true
    fi
  '';

  hyprlaxDemarre = pkgs.writeShellScript "hyprlax-fond" ''
    set -eu
    export PATH="${outils}:$PATH"
    cache="${cacheDir}"
    current="${currentFond}"
    mkdir -p "$cache"
    if [ ! -f "$current" ]; then
      magick "${fondSaison}" -auto-orient -strip -quality 92 "$current"
    fi
    exec ${hyprlaxBin} --config ${config.xdg.configHome}/hyprlax/hyprlax.toml --compositor hyprland
  '';

  fondsValmorel = pkgs.writeShellScriptBin "fonds-valmorel" ''
    set -u
    export PATH="${outils}:$PATH"
    cache="${cacheDir}"
    mkdir -p "$cache"
    ua="Mozilla/5.0"
    poser=${lib.getExe poserFond}

    # Dernière image annoncée par la page. Pour Skaping, préfère le panorama plein
    # (sans /large/), puis /hd/, puis la vignette.
    page_image() {
      local page="$1" html url full hd
      html=$(curl -fsSL --retry 2 --retry-delay 2 --retry-all-errors --max-time 25 -A "$ua" "$page") || return 1
      url=$(printf '%s\n' "$html" | sed -n 's/.*property="og:image"[^>]*content="\([^"]*\)".*/\1/p' | head -1)
      [ -n "$url" ] || return 1
      case "$url" in
        *://skaping.s3*/large/*)
          # /large/ → /  (pas la chaîne vide : sinon 08/large/20.jpg devient 0820.jpg)
          full="''${url/\/large\//\/}"
          hd="''${url/\/large\//\/hd\/}"
          if curl -fsI -o /dev/null --max-time 15 -A "$ua" "$full"; then
            printf '%s\n' "$full"
          elif curl -fsI -o /dev/null --max-time 15 -A "$ua" "$hd"; then
            printf '%s\n' "$hd"
          else
            printf '%s\n' "$url"
          fi
          ;;
        *) printf '%s\n' "$url" ;;
      esac
    }

    # Télécharge, vérifie, garde le panorama entier (hauteur calée 1080–2160).
    rendre() {
      local name="$1" url="$2" tmp size out h geo
      tmp=$(mktemp --suffix=.img)
      if ! curl -fsSL --retry 2 --retry-delay 2 --retry-all-errors --max-time 40 -A "$ua" -o "$tmp" "$url"; then
        rm -f "$tmp"
        return 1
      fi
      size=$(wc -c < "$tmp")
      if [ "$size" -lt 20000 ] || ! magick identify -quiet "$tmp" >/dev/null 2>&1; then
        rm -f "$tmp"
        return 1
      fi
      out="$cache/$name.jpg"
      h=$(magick identify -format '%h' "$tmp")
      if [ "$h" -lt 1080 ]; then
        geo="x1080"
      elif [ "$h" -gt 2160 ]; then
        geo="x2160>"
      else
        geo=""
      fi
      if [ -n "$geo" ]; then
        if ! magick "$tmp" -auto-orient -resize "$geo" -strip -quality 92 "$out"; then
          rm -f "$tmp"
          return 1
        fi
      else
        if ! magick "$tmp" -auto-orient -strip -quality 92 "$out"; then
          rm -f "$tmp"
          return 1
        fi
      fi
      rm -f "$tmp"
    }

    prendre() {
      local name="$1" page="$2" url
      url=$(page_image "$page") || { echo "échec $name (page)" >&2; return 0; }
      if rendre "$name" "$url"; then
        printf '%s\n' "$name" >> "$ok"
        echo "ok $name $(magick identify -format '%wx%h' "$cache/$name.jpg")"
      else
        echo "échec $name (image)" >&2
      fi
    }

    ok=$(mktemp)
    trap 'rm -f "$ok"' EXIT

    # Ordre de la page officielle. L'heure choisit laquelle est affichée.
    prendre mottet    "https://www.skaping.com/valmorel/col-du-mottet"
    prendre biollene  "https://app.webcam-hd.com/valmorel/biollene"
    prendre planchamp "https://www.skaping.com/valmorel/planchamp"
    prendre lanchettes "https://app.webcam-hd.com/valmorel/lanchettes"
    prendre frene     "https://www.skaping.com/saint-francois-longchamp/le-frene"
    prendre village   "https://app.webcam-hd.com/valmorel/village"

    ordre=(mottet biollene planchamp lanchettes frene village)
    n=''${#ordre[@]}
    h=$((10#$(date +%H)))
    choisi=""
    i=0
    while [ "$i" -lt "$n" ]; do
      nom="''${ordre[$(( (h + i) % n ))]}"
      if grep -qx "$nom" "$ok"; then
        choisi=$nom
        break
      fi
      i=$((i + 1))
    done
    if [ -z "$choisi" ]; then
      echo "Aucune webcam récupérée, fond inchangé" >&2
      exit 0
    fi

    stamp=$(date +%Y%m%d%H)
    dest="$cache/$stamp-$choisi.jpg"
    cp -f "$cache/$choisi.jpg" "$dest"
    find "$cache" -maxdepth 1 -name '20*.jpg' -mtime +2 -delete

    echo "Fond : $choisi $(magick identify -format '%wx%h' "$dest")"
    "$poser" "$dest" || true
  '';
in
{
  options.bureau.poserFond = lib.mkOption {
    type = lib.types.package;
    internal = true;
    description = "Pose le fond (greeter Noctalia + panorama hyprlax).";
  };

  config = {
    bureau.poserFond = poserFond;
    home.packages = [ fondsValmorel poserFond pkgs.hyprlax ];

    xdg.configFile."hyprlax/hyprlax.toml".text = ''
      [global]
      fps = 60
      duration = 0.6
      shift = 0.30
      easing = "cubic"
      vsync = true

      [global.parallax]
      input = "workspace"

      [global.render]
      overflow = "repeat_edge"

      [[global.layers]]
      path = "${currentFond}"
      shift_multiplier = { x = 1.0, y = 0.0 }
      scale = 1.0
      opacity = 1.0
      fit = "cover"
      align = { x = 0.0, y = 0.5 }
    '';

    systemd.user.services.hyprlax = {
      Unit = {
        Description = "Fond panorama : défile avec les bureaux";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        ExecStart = "${hyprlaxDemarre}";
        Restart = "on-failure";
        RestartSec = "2";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.services.fonds-valmorel = {
      Unit = {
        Description = "Fonds d'écran : webcams de Valmorel";
        After = [ "hyprlax.service" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe fondsValmorel;
        TimeoutStartSec = "240";
      };
    };
    systemd.user.timers.fonds-valmorel = {
      Unit.Description = "Fonds d'écran : webcams de Valmorel, chaque heure";
      Timer = {
        OnCalendar = "hourly";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };

    # À l'ouverture de session : la webcam de l'heure, sans attendre le prochain passage.
    systemd.user.services.noctalia.Service.ExecStartPost =
      "${pkgs.bash}/bin/sh -c 'sleep 3; ${lib.getExe fondsValmorel} || true'";
  };
}
