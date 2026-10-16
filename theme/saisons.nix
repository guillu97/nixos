# Les 4 thèmes de saison : palette base16 (sombre), couleur d'accent, icônes, et fonds forêt 4K
# pour chaque moment de la journée (aube, jour, soir, nuit) avec les heures de passage de la saison.
# Les fonds sont dessinés par foret.mjs au moment du build (reproductible, mis en cache par Nix).
{ pkgs, lib }:

let
  dessiner = saison: moment: pkgs.runCommand "fond-foret-${saison}-${moment}.png" {
    nativeBuildInputs = [ pkgs.nodejs pkgs.librsvg ];
  } ''
    node ${./foret.mjs} ${saison} ${moment} 3840 2160 > fond.svg
    rsvg-convert fond.svg -o $out
  '';

  # Icônes Papirus avec des dossiers à la couleur de la saison
  icones = couleur: pkgs.papirus-icon-theme.override { color = couleur; };

  # heures : début de l'aube, du jour, du soir et de la nuit (HHMM, heure locale, approximatif pour Paris)
  saison = nom: accent: dossiers: heures: schema:
    let fonds = lib.genAttrs [ "aube" "jour" "soir" "nuit" ] (dessiner nom); in {
      inherit nom accent heures fonds;
      fond = fonds.jour; # fond « de référence » (Stylix)
      icones = icones dossiers;
      schema = schema // { scheme = "Forêt — ${nom}"; author = "neyqoh"; };
    };
in
{
  # Givre : bleus froids, neige
  hiver = saison "hiver" "8fb8e8" "nordic" { aube = "0730"; jour = "0930"; soir = "1630"; nuit = "1815"; } {
    base00 = "1a2029"; base01 = "232b36"; base02 = "2e3946"; base03 = "4b5a6b";
    base04 = "8a9bb0"; base05 = "d8e1eb"; base06 = "e8eef4"; base07 = "f4f7fa";
    base08 = "e0838f"; base09 = "e8a87c"; base0A = "e9cf8f"; base0B = "a8cfa0";
    base0C = "8fd0d6"; base0D = "8fb8e8"; base0E = "b9a6e0"; base0F = "c79a8e";
  };

  # Mousse et fleurs de cerisier
  printemps = saison "printemps" "f0a6c8" "pink" { aube = "0630"; jour = "0830"; soir = "1900"; nuit = "2100"; } {
    base00 = "1b221f"; base01 = "232c28"; base02 = "2f3a34"; base03 = "4f6157";
    base04 = "93a89b"; base05 = "dfe8df"; base06 = "eef2ea"; base07 = "f7f9f3";
    base08 = "e88a9e"; base09 = "eba67e"; base0A = "e6d38a"; base0B = "9fd08a";
    base0C = "8fd1bf"; base0D = "8fb9d9"; base0E = "f0a6c8"; base0F = "c49a86";
  };

  # Sous-bois et lumière dorée
  ete = saison "ete" "e8c46a" "yellow" { aube = "0545"; jour = "0800"; soir = "2030"; nuit = "2215"; } {
    base00 = "1c2119"; base01 = "252c21"; base02 = "303a2b"; base03 = "556349";
    base04 = "9aa889"; base05 = "e6e0c8"; base06 = "f0ead4"; base07 = "f8f4e6";
    base08 = "e67e6e"; base09 = "e69a5c"; base0A = "e8c46a"; base0B = "a7c080";
    base0C = "83c092"; base0D = "7fbbb3"; base0E = "d699b6"; base0F = "b8946a";
  };

  # Braises et feuilles mortes
  automne = saison "automne" "e8883e" "deeporange" { aube = "0700"; jour = "0900"; soir = "1730"; nuit = "1930"; } {
    base00 = "211917"; base01 = "2b211e"; base02 = "382b26"; base03 = "5e4a40";
    base04 = "a8907f"; base05 = "ecdccb"; base06 = "f4e8da"; base07 = "faf3ea";
    base08 = "e0604a"; base09 = "e8883e"; base0A = "e8b54a"; base0B = "b5b860";
    base0C = "8fb8a0"; base0D = "8fa8c8"; base0E = "d08a9e"; base0F = "a8643c";
  };
}
