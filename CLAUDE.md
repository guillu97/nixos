# NixOS — PC fixe de Guillaume (`neyqoh-pc`)

Réponses en français, directes et concises. Ce dépôt décrit **tout le système** : modifier les fichiers, jamais installer à la main.
Contexte matériel et historique de la migration Windows : `/mnt/jeux/Migration/CLAUDE.md` et `applications_linux.md`.

## Structure
- `flake.nix` — entrée unique (nixpkgs unstable + Home Manager)
- `hosts/neyqoh-pc/configuration.nix` — système : Hyprland + Plasma (secours), NVIDIA RTX 5060 (pilote open), Steam, Sunshine, Tailscale, Wake-on-LAN…
- `hosts/neyqoh-pc/disques.nix` — montages NTFS (`/mnt/donnees`, `/mnt/jeux`). Le Kingston n'est plus monté : c'est le SSD prévu pour Windows.
- `hosts/neyqoh-pc/hardware-configuration.nix` — généré à l'installation, ne pas éditer à la main
- `home/default.nix` — applications et dotfiles de l'utilisateur `neyqoh` ; `home/bureau/` — modules du bureau (Hyprland…)
- `theme/` — thème « forêt des saisons » : Stylix, 4 palettes (`saisons.nix`), photos dans `assets/wallpapers/` (aube, jour, soir, nuit), commande `saison`

## Commandes
Le dépôt se trouve dans `~/nixos` (copie de travail, suivie par git). Depuis ce dossier :
- Valider sans appliquer : `nix flake check` puis `nixos-rebuild build --flake .#neyqoh-pc`
- Appliquer : `sudo nixos-rebuild switch --flake .#neyqoh-pc`
- Tester sans rendre permanent : `sudo nixos-rebuild test --flake .#neyqoh-pc`
- Mettre à jour : `nix flake update` puis rebuild
- Retour arrière : `sudo nixos-rebuild switch --rollback` (ou choisir une génération au démarrage)

`/etc/nixos` ne contient plus rien (gabarit de l'installateur retiré, il reste un `LISEZMOI.md`) : toujours passer par `--flake`.

## Personnalisation du bureau (Hyprland)
- Couleurs, polices, curseur, fond : `theme/` (Stylix, ne pas coder de couleur en dur : `config.lib.stylix.colors` et `config.bureau.accent`). Fenêtres et raccourcis : `home/bureau/hyprland.nix`. Plan complet : `docs/plan-bureau.md`.
- Saisons : hiver = config de base, printemps/été/automne = spécialisations Home Manager. `saison` (auto selon la date) ou `saison automne` pour essayer ; `saisonForcee` dans `theme/default.nix` pour figer.
- Boucle de travail : modifier → `nixos-rebuild build` → `switch` → capture avec `grim /tmp/ecran.png` → lire l'image pour vérifier le rendu.
  Hyprland est configuré **en Lua** (`configType = "lua"`, le format .conf disparaît en 0.57) : API dans `$(Hyprland)/share/hypr/stubs/hl.meta.lua`. Toujours valider avant switch : `Hyprland --verify-config -c <hyprland.lua généré>` (attrapent clés et champs inconnus). Session UWSM non utilisée (masquée).
  Conséquence du Lua, vérifiée sur la machine : **`hyprctl keyword` ne marche plus** (« keyword can't work with non-legacy parsers ») → `hyprctl eval 'hl.monitor({ … })'`, et **`hyprctl dispatch` attend du Lua** → `hyprctl dispatch 'hl.dsp.exec_cmd("…")'`. Les autres sous-commandes sont inchangées (`monitors`, `devices`, `output create|remove`, `switchxkblayout`, `reload`). Les champs omis d'un `hl.monitor` gardent leur valeur précédente : donner explicitement `mirror = ""` et `disabled = false` pour les effacer.
- **Ce qui doit suivre la saison va dans un fichier de config, pas dans un script du store.** `home.packages` est servi par `/etc/profiles/per-user`, que l'activation d'une spécialisation ne régénère pas : un chemin du store figé dans un `writeShellScriptBin` garde l'accent d'hiver pour toujours. Les fichiers XDG (`xdg.configFile`) et les dotfiles Home Manager, eux, sont reliés à chaque `saison` — c'est ce que fait `hyprland.lua`, et maintenant `~/.config/fuzzel/ecrans.ini`. Vérifier avec `saison printemps` puis `grep` dans le fichier généré.
- Écrans : `ecrans` (équivalent de Windows + P, sur **Super + P** ; rappuyer fait défiler les modes en bouclant, Entrée valide) — menu fuzzel ou argument direct `principal|dupliquer|etendre|externe|suivant`, voir `home/bureau/ecrans.nix`. Mode appliqué à l'ouverture de session : `bureau.modeEcran` par machine ; `bureau.ecranInterneMort` retire le mode « écran du PC seul » quand la dalle est morte. Super + Maj + P = pseudo-tuilage (ancien Super + P). **Super + Ctrl + P** applique le mode suivant sans rien afficher, et passe sur l'écran de verrouillage (drapeau `locked`) : à l'aveugle, on appuie jusqu'à voir quelque chose. Le menu, lui, ne peut pas servir verrouillé (la surface de verrouillage couvre tout et garde le clavier), et **rien n'est possible au greeter** : `noctalia-greeter-compositor` est un compositeur wlroots minimal, sans aucun système de raccourcis ni `hyprctl`.
- Session de secours : KDE Plasma 6, à choisir sur l'écran de connexion (Noctalia Greeter, via greetd) si Hyprland ne démarre pas. En dernier recours : Ctrl+Alt+F2, connexion en console, `sudo nixos-rebuild switch --rollback`.
- Réglages par machine (portable, autre PC) : `home-manager.users.neyqoh.bureau.*` dans `hosts/<machine>/` (ex. `bureau.ville` pour la météo ; null = position donnée ponctuellement dans Noctalia, gardée sur la machine).
- Terminaux : ghostty (SUPER+Entrée) et kitty (SUPER+MAJ+Entrée), invite starship : `home/bureau/terminal.nix`. Barre, lanceur, verrouillage : Noctalia, `home/bureau/shell.nix`.
- NVIDIA : variables d'environnement dans `configuration.nix` ; en cas d'écran noir ou de plantage, tester d'abord ces variables.

## Règles
- **sudo** : sans mot de passe pour `neyqoh` (`security.sudo.extraRules`, `configuration.nix`) : Claude et Grok lancent eux-mêmes `sudo nixos-rebuild switch` et les commandes root. Ne jamais saisir ni demander le mot de passe.
- Toujours faire un `build` réussi avant un `switch`. Un `switch` qui touche NVIDIA, le noyau ou le démarrage : prévenir et demander avant.
- Après chaque changement validé : `git add -A && git commit`. Ne jamais committer de secrets (clés, tokens, mots de passe Wi-Fi).
- `system.stateVersion` et `home.stateVersion` ne changent jamais.
- Ne jamais formater ni monter le Kingston depuis NixOS une fois Windows installé dessus. La sauvegarde `Migration/` est sur `/mnt/jeux/Migration`. Ne pas formater Disque Jeux ni Disque Données.
- Logiciel propriétaire : `allowUnfree` est activé globalement.

## Particularités matérielles
- Ethernet `eno1` (Intel I218-V, MAC `AC:9E:17:83:4C:CA`) : Wake-on-LAN par règle udev, uniquement par câble.
- Wi-Fi USB TP-Link TX10UB (RTL8851BU) : pilote du noyau ≥ 6.17 (`boot.kernelPackages = linuxPackages_latest`).
- Sunshine sans écran branché : `ecran-virtuel` force l'EDID du Samsung sur HDMI-A-1 et ouvre la session tout seul (`hosts/neyqoh-pc/configuration.nix`).
- Bloquants connus sous Linux : Riot Vanguard (LoL/TFT/2XKO), cTrader + robots cAlgo, Avast VPN → portable Windows.
