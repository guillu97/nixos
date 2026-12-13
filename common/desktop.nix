# Environnement utilisateur commun aux machines : Home Manager, Hyprland et thème.
# Les réglages de démarrage, noyau, GPU, disques et réseau restent dans chaque hôte.
{ home-manager, stylix, ... }:

{
  imports = [
    home-manager.nixosModules.home-manager
    stylix.nixosModules.stylix
    ../theme
  ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "sauvegarde";
  home-manager.users.neyqoh = import ../home;
}
