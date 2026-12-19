# Jeux sur le portable MSI GL75 9SFK (i7-9750H + RTX 2070 Mobile).
#
# Le facteur limitant n'est pas le GPU : c'est la thermique. Mesuré le 19/12/2026,
# 12 threads en charge, rien d'autre qui tourne :
#   repos   3680 MHz / 78 °C      (gouverneur « performance » en permanence)
#   t=5 s   3000 MHz / 95 °C      mur thermique atteint en cinq secondes
#   t=25 s  2700 MHz / 95 °C      -33 % de fréquence, et le GPU ne chauffe pas encore
# Le BIOS MSI ne pose aucune limite de puissance (PL1 = PL2 = 200 W, MSR 0x610) :
# le processeur monte jusqu'au seuil TCC de 95 °C (Tjmax 100, offset 5) puis
# s'effondre. Path of Exile 2 étant très dépendant du processeur, tout ce module
# vise à lui rendre du budget thermique.

{ config, lib, pkgs, ... }:

{
  # ---------- Mémoire ----------
  # 16 Go sans aucun swap : Proton + le jeu + Hyprland laissent le noyau sans
  # marge, d'où des à-coups quand le cache de pages est évincé. zram compresse
  # en RAM, sans écriture sur le SSD.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  boot.kernel.sysctl = {
    # Réglages adaptés à zram : swapper tôt coûte peu, relire est immédiat.
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    # Les jeux Windows font des accès mémoire non alignés que le noyau pénalise
    # en sérialisant tous les cœurs. Inutile ici.
    "kernel.split_lock_mitigate" = 0;
  };

  # ---------- Thermique ----------
  # Sans régulation, le processeur oscille entre le mur des 95 °C et un
  # effondrement de fréquence. thermald pilote les limites Intel (RAPL, états P)
  # pour tenir une fréquence plus basse mais stable : les temps d'image en
  # dépendent plus que la fréquence crête.
  services.thermald.enable = true;

  # ---------- Synchronisation Windows ----------
  # ntsync implémente les primitives NT côté noyau : moins de surcharge
  # processeur que esync/fsync sous Proton, ce qui compte quand c'est justement
  # le processeur qui manque. Proton 10+ le prend tout seul si /dev/ntsync existe.
  boot.kernelModules = [ "ntsync" ];

  # ---------- GameMode ----------
  # Au repos la machine reste en profil économe (elle cuit à 78 °C en
  # « performance » permanent, donc zéro marge au lancement d'un jeu) ; gamemode
  # bascule en performance uniquement le temps de la partie.
  programs.gamemode.settings = {
    general = {
      renice = 10;
      softrealtime = "auto";
      inhibit_screensaver = 1;
      defaultgov = "powersave";
      desiredgov = "performance";
    };
    # Pas d'optimisation GPU : forcer la RTX 2070 à fond lui fait prendre du
    # budget thermique au processeur, qui en a bien plus besoin.
  };

  # ---------- Outils ----------
  environment.systemPackages = with pkgs; [
    mangohud            # mesurer avant de régler quoi que ce soit
    gamescope           # cadencement d'images de secours si Hyprland cale
    lm_sensors
    nvtopPackages.full
  ];

  # MangoHud doit être visible depuis l'environnement FHS de Steam, sinon la
  # couche Vulkan n'est pas trouvée au lancement d'un jeu Proton.
  programs.steam.extraPackages = [ pkgs.mangohud ];

  # Surcouche MangoHud : de quoi distinguer d'un coup d'œil une limite
  # processeur d'une limite GPU, et voir la fréquence réelle sous throttling.
  # Bascule : Maj droite + F12.
  home-manager.users.neyqoh.programs.mangohud = {
    enable = true;
    settings = {
      fps = true;
      frametime = true;
      frame_timing = 1;
      cpu_stats = true;
      cpu_temp = true;
      cpu_mhz = true;
      cpu_load_change = true;
      gpu_stats = true;
      gpu_temp = true;
      gpu_core_clock = true;
      gpu_power = true;
      vram = true;
      ram = true;
      swap = true;
      throttling_status = true;
      position = "top-right";
      toggle_hud = "Shift_R+F12";
    };
  };
}
