# Préparer l’hôte portable

Modèle communiqué : **MSI GL75 9SFK** (actuellement sous Windows 11). Le plan souhaité
est d’effacer l’installation actuelle et de faire une installation propre en dual boot
NixOS / Windows 11, avec Windows limité à l’usage de League of Legends et des logiciels
qui en dépendent. Prévoir une sauvegarde externe avant de repartitionner : les données
présentes sur le disque choisi seront effacées.

MSI liste pour
la gamme 9SFK un écran 17,3 pouces Full HD en 120 ou 144 Hz, une GeForce RTX 2070
avec 8 Go de mémoire, du Wi-Fi 802.11ac / Bluetooth 5 et une batterie de 51 Wh.
Le sous-modèle régional détermine certaines variantes. La fiche du SKU 9SFK-1073CN
indique un Core i7-9750H ; à confirmer sur cette machine avant de figer les détails.

Référence : [fiche technique MSI GL75](https://www.msi.com/Laptop/GL75-9SX/Specification).

Ce dossier ne contient volontairement pas encore de configuration NixOS installable :
le SKU régional exact, le mode de démarrage, la disposition finale des partitions et
leurs UUID restent à relever sur cette machine.

## Inventaire communiqué

Il n’y a qu’un seul disque physique. Le disque 0 présente actuellement une partition
EFI de 300 Mo, deux partitions de récupération (987 Mo et 19,47 Go) et le volume C: de
933,02 Go, chiffré avec BitLocker, dont 226,04 Go sont libres. Les tailles visibles
totalisent environ 954 Go, soit un SSD commercialisé comme 1 To.

## Intention de partitionnement

Installer Windows 11 en premier, en UEFI, sur une partition NTFS dédiée ; garder sa
partition EFI et ses partitions de récupération. Installer ensuite NixOS dans l’espace
restant, en réutilisant l’EFI sans la formater. La taille Windows proposée est d’environ
150 Go. L’installateur Windows créera ses partitions système ; l’espace restant (environ
800 Go) sera alloué à NixOS. Riot indique 16 Go d’espace libre pour League of Legends et
Microsoft demande au moins 64 Go pour Windows 11 : ce
sont des minima, donc la partition doit garder de la marge pour les mises à jour et les
fichiers temporaires. [Exigences LoL](https://support.riotgames.com/en-us/league-of-legends/performance/minimum-and-recommended-system-requirements-league-of-legends/),
[exigences Windows 11](https://learn.microsoft.com/windows/whats-new/windows-11-requirements).

Le volume C: est chiffré BitLocker. Avant l’effacement, sauvegarder les fichiers à
conserver et vérifier que la sauvegarde est lisible. L’effacement des partitions
supprimera Windows, ses partitions de récupération et les données de ce disque ; la
clé de récupération BitLocker ne permettra pas de récupérer des données après formatage.

Le fixe a une disposition différente : Windows est sur un SSD séparé (Kingston), selon
`hosts/neyqoh-pc/disques.nix` et `hosts/neyqoh-pc/configuration.nix`. Sur le portable,
les deux systèmes partageront l’unique SSD de 1 To.

## Couche commune déjà disponible

`../../common/desktop.nix` assemble Home Manager, Hyprland, Stylix, le thème saisonnier
et les applications définies dans `../../home`. Les choix propres au portable devront
rester dans ses modules d’hôte : matériel généré, démarrage, système de fichiers,
GPU hybride RTX 2070 / Intel, alimentation et réseau. La RTX 2070 est confirmée pour
la gamme 9SFK, mais le routage Optimus et le GPU Intel exact doivent être relevés sur
le portable au démarrage de l’installateur.

## Avant de créer la cible du flake

Depuis l’installateur NixOS démarré sur le portable, relever la configuration matérielle
avec `nixos-generate-config`, puis vérifier les partitions EFI, racine et swap avant de
les décrire. Ne pas réutiliser `hosts/neyqoh-pc/hardware-configuration.nix` ni
`hosts/neyqoh-pc/disques.nix`.

Une fois l’inventaire des disques et le partitionnement décidés, créer
`configuration.nix` et `hardware-configuration.nix` dans ce dossier, puis ajouter une
cible `laptop` au flake.
