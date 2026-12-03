# Photos de saison (aube, jour, soir, nuit). Le fond affiché vient des webcams
# (`fonds-valmorel`, theme/webcams.nix). `fond-du-moment` pose une photo de saison
# à la main ; la webcam de l'heure la remplace au prochain passage.
{ config, lib, pkgs, ... }:

let
  cfg = config.bureau;
  h = cfg.heures;

  fondDuMoment = pkgs.writeShellScriptBin "fond-du-moment" ''
    set -eu
    moment="''${1:-auto}"
    if [ "$moment" = auto ]; then
      t=$((10#$(date +%H%M)))
      if   [ $t -ge $((10#${h.nuit})) ] || [ $t -lt $((10#${h.aube})) ]; then moment=nuit
      elif [ $t -lt $((10#${h.jour})) ]; then moment=aube
      elif [ $t -lt $((10#${h.soir})) ]; then moment=jour
      else moment=soir
      fi
    fi
    case "$moment" in
      ${lib.concatStrings (lib.mapAttrsToList (m: p: "${m}) fond=${p} ;;\n      ") cfg.fonds)}*) echo "usage : fond-du-moment [auto|aube|jour|soir|nuit]" >&2; exit 1 ;;
    esac
    noctalia=${lib.getExe config.programs.noctalia.package}
    if [ "$($noctalia msg wallpaper-get 2>/dev/null || true)" != "$fond" ]; then
      echo "Fond : $moment"
      $noctalia msg wallpaper-set "$fond"
    fi
  '';
in
{
  options.bureau = {
    fonds = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      description = "Fonds de la saison active par moment (aube, jour, soir, nuit).";
    };
    heures = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      description = "Heures de début (HHMM) de l'aube, du jour, du soir et de la nuit pour la saison active.";
    };
  };

  config = {
    home.packages = [ fondDuMoment ];
  };
}
