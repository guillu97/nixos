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

Le portable démarre en UEFI avec Secure Boot activé et TPM prêt. Les GPU confirmés
depuis l'installateur sont l'Intel UHD 630 (`0000:00:02.0`, `8086:3e9b`) et la NVIDIA
GeForce RTX 2070 Mobile (`0000:01:00.0`, `10de:1f10`). La configuration utilise Intel
par défaut et PRIME offload (`nvidia-offload <commande>`) pour réveiller la NVIDIA
uniquement pour les applications qui en ont besoin. Le SKU régional exact reste à
confirmer.

## Inventaire communiqué

Le SSD interne est le Samsung NVMe `MZVLB1T0HALR-00000` (`/dev/nvme0n1`, 953,9 Gio).
Le disque externe Seagate d'environ 1 To qui contient Ventoy apparaît comme
`/dev/sda` : ne jamais le choisir comme destination d'installation. Le relevé récent
depuis l'ISO montre une EFI de 200 Mio, une MSR de 16 Mio, un Windows BitLocker de
149,1 Gio et une partition NTFS de récupération de 906 Mio ; il ne montre pas la
partition de récupération de 19,47 Go précédemment signalée. Vérifier la table complète
avant de repartitionner. Ces partitions seront supprimées lors de la clean install.

## Intention de partitionnement

Installer Windows 11 en premier, en UEFI/GPT. Prévoir une partition EFI FAT32 de 1 Gio
pour Windows et Lanzaboote, une MSR de 16 Mio, C: de 150 Gio, puis les partitions de
récupération Windows créées par l’installateur. Installer ensuite NixOS dans l’espace
restant (environ 800 Gio), en réutilisant l’EFI sans la formater. Riot indique 16 Go
d’espace libre pour League of Legends et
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
et les applications définies dans `../../home`. La cible `neyqoh-laptop-bootstrap`
installe d’abord systemd-boot ; la cible `neyqoh-laptop` active ensuite Lanzaboote et
Secure Boot. `../../common/reboot-windows-systemd.nix` fournit l’application qui choisit
Windows pour un seul démarrage avec un délai de menu d’une seconde.

La configuration matérielle `hardware-configuration.nix` est un gabarit à remplacer
par la sortie réelle de `nixos-generate-config` après partitionnement et formatage.

## Préparation de l'installation

Ne pas réutiliser `hosts/neyqoh-pc/hardware-configuration.nix` ni
`hosts/neyqoh-pc/disques.nix`. Garder les clés Secure Boot dans `/var/lib/sbctl` sur le
portable et en faire une sauvegarde privée hors dépôt. Avant de modifier Secure Boot,
suspendre BitLocker ; le réactiver après avoir vérifié que Windows et NixOS démarrent.

## Écran intégré hors service

La dalle 17,3 pouces du portable n'affiche plus rien (noir, rétroéclairage éteint) : la machine
s'utilise sur un écran branché en HDMI. Le compositeur voit toujours `eDP-1` comme une sortie
valide en 1920x1080@144, elle est simplement invisible. La session s'ouvre donc en **duplication**
(`bureau.modeEcran = "dupliquer"` dans `configuration.nix`) pour que tout le bureau tienne sur
l'écran externe, et `bureau.ecranInterneMort = true` retire du menu Super + P le mode
« écran du PC uniquement », qui couperait la seule sortie encore visible.

Si rien ne s'affiche après le démarrage, l'écran externe n'était probablement pas branché au
moment de l'ouverture de session : le brancher puis lancer `ecrans dupliquer` à l'aveugle, ou
passer par Ctrl+Alt+F2 et une console.
