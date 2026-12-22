# Écrans : l'équivalent du Windows + P de Windows, sur Super + P (raccourci posé dans hyprland.nix).
# Sans argument, `ecrans` ouvre un menu fuzzel à quatre choix ; sinon il applique directement un mode :
#   ecrans principal | dupliquer | etendre | externe | suivant
# « principal » est l'écran intégré du portable (eDP/LVDS/DSI) ; à défaut, la première sortie branchée.
# Les sorties HEADLESS (écran virtuel de Sunshine sur le fixe) sont ignorées, le menu ne doit pas y toucher.
# Le mode appliqué à l'ouverture de session est `bureau.modeEcran`, réglé par machine dans hosts/<machine>/.
# Si `bureau.ecranInterneMort` est vrai, le mode « principal » disparaît du menu et est refusé : il
# éteindrait la seule sortie visible, sans retour possible autrement qu'à l'aveugle.
{ config, lib, pkgs, ... }:

let
  outils = lib.makeBinPath (with pkgs; [ hyprland jq fuzzel libnotify coreutils procps wtype ]);

  c = config.lib.stylix.colors;
  accent = config.bureau.accent;

  # Allure du menu : palette Stylix de la saison, et les mêmes codes visuels que les fenêtres
  # Hyprland (coins à 14, bordure de 2 à la couleur d'accent). Le flou derrière vient d'une
  # layer_rule sur le namespace « launcher » (hyprland.nix). Couleurs en RRGGBBAA, sans #.
  # Fichier XDG plutôt que chemin du store figé dans le script : `home.packages` est servi par
  # /etc/profiles/per-user, que l'activation d'une spécialisation de saison ne régénère pas. Un
  # fichier de config, lui, est relié à chaque changement de saison — le menu suit donc l'accent,
  # exactement comme hyprland.lua.
  menuIni = "${config.xdg.configHome}/fuzzel/ecrans.ini";

  menuIniTexte = ''
    font=Inter:size=14,JetBrainsMono Nerd Font:size=14
    # Pas de boîte de recherche : trois ou quatre choix, rien à filtrer. Le titre passe par --mesg
    # et rappelle le mode en cours, que le script présélectionne aussi (--select-index).
    hide-prompt=yes
    icons-enabled=no
    match-mode=fuzzy
    width=30
    horizontal-pad=22
    vertical-pad=18
    inner-pad=12
    line-height=30

    [colors]
    background=${c.base00}e6
    text=${c.base05}ff
    prompt=${c.base04}ff
    input=${c.base05}ff
    match=${accent}ff
    selection=${accent}ff
    selection-text=${c.base00}ff
    selection-match=${c.base00}ff
    counter=${c.base03}ff
    border=${accent}ff

    [border]
    width=2
    radius=14

    # Super + P (Mod4) pendant que le menu est ouvert descend d'un cran et boucle, comme Windows + P.
    # Le raccourci Hyprland est non consommant (hyprland.nix) pour que la touche arrive jusqu'ici.
    # Une combinaison ne peut viser qu'une action : libérer les variantes sans bouclage d'abord.
    [key-bindings]
    next=none
    prev=none
    # Control+n est la touche que le script envoie quand on rappuie sur Super + P. Hyprland n'a
    # aucun raccourci dessus, donc pas de boucle. Les deux formes sont déclarées parce qu'on ne
    # sait pas si le Super encore enfoncé se mélange au clavier virtuel de wtype.
    next-with-wrap=Down Control+n Mod4+Control+n
    prev-with-wrap=Up Control+p Mod4+Control+p
  '';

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

    # Menu déjà ouvert : rappuyer sur Super + P descend d'un cran et boucle, comme Windows + P.
    # Le raccourci Hyprland reste consommant (rien ne part dans la fenêtre au premier plan), donc
    # c'est ici qu'on relaie la touche à fuzzel, via un clavier virtuel.
    if [ "$mode" = menu ] && pgrep -x fuzzel >/dev/null 2>&1; then
      wtype -M ctrl -k n -m ctrl
      exit 0
    fi

    # Glyphes Nerd Font : portable, duplication, deux écrans côte à côte, écran seul.
    ligne_mode() {
      case "$1" in
        principal) printf '󰌢   Écran du PC uniquement' ;;
        dupliquer) printf '󰆏   Dupliquer' ;;
        etendre)   printf '󰍺   Étendre' ;;
        externe)   printf '󰍹   Deuxième écran uniquement' ;;
      esac
    }

    # Mode en cours, lu sur l'état réel des sorties : un écran qui en recopie un autre, le principal
    # éteint, tous les secondaires éteints, ou rien de tout ça — le bureau est étendu.
    etat_courant() {
      if printf '%s' "$etat" | jq -e 'any(.[]; .mirrorOf != "none")' >/dev/null 2>&1; then
        echo dupliquer; return
      fi
      if [ "$(eteint "$principal")" = true ]; then
        echo externe; return
      fi
      for s in $secondaires; do
        if [ "$(eteint "$s")" = false ]; then echo etendre; return; fi
      done
      echo principal
    }
    eteint() {
      printf '%s' "$etat" | jq -r --arg n "$1" '[.[] | select(.name==$n) | .disabled] | first // false'
    }
    libelle() {
      case "$1" in
        principal) echo "écran du PC seul" ;;
        dupliquer) echo "duplication" ;;
        etendre)   echo "bureau étendu" ;;
        externe)   echo "deuxième écran seul" ;;
      esac
    }

    cles="principal dupliquer etendre externe"
    if [ "$interne_mort" = 1 ]; then
      cles="dupliquer etendre externe"
    fi

    # `suivant` applique directement le mode d'après, sans rien afficher : c'est le seul geste qui
    # garde un sens sur l'écran de verrouillage, où la surface de verrouillage masque tout et
    # garde le clavier. À l'aveugle, on appuie jusqu'à voir quelque chose.
    if [ "$mode" = suivant ]; then
      actuel=$(etat_courant)
      premier=""
      prendre=0
      mode=""
      for k in $cles; do
        if [ -z "$premier" ]; then premier="$k"; fi
        if [ "$prendre" = 1 ]; then mode="$k"; prendre=0; fi
        if [ "$k" = "$actuel" ]; then prendre=1; fi
      done
      if [ -z "$mode" ]; then mode="$premier"; fi
    fi

    if [ "$mode" = menu ]; then

      actuel=$(etat_courant)
      entrees=""
      lignes=0
      index=0
      for k in $cles; do
        entrees="$entrees$(ligne_mode "$k")
"
        if [ "$k" = "$actuel" ]; then index=$lignes; fi
        lignes=$((lignes + 1))
      done

      choix=$(printf '%s' "$entrees" | fuzzel --config "${menuIni}" --dmenu --lines "$lignes" \
        --mesg "Mode actuel : $(libelle "$actuel")" --select-index "$index") || exit 0

      mode=""
      for k in $cles; do
        if [ "$choix" = "$(ligne_mode "$k")" ]; then mode="$k"; fi
      done
      if [ -z "$mode" ]; then exit 0; fi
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
        echo "Usage : ecrans [principal|dupliquer|etendre|externe|suivant]" >&2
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
  config.xdg.configFile."fuzzel/ecrans.ini".text = menuIniTexte;
}
