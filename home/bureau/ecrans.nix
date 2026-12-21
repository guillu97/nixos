# Écrans : l'équivalent du Windows + P de Windows, sur Super + P (raccourci posé dans hyprland.nix).
# Sans argument, `ecrans` ouvre un menu fuzzel à quatre choix ; sinon il applique directement un mode :
#   ecrans principal | dupliquer | etendre | externe
# « principal » est l'écran intégré du portable (eDP/LVDS/DSI) ; à défaut, la première sortie branchée.
# Les sorties HEADLESS (écran virtuel de Sunshine sur le fixe) sont ignorées, le menu ne doit pas y toucher.
# Le mode appliqué à l'ouverture de session est `bureau.modeEcran`, réglé par machine dans hosts/<machine>/.
# Si `bureau.ecranInterneMort` est vrai, le mode « principal » disparaît du menu et est refusé : il
# éteindrait la seule sortie visible, sans retour possible autrement qu'à l'aveugle.
{ config, lib, pkgs, ... }:

let
  outils = lib.makeBinPath (with pkgs; [ hyprland jq fuzzel libnotify coreutils ]);

  ecrans = pkgs.writeShellScriptBin "ecrans" ''
    set -u
    export PATH="${outils}:$PATH"

    interne_mort=${if config.bureau.ecranInterneMort then "1" else "0"}

    etat=$(hyprctl monitors all -j 2>/dev/null) || etat=""
    if [ -z "$etat" ]; then
      exit 1
    fi

    # Sorties réelles : l'écran intégré d'un côté, les écrans branchés de l'autre (hors HEADLESS).
    interne=$(printf '%s' "$etat" | jq -r '[.[] | select(.name | test("^(eDP|LVDS|DSI)"))][0].name // empty')
    autres=$(printf '%s' "$etat" | jq -r '.[] | select(.name | test("^(eDP|LVDS|DSI|HEADLESS)") | not) | .name')

    if [ -n "$interne" ]; then
      principal="$interne"
      secondaires="$autres"
    else
      principal=$(printf '%s\n' "$autres" | sed -n '1p')
      secondaires=$(printf '%s\n' "$autres" | sed -n '2,$p')
    fi

    prevenir() { notify-send -a ecrans "Écrans" "$1" >/dev/null 2>&1 || true; }

    # Config en Lua : `hyprctl keyword` est refusé (« can't work with non-legacy parsers »), tout passe
    # par `hyprctl eval`. Les champs omis gardent leur valeur : toujours donner mirror et disabled.
    allumer() {
      hyprctl eval "hl.monitor({ output = \"$1\", mode = \"preferred\", position = \"auto\", scale = 1, mirror = \"\", disabled = false })" >/dev/null
    }
    eteindre() {
      hyprctl eval "hl.monitor({ output = \"$1\", disabled = true })" >/dev/null
    }
    # Le miroir échoue en silence si la source vient d'être rallumée : vérifier et réessayer.
    copier() {
      i=0
      while [ "$i" -lt 6 ]; do
        hyprctl eval "hl.monitor({ output = \"$1\", mode = \"preferred\", position = \"0x0\", scale = 1, mirror = \"$2\", disabled = false })" >/dev/null
        if hyprctl monitors all -j | jq -e --arg o "$1" 'any(.[]; .name == $o and .mirrorOf != "none")' >/dev/null; then
          return 0
        fi
        sleep 0.3
        i=$((i + 1))
      done
      return 1
    }

    mode=''${1:-menu}

    if [ "$mode" = menu ]; then
      if [ "$interne_mort" = 1 ]; then
        entrees="Dupliquer
Étendre
Deuxième écran uniquement"
        lignes=3
      else
        entrees="Écran du PC uniquement
Dupliquer
Étendre
Deuxième écran uniquement"
        lignes=4
      fi
      choix=$(printf '%s\n' "$entrees" | fuzzel --dmenu --lines "$lignes" --prompt "Écrans  ") || exit 0
      case "$choix" in
        "Écran du PC uniquement")    mode=principal ;;
        "Dupliquer")                 mode=dupliquer ;;
        "Étendre")                   mode=etendre ;;
        "Deuxième écran uniquement") mode=externe ;;
        *) exit 0 ;;
      esac
    fi

    if [ -z "$principal" ]; then
      prevenir "Aucun écran détecté."
      exit 1
    fi

    if [ "$mode" = principal ] && [ "$interne_mort" = 1 ]; then
      prevenir "L'écran intégré est hors service : ce mode n'afficherait plus rien."
      exit 0
    fi

    # Les trois modes à deux écrans n'ont de sens qu'avec une deuxième sortie branchée.
    if [ -z "$secondaires" ] && [ "$mode" != principal ]; then
      prevenir "Aucun deuxième écran branché."
      exit 0
    fi

    case "$mode" in
      principal)
        allumer "$principal"
        for s in $secondaires; do eteindre "$s"; done
        prevenir "Écran du PC uniquement."
        ;;
      dupliquer)
        allumer "$principal"
        for s in $secondaires; do copier "$s" "$principal"; done
        prevenir "Écrans dupliqués."
        ;;
      etendre)
        allumer "$principal"
        for s in $secondaires; do allumer "$s"; done
        prevenir "Bureau étendu."
        ;;
      externe)
        # Allumer avant d'éteindre : ne jamais se retrouver sans aucune sortie active.
        for s in $secondaires; do allumer "$s"; done
        eteindre "$principal"
        prevenir "Deuxième écran uniquement."
        ;;
      *)
        echo "Usage : ecrans [principal|dupliquer|etendre|externe]" >&2
        exit 2
        ;;
    esac
  '';
in
{
  options.bureau.ecranInterneMort = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Vrai si la dalle intégrée de la machine est hors service. Le mode « Écran du PC uniquement »
      est alors retiré du menu et refusé : il couperait la seule sortie encore visible.
    '';
  };

  options.bureau.modeEcran = lib.mkOption {
    type = lib.types.nullOr (lib.types.enum [ "principal" "dupliquer" "etendre" "externe" ]);
    default = null;
    example = "dupliquer";
    description = ''
      Mode d'affichage appliqué à l'ouverture de la session Hyprland, propre à chaque machine
      (à régler dans hosts/<machine>/). null : ne rien imposer, Hyprland garde le placement
      automatique de `hl.monitor`. Se change ensuite à la volée avec Super + P.
    '';
  };

  config.home.packages = [ ecrans ];
}
