# Options du bureau partagées entre les modules (Home Manager)
{ lib, ... }:

{
  options.bureau = {
    accent = lib.mkOption {
      type = lib.types.str;
      description = "Couleur d'accent de la saison active (hex sans #).";
    };

    ville = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "Fontenay-aux-Roses, France";
      description = ''
        Ville par défaut pour la météo et les horaires de lever/coucher du soleil, propre à chaque machine
        (à régler dans hosts/<machine>/). null : rien d'imposé, la position se règle ponctuellement dans
        Noctalia (Paramètres → Lieu, ou localisation automatique par IP) et reste sur cette machine.
      '';
    };
  };
}
