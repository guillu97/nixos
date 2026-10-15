{ ... }:

# Disques NTFS de l'ancien Windows (UUID relevés sur Pop!_OS le 15/10/2026).
# "nofail" : le démarrage ne bloque pas si un disque est absent.
let
  ntfs = [ "uid=1000" "gid=100" "umask=022" "nofail" "x-systemd.device-timeout=5s" ];
in
{
  boot.supportedFilesystems = [ "ntfs" ];

  fileSystems."/mnt/ssd" = {
    device = "/dev/disk/by-uuid/F868C6E768C6A42A"; # Kingston 120 Go « SSDgames » (contient Migration/)
    fsType = "ntfs3";
    options = ntfs;
  };
  fileSystems."/mnt/donnees" = {
    device = "/dev/disk/by-uuid/08E0A8DBE0A8CFEC"; # WD 1 To « Disque Données »
    fsType = "ntfs3";
    options = ntfs;
  };
  fileSystems."/mnt/jeux" = {
    device = "/dev/disk/by-uuid/D880DA4E80DA32AC"; # WD 1 To « Disque Jeux »
    fsType = "ntfs3";
    options = ntfs;
  };
}
