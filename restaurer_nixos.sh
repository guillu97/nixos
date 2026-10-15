#!/usr/bin/env bash
# À lancer UNE FOIS sur NixOS installé (après le premier démarrage) pour restaurer
# projets, mémoire Claude, clés SSH et git depuis la sauvegarde Windows.
# Les disques NTFS sont montés par disques.nix (/mnt/ssd, /mnt/donnees, /mnt/jeux).
set -euo pipefail
M=/mnt/ssd/Migration
[ -d "$M" ] || { echo "Sauvegarde introuvable : $M (le disque /mnt/ssd est-il monté ?)"; exit 1; }
bash "$M/restaurer_linux.sh"
echo "Étapes suivantes : claude (se connecter), gh auth login, ssh -T git@github.com, tailscale up, rclone config."
