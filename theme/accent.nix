# Couleur d'accent de la saison (hex sans #), utilisée par les modules du bureau (bordures, barre…)
{ lib, ... }:

{
  options.bureau.accent = lib.mkOption {
    type = lib.types.str;
    description = "Couleur d'accent de la saison active (hex sans #).";
  };
}
