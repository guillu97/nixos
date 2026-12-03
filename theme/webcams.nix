# Fonds d'écran : images des webcams officielles de Valmorel, renouvelées chaque heure.
# Pages : https://skipass.valmorel.com/fr/les-webcams
# Skaping sert le panorama complet (on retire /large/ de l'image Open Graph).
# Webcam-HD sert la dernière image « mega ». Recadrage centré 16:9, 3840×2160.
# Une webcam différente chaque heure. Si une source échoue, on passe à la suivante
# et le fond déjà en place reste. Saint-François-Longchamp village, Combelouvière
# et Doucy sont absents de la page affichée (hors Valmorel, ou masqués).
{ config, lib, pkgs, ... }:

let
  outils = lib.makeBinPath [
    pkgs.curl
    pkgs.imagemagick
    pkgs.coreutils
    pkgs.gnused
    pkgs.gnugrep
    pkgs.findutils
  ];
  noctalia = lib.getExe config.programs.noctalia.package;

  fondsValmorel = pkgs.writeShellScriptBin "fonds-valmorel" ''
    set -u
    export PATH="${outils}:$PATH"
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/fonds-valmorel"
    mkdir -p "$cache"
    ua="Mozilla/5.0"
    noctalia=${noctalia}

    # Dernière image annoncée par la page. Pour Skaping, préfère le panorama plein (sans /large/).
    page_image() {
      local page="$1" html url full
      html=$(curl -fsSL --retry 2 --retry-delay 2 --retry-all-errors --max-time 25 -A "$ua" "$page") || return 1
      url=$(printf '%s\n' "$html" | sed -n 's/.*property="og:image"[^>]*content="\([^"]*\)".*/\1/p' | head -1)
      [ -n "$url" ] || return 1
      case "$url" in
        *://skaping.s3*/large/*)
          full="''${url/\/large\//}"
          if curl -fsI -o /dev/null --max-time 15 -A "$ua" "$full"; then
            printf '%s\n' "$full"
          else
            printf '%s\n' "$url"
          fi
          ;;
        *) printf '%s\n' "$url" ;;
      esac
    }

    # Télécharge, vérifie, recadre au centre en 16:9.
    rendre() {
      local name="$1" url="$2" tmp size out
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
      if ! magick "$tmp" -auto-orient -gravity center \
        -extent '%[fx:min(w,h*16/9)]x%[fx:min(h,w*9/16)]' \
        -filter Lanczos -resize 3840x2160! -strip "$out"; then
        rm -f "$tmp"
        return 1
      fi
      rm -f "$tmp"
    }

    prendre() {
      local name="$1" page="$2" url
      url=$(page_image "$page") || { echo "échec $name (page)" >&2; return 0; }
      if rendre "$name" "$url"; then
        printf '%s\n' "$name" >> "$ok"
        echo "ok $name"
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

    runtime="/run/user/$(id -u)"
    if [ -S "$runtime/bus" ]; then
      export XDG_RUNTIME_DIR="$runtime"
      export DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus"
      echo "Fond : $choisi"
      "$noctalia" msg wallpaper-set "$dest" || true
    else
      echo "Fond prêt ($choisi), session absente"
    fi
  '';
in
{
  home.packages = [ fondsValmorel ];

  systemd.user.services.fonds-valmorel = {
    Unit.Description = "Fonds d'écran : webcams de Valmorel";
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
}
