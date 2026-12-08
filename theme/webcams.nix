# Fonds d'écran : panoramas des webcams officielles de Valmorel, renouvelés chaque heure.
# Pages : https://skipass.valmorel.com/fr/les-webcams
# Skaping : le JPEG sans /large/ (et /hd/ en repli) est le panorama complet (~14 000×2160).
# Webcam-HD : dernière image « mega » (souvent 7–10 000 px de large).
#
# Affectation des bureaux, recalculée chaque heure :
#   1–2 = la webcam « de l'heure » : préférée pour le moment (nuit → Mottet et
#   les panoramas étoilés) et encore en direct (on écarte une vue de jour
#   affichée la nuit, comme Lanchettes figée).
#   3–4, 5–6, 7–8, 9–10 = les autres webcams, deux cadrages 16:9 chacune.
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
    pkgs.socat
    pkgs.util-linux
  ];
  noctalia = lib.getExe config.programs.noctalia.package;
  hyprlaxBin = lib.getExe pkgs.hyprlax;
  cacheDir = "${config.home.homeDirectory}/.cache/fonds-valmorel";
  currentFond = "${cacheDir}/current.jpg";
  fondSaison = config.bureau.fonds.jour;
  affectation = "${cacheDir}/affectation";
  # Deux cadrages par webcam : 0,18 et 0,82 de la largeur « en trop » (rentrés des bords).
  uvGauche = "0.18";
  uvDroite = "0.82";

  fondBureau = pkgs.writeShellScriptBin "fond-bureau" ''
    set -u
    export PATH="${outils}:$PATH"
    cache="${cacheDir}"
    aff="${affectation}"
    noctalia=${noctalia}
    hyprlax=${hyprlaxBin}
    mkdir -p "$cache"
    exec 9>"$cache/lock"
    flock 9

    runtime="/run/user/$(id -u)"
    if [ -S "$runtime/bus" ]; then
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-$runtime}"
      export DBUS_SESSION_BUS_ADDRESS="''${DBUS_SESSION_BUS_ADDRESS:-unix:path=$runtime/bus}"
    fi
    if [ -z "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
      for d in "''${XDG_RUNTIME_DIR:-$runtime}/hypr/"*; do
        if [ -S "$d/.socket2.sock" ]; then
          export HYPRLAND_INSTANCE_SIGNATURE="''${d##*/}"
          break
        fi
      done
    fi

    ws="''${1:-}"
    if [ -z "$ws" ]; then
      ws=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id // empty')
    fi
    case "$ws" in
      ""|-* ) exit 0 ;;
    esac

    [ -f "$aff" ] || exit 0
    ligne=$(awk -v w="$ws" '$1==w {print; exit}' "$aff")
    [ -n "$ligne" ] || exit 0
    set -- $ligne
    cam="$2"
    angle="$3"
    img="$cache/$cam.jpg"
    [ -f "$img" ] || exit 0

    if ! "$hyprlax" ctl status >/dev/null 2>&1; then
      exit 0
    fi

    # UV : fenêtre 16:9 glissée à gauche (angle 0) ou à droite (angle 1) du panorama.
    read -r iw ih < <(magick identify -format '%w %h' "$img")
    mon_w=1920
    mon_h=1080
    lu=$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused==true) | "\(.width) \(.height)"' | head -1 || true)
    if [ -n "$lu" ]; then
      mon_w=''${lu%% *}
      mon_h=''${lu##* }
    fi
    frac=$( [ "$angle" = 1 ] && echo ${uvDroite} || echo ${uvGauche} )
    uv=$(awk -v iw="$iw" -v ih="$ih" -v mw="$mon_w" -v mh="$mon_h" -v f="$frac" 'BEGIN {
      if (iw < 1 || ih < 1) { print 0; exit }
      sw = mw / iw; sh = mh / ih
      s = (sw > sh) ? sw : sh
      disp = iw * s
      uvw = (disp > 0) ? mw / disp : 1
      if (uvw > 1) uvw = 1
      extra = 1 - uvw
      if (extra < 0) extra = 0
      printf "%.5f", extra * f
    }')

    dernier="$cache/en_cours"
    if [ "$(cat "$dernier" 2>/dev/null || true)" != "$cam" ]; then
      printf '%s\n' "$cam" > "$dernier"
      cp -f "$img" "${currentFond}"
      "$noctalia" msg wallpaper-set "${currentFond}" || true
      "$hyprlax" ctl clear || true
      "$hyprlax" ctl add "$img" fit=cover content_scale=1.0 align_x=0 align_y=0.5 || true
      "$hyprlax" ctl set shift_pixels 1 || true
    fi
    id=$("$hyprlax" ctl list --json 2>/dev/null | jq -r '.[0].id // empty')
    [ -n "$id" ] || id=1
    "$hyprlax" ctl modify "$id" x "$uv" || true
    echo "Bureau $ws : $cam cadrage $angle"
  '';

  fondBureaux = pkgs.writeShellScriptBin "fond-bureaux" ''
    set -u
    export PATH="${outils}:$PATH"
    runtime="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    export XDG_RUNTIME_DIR="$runtime"
    sock=""
    for i in 1 2 3 4 5 6 7 8 9 10; do
      for d in "$runtime/hypr/"*; do
        if [ -S "$d/.socket2.sock" ]; then
          sock="$d/.socket2.sock"
          export HYPRLAND_INSTANCE_SIGNATURE="''${d##*/}"
          break
        fi
      done
      [ -n "$sock" ] && break
      sleep 1
    done
    [ -n "$sock" ] || { echo "socket Hyprland introuvable" >&2; exit 1; }

    ${lib.getExe fondBureau} || true
    socat -u UNIX-CONNECT:"$sock" STDOUT | while IFS= read -r ligne; do
      case "$ligne" in
        workspacev2\>\>*)
          rest="''${ligne#workspacev2>>}"
          ws="''${rest%%,*}"
          ${lib.getExe fondBureau} "$ws" || true
          ;;
      esac
    done
  '';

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

    if [ "$(readlink -f "$img")" != "$(readlink -f "$current" 2>/dev/null || true)" ]; then
      magick "$img" -auto-orient -strip -quality 92 "$current"
    fi

    runtime="/run/user/$(id -u)"
    if [ -S "$runtime/bus" ]; then
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-$runtime}"
      export DBUS_SESSION_BUS_ADDRESS="''${DBUS_SESSION_BUS_ADDRESS:-unix:path=$runtime/bus}"
      "$noctalia" msg wallpaper-set "$current" || true
    fi
    if "$hyprlax" ctl status >/dev/null 2>&1; then
      "$hyprlax" ctl clear || true
      "$hyprlax" ctl add "$current" fit=cover content_scale=1.0 align_x=0.5 align_y=0.5 || true
      "$hyprlax" ctl set shift_pixels 1 || true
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
    poser=${lib.getExe fondBureau}

    page_image() {
      local page="$1" html url full hd
      html=$(curl -fsSL --retry 2 --retry-delay 2 --retry-all-errors --max-time 25 -A "$ua" "$page") || return 1
      url=$(printf '%s\n' "$html" | sed -n 's/.*property="og:image"[^>]*content="\([^"]*\)".*/\1/p' | head -1)
      [ -n "$url" ] || return 1
      case "$url" in
        *://skaping.s3*/large/*)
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

    prendre mottet    "https://www.skaping.com/valmorel/col-du-mottet"
    prendre biollene  "https://app.webcam-hd.com/valmorel/biollene"
    prendre planchamp "https://www.skaping.com/valmorel/planchamp"
    prendre lanchettes "https://app.webcam-hd.com/valmorel/lanchettes"
    prendre frene     "https://www.skaping.com/saint-francois-longchamp/le-frene"
    prendre village   "https://app.webcam-hd.com/valmorel/village"

    ordre=(mottet biollene planchamp lanchettes frene village)
    dispo=()
    for nom in "''${ordre[@]}"; do
      [ -f "$cache/$nom.jpg" ] && dispo+=("$nom")
    done
    nd=''${#dispo[@]}
    if [ "$nd" -lt 1 ]; then
      echo "Aucune webcam récupérée, fond inchangé" >&2
      exit 0
    fi

    t=$((10#$(date +%H%M)))
    if   [ $t -ge $((10#${config.bureau.heures.nuit})) ] || [ $t -lt $((10#${config.bureau.heures.aube})) ]; then moment=nuit
    elif [ $t -lt $((10#${config.bureau.heures.jour})) ]; then moment=aube
    elif [ $t -lt $((10#${config.bureau.heures.soir})) ]; then moment=jour
    else moment=soir
    fi
    case "$moment" in
      nuit) prefs=(mottet planchamp biollene frene village lanchettes) ;;
      aube) prefs=(mottet planchamp biollene lanchettes frene village) ;;
      jour) prefs=(lanchettes biollene planchamp village mottet frene) ;;
      soir) prefs=(planchamp mottet biollene lanchettes frene village) ;;
    esac

    # Une image trop claire la nuit (ou trop sombre le jour) n'est plus la vue live.
    en_direct() {
      local nom="$1" mean
      mean=$(magick "$cache/$nom.jpg" -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null || echo 0)
      echo "  $nom luminosité $mean" >&2
      case "$moment" in
        nuit) awk -v m="$mean" 'BEGIN{exit !(m < 0.42)}' ;;
        jour) awk -v m="$mean" 'BEGIN{exit !(m > 0.12)}' ;;
        *)    awk -v m="$mean" 'BEGIN{exit !(m > 0.03 && m < 0.72)}' ;;
      esac
    }

    bons=()
    for nom in "''${prefs[@]}"; do
      local_ok=0
      for d in "''${dispo[@]}"; do [ "$d" = "$nom" ] && local_ok=1; done
      [ "$local_ok" = 1 ] || continue
      if en_direct "$nom"; then
        bons+=("$nom")
      else
        echo "hors-direct $nom ($moment)" >&2
      fi
    done
    [ "''${#bons[@]}" -ge 1 ] || bons=("''${dispo[@]}")

    h=$((10#$(date +%H)))
    hero="''${bons[$(( h % ''${#bons[@]} ))]}"

    reste=()
    for nom in "''${prefs[@]}" "''${dispo[@]}"; do
      [ "$nom" = "$hero" ] && continue
      deja=0
      for r in "''${reste[@]}"; do [ "$r" = "$nom" ] && deja=1; done
      [ "$deja" = 1 ] && continue
      vu=0
      for d in "''${dispo[@]}"; do [ "$d" = "$nom" ] && vu=1; done
      [ "$vu" = 1 ] || continue
      reste+=("$nom")
    done

    : > "${affectation}"
    echo "1 $hero 0" >> "${affectation}"
    echo "2 $hero 1" >> "${affectation}"
    nr=''${#reste[@]}
    pair=1
    while [ "$pair" -lt 5 ]; do
      if [ "$nr" -ge 1 ]; then
        nom="''${reste[$(( (pair - 1 + h) % nr ))]}"
      else
        nom="$hero"
      fi
      echo "$((pair * 2 + 1)) $nom 0" >> "${affectation}"
      echo "$((pair * 2 + 2)) $nom 1" >> "${affectation}"
      pair=$((pair + 1))
    done

    choisi="$hero"
    stamp=$(date +%Y%m%d%H)
    cp -f "$cache/$choisi.jpg" "$cache/$stamp-$choisi.jpg"
    find "$cache" -maxdepth 1 -name '20*.jpg' -mtime +2 -delete

    echo "Affectation (heure $h) :"
    cat "${affectation}"
    rm -f "$cache/en_cours"
    "$poser" || true
  '';
in
{
  options.bureau.poserFond = lib.mkOption {
    type = lib.types.package;
    internal = true;
    description = "Pose le fond (greeter Noctalia + hyprlax).";
  };

  config = {
    bureau.poserFond = poserFond;
    home.packages = [ fondsValmorel fondBureau poserFond pkgs.hyprlax ];

    xdg.configFile."hyprlax/hyprlax.toml".text = ''
      [global]
      fps = 60
      duration = 0.6
      shift = 0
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
        Description = "Fond panorama Valmorel";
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

    systemd.user.services.fond-bureaux = {
      Unit = {
        Description = "Fond webcam selon le bureau Hyprland";
        After = [ "hyprlax.service" "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };
      Service = {
        ExecStart = lib.getExe fondBureaux;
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

    systemd.user.services.noctalia.Service.ExecStartPost =
      "${pkgs.bash}/bin/sh -c 'sleep 3; ${lib.getExe fondsValmorel} || true'";
  };
}
