# Plan de personnalisation du bureau (Hyprland, déclaratif)

Objectif : un bureau très soigné, **entièrement décrit dans ce dépôt** (une machine neuve = `nixos-rebuild switch` et tout revient à l'identique).
**Décidé le 16/10/2026 : thème « forêt des saisons »** (inspiré des fonds Solus) : 4 palettes (`theme/saisons.nix`), bascule automatique à chaque équinoxe/solstice. **18/10/2026** : les dessins de `theme/foret.mjs` sont remplacés par 16 photos dans `assets/wallpapers/` (4 saisons × aube, jour, soir, nuit). Même forêt dans une saison, seule la lumière change. Faites : phases 0, 1, 3, 6 (ghostty + kitty, starship, outils), écran de connexion (phase 5) (Noctalia : barre, lanceur, notifications, OSD, fond) et 4 (verrouillage/veille par Noctalia, pas hyprlock). Phase 2 commencée.

Écran actuel : 1 × HDMI-A-1 1920×1080 @ 60 Hz, RTX 5060.

## Principes
1. **Une seule source pour les couleurs, polices et fond d'écran : Stylix** (flake `nix-community/stylix`).
   Il propage le thème à GTK, Qt, Hyprland, kitty/ghostty, VS Code, btop, fuzzel/mako, GRUB, curseur… au lieu de régler chaque appli.
2. **Fonds d'écran dans le dépôt** (`assets/wallpapers/`) : pas de dépendance à un dossier local.
3. **`home.nix` découpé en modules** pour rester lisible :
   ```
   home/
     default.nix        # importe le reste (ex-home.nix : applis, git, vscode…)
     bureau/
       theme.nix        # Stylix : palette, polices, curseur, icônes, fond
       hyprland.nix     # fenêtres, animations, raccourcis, règles
       shell.nix        # barre / notifications / lanceur / centre de contrôle
       verrouillage.nix # hyprlock + hypridle
       terminal.nix     # kitty, starship, fastfetch, btop, cava, outils CLI
   ```
4. **Rien d'éditable à la souris qui ne soit pas reporté ici** : les réglages faits dans une interface graphique sont recopiés dans le `.nix`
   correspondant, sinon ils sont perdus au prochain rebuild ou sur une autre machine.
5. Une phase = un `build` → `switch` → capture d'écran → commit. Retour arrière : `sudo nixos-rebuild switch --rollback`.

## Choix à faire (proposition en gras)
| Sujet | Options |
|---|---|
| Palette | ~~Catppuccin Mocha~~ → **4 palettes de saison** (fait) · Rosé Pine · Tokyo Night · Kanagawa · Everforest · générée depuis le fond d'écran |
| « Shell » (barre, notifs, lanceur, OSD, centre de contrôle) | **Noctalia** (Quickshell, module Home Manager avec réglages déclaratifs) · DankMaterialShell (Material 3, très complet, réglages surtout via son interface) · Waybar + mako + fuzzel thémés par Stylix (le plus léger, le moins spectaculaire) |
| Terminal | **kitty** (déjà là) · ghostty |
| Écran de connexion | ~~SDDM~~ → **Noctalia Greeter** (fait : reprend fond et couleurs de la saison via `greeter_sync`) |

Disponibles dans le nixpkgs épinglé (vérifié le 15/10/2026) : quickshell 0.3.2, noctalia-shell 4.7.7 (module HM `programs.noctalia…`),
dms-shell 1.6.3 (module NixOS `programs.dms-shell`), matugen, hyprlock, hypridle, hyprpolkitagent, swww/awww, walker, vicinae,
bibata-cursors, sddm-astronaut, catppuccin-sddm, starship, fastfetch, btop, cava, plugin `hyprlandPlugins.hyprspace` (vue d'ensemble).
Absents : hyprpanel, hyprexpo.

## Phases

### 0. Restructuration (aucun changement visible)
- Ajouter l'input `stylix` à `flake.nix` (`inputs.nixpkgs.follows = "nixpkgs"`), module NixOS `stylix.nixosModules.stylix`.
- Découper `home.nix` en `home/…` comme ci-dessus ; `build` doit produire exactement le même système.

### 1. Fondations visuelles (`theme.nix`)
- `stylix.base16Scheme` (palette choisie), `stylix.image` (fond du dépôt), `stylix.polarity = "dark"`.
- Polices : interface **Inter**, code **JetBrains Mono Nerd Font**, emoji Noto Color Emoji ; tailles 11/12.
- Curseur **Bibata Modern Ice** (taille 24) ; icônes **Papirus-Dark** (couleur de dossiers assortie à la palette).
- GTK 3/4 + Qt (Dolphin/Okular en sombre), `dconf` `prefer-dark` pour les applis libadwaita.
- Retirer `catppuccin-gtk` des paquets (Stylix s'en charge).

### 2. Hyprland soigné (`hyprland.nix`)
- Bordures en dégradé issues de la palette, `rounding = 14`, ombres douces, flou `size 8 / passes 3` + `vibrancy`.
- Animations sur mesure (courbes `bezier` type « overshot » pour l'ouverture, glissement des espaces de travail, fondu des couches).
- Règles de fenêtres : terminal légèrement translucide, pavucontrol/qpwgraph/Nautilus-dialogues flottants et centrés,
  Steam/jeux sans flou ni transparence et en `immediate` (tearing autorisé pour la latence), Picture-in-Picture épinglé.
- `layerrule` : flou derrière la barre, les notifications et le lanceur.
- Espace de travail spécial (scratchpad `SUPER+S`) ; vue d'ensemble via le plugin `hyprspace` ; gestes souris/clavier cohérents.
- Raccourcis complets : volume/luminosité/média, capture (zone, fenêtre, écran → `~/Images/Captures`), sélecteur de couleur, presse-papiers.
- Agent polkit `hyprpolkitagent` (fenêtres de mot de passe pour gparted & co), `hyprcursor`.
- NVIDIA : garder `LIBVA_DRIVER_NAME`, ajouter si besoin `cursor.no_hardware_cursors` en cas de curseur qui clignote.

### 3. Shell de bureau (`shell.nix`) — remplace waybar, mako, fuzzel, hyprpaper
Avec **Noctalia** : barre flottante arrondie (espaces de travail, appli active, média, tray, réseau, son, Bluetooth, horloge),
centre de contrôle, notifications avec historique, lanceur d'applis + calculatrice + presse-papiers, OSD volume/luminosité,
gestionnaire de fonds d'écran. Réglages et couleurs déclarés dans le module HM, couleurs lues depuis `config.lib.stylix.colors`.
Ne pas activer la génération de couleurs depuis le fond d'écran à l'exécution (non reproductible) sauf si cette option est choisie.

### 4. Verrouillage et veille (`verrouillage.nix`)
- **hyprlock** : fond flouté, grande horloge, avatar, champ de mot de passe aux couleurs de la palette.
- **hypridle** : verrouillage à 10 min, écran éteint à 15 min. **Pas de mise en veille automatique**
  (Sunshine/Moonlight et Wake-on-LAN : une session Moonlight ne doit jamais être coupée) ; inhibition pendant la lecture vidéo/jeu.

### 5. Écran de connexion et démarrage (système, `configuration.nix`) — à confirmer avant `switch`
- **Fait** : Noctalia Greeter (greetd) à la place de SDDM, synchronisé avec Noctalia (fond et couleurs de la saison).
- GRUB (BIOS legacy) : thème via Stylix (`stylix.targets.grub`), résolution 1920×1080.
- Option : Plymouth (écran de démarrage animé). Touche au démarrage + NVIDIA → testé en dernier, avec rollback prêt.

### 6. Terminal et outils (`terminal.nix`)
- kitty thémé par Stylix, transparence 0.9, ligatures, padding.
- Invite **starship** (palette, git, durée des commandes), **fastfetch** avec logo NixOS, **btop** thémé, **cava** (visualiseur audio).
- Confort : `eza`, `bat`, `zoxide`, `fzf`, `ripgrep` via `programs.*` de Home Manager (configs générées).

### 7. Applis
- VS Code : thème et police via Stylix (`stylix.targets.vscode`).
- Spotify : `spicetify-nix` (flake) aux couleurs de la palette — optionnel.
- Discord : Vesktop + thème Stylix — optionnel.
- Navigateurs (Brave/Chrome) : thème sombre GTK suivi ; pas de thématisation fine déclarative possible.

## Risques connus
- Stylix suit Home Manager unstable : en cas d'erreur d'évaluation après `nix flake update`, épingler Stylix sur la révision précédente.
- Les shells Quickshell évoluent vite : options renommées possibles d'une version à l'autre (lire les avertissements du `build`).
- Flou + transparence dans les jeux = baisse d'i/s → règles de fenêtres dédiées (phase 2).
- Plymouth/GRUB + NVIDIA : seule phase qui touche au démarrage, à faire en dernier et sur confirmation.
