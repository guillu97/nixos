{ ... }:

# Disques NTFS de l'ancien Windows (UUID relevés sur Pop!_OS le 15/10/2026).
# "nofail" : le démarrage ne bloque pas si un disque est absent.
# x-gvfs-show : les afficher dans la barre latérale de Fichiers (Nautilus).
let
  ntfs = nom: [
    "uid=1000"
    "gid=100"
    "umask=022"
    "nofail"
    "x-systemd.device-timeout=5s"
    "x-gvfs-show"
    "x-gvfs-name=${nom}"
  ];
in
{
  boot.supportedFilesystems = [ "ntfs" ];

  fileSystems."/mnt/ssd" = {
    device = "/dev/disk/by-uuid/F868C6E768C6A42A"; # Kingston 120 Go « SSDgames » (contient Migration/)
    fsType = "ntfs3";
    options = ntfs "SSDgames";
  };
  fileSystems."/mnt/donnees" = {
    device = "/dev/disk/by-uuid/08E0A8DBE0A8CFEC"; # WD 1 To « Disque Données »
    fsType = "ntfs3";
    options = ntfs "Données";
  };
  fileSystems."/mnt/jeux" = {
    device = "/dev/disk/by-uuid/D880DA4E80DA32AC"; # WD 1 To « Disque Jeux »
    fsType = "ntfs3";
    options = ntfs "Jeux";
  };

  # Le disque système n'a presque plus de place. Le runtime Nexus, les préfixes
  # Proton et le cache de shaders vivent dans cette image ext4 (créée sur Disque Jeux).
  fileSystems."/home/neyqoh/.local/share/xodus-nexus" = {
    device = "/mnt/jeux/linux-ext4/xodus.img";
    fsType = "ext4";
    options = [
      "loop"
      "nofail"
      "x-systemd.requires-mounts-for=/mnt/jeux"
      "x-systemd.device-timeout=10s"
    ];
  };
}
