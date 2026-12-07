{ config, lib, pkgs, ... }:

let
  # Binaire statique : le ramfs d'arrêt n'a pas le linker du système.
  # Il lit le port PM1a et le type de sommeil S5 dans les tables ACPI, puis
  # écrit SLP_EN. Ça coupe le courant sans appeler nv_pci_shutdown.
  acpi-s5 = pkgs.pkgsStatic.stdenv.mkDerivation {
    name = "acpi-s5";
    src = pkgs.writeText "acpi-s5.c" ''
      #include <stdint.h>
      #include <stdio.h>
      #include <stdlib.h>
      #include <string.h>
      #include <unistd.h>
      #include <sys/syscall.h>

      static int xiopl(int level) { return syscall(172, level); }
      static unsigned short inw(unsigned short port) {
        unsigned short v;
        __asm__ volatile("inw %1, %0" : "=a"(v) : "Nd"(port));
        return v;
      }
      static void outw(unsigned short v, unsigned short port) {
        __asm__ volatile("outw %0, %1" :: "a"(v), "Nd"(port));
      }
      static unsigned char *load(const char *path, size_t *n) {
        FILE *f = fopen(path, "rb");
        long sz;
        unsigned char *b;
        if (!f) return NULL;
        if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
        sz = ftell(f);
        if (sz < 16) { fclose(f); return NULL; }
        rewind(f);
        b = malloc((size_t)sz);
        if (!b || fread(b, 1, (size_t)sz, f) != (size_t)sz) { free(b); fclose(f); return NULL; }
        fclose(f);
        *n = (size_t)sz;
        return b;
      }
      static int slp_typa(const unsigned char *b, size_t n) {
        static const unsigned char pat[] = {0x08, 0x5f, 0x53, 0x35, 0x5f};
        static const unsigned char root[] = {0x08, 0x5c, 0x5f, 0x53, 0x35, 0x5f};
        size_t i;
        for (i = 0; i + 20 < n; i++) {
          int hit = 0;
          if (memcmp(b + i, pat, 5) == 0) hit = 5;
          else if (memcmp(b + i, root, 6) == 0) hit = 6;
          if (!hit) continue;
          for (size_t j = i + hit; j + 1 < n && j < i + hit + 24; j++) {
            if (b[j] == 0x0a && b[j + 1] <= 7) return b[j + 1];
          }
        }
        return -1;
      }
      int main(void) {
        size_t fn = 0, dn = 0;
        unsigned char *f = load("/sys/firmware/acpi/tables/FACP", &fn);
        unsigned char *d = load("/sys/firmware/acpi/tables/DSDT", &dn);
        uint32_t pm1a, pm1b;
        int typ;
        unsigned short cur, val;
        if (!f || fn < 72 || !d) { fprintf(stderr, "acpi-s5: tables\n"); return 1; }
        pm1a = *(uint32_t *)(f + 64);
        pm1b = *(uint32_t *)(f + 68);
        typ = slp_typa(d, dn);
        if (pm1a == 0 || pm1a > 0xffff || typ < 0) {
          fprintf(stderr, "acpi-s5: pm1a=%u typ=%d\n", pm1a, typ);
          return 1;
        }
        if (xiopl(3) != 0) { perror("iopl"); return 1; }
        sync();
        cur = inw((unsigned short)pm1a);
        val = (unsigned short)((cur & (unsigned short)~0x3c00) | ((typ & 7) << 10) | (1 << 13));
        outw(val, (unsigned short)pm1a);
        if (pm1b && pm1b <= 0xffff) outw(val, (unsigned short)pm1b);
        sleep(5);
        return 1;
      }
    '';
    dontUnpack = true;
    installPhase = ''
      mkdir -p $out/bin
      $CC -static -Os -o $out/bin/acpi-s5 $src
    '';
  };
  # Même idée pour le reboot : le pilote bloque dans nv_pci_shutdown.
  # Reset via le contrôleur clavier (0x64), puis CF9 en secours.
  hw-reboot = pkgs.pkgsStatic.stdenv.mkDerivation {
    name = "hw-reboot";
    src = pkgs.writeText "hw-reboot.c" ''
      #include <stdio.h>
      #include <unistd.h>
      #include <sys/syscall.h>

      static int xiopl(int level) { return syscall(172, level); }
      static void outb(unsigned char v, unsigned short port) {
        __asm__ volatile("outb %0, %1" :: "a"(v), "Nd"(port));
      }
      int main(void) {
        if (xiopl(3) != 0) { perror("iopl"); return 1; }
        sync();
        outb(0xfe, 0x64);
        usleep(100000);
        outb(0x06, 0xcf9);
        usleep(100000);
        outb(0x0e, 0xcf9);
        sleep(5);
        fprintf(stderr, "hw-reboot: reset failed\n");
        return 1;
      }
    '';
    dontUnpack = true;
    installPhase = ''
      mkdir -p $out/bin
      $CC -static -Os -o $out/bin/hw-reboot $src
    '';
  };
  # acpi-s5 n'appelle pas e1000_shutdown : le PHY de l'I218-V ne filtre pas
  # le magic packet. Ce module appelle le shutdown du pilote déjà chargé,
  # puis active PME. Chargé seulement au moment de l'extinction.
  kernel = pkgs.linuxPackages_latest.kernel;
  e1000e-wol-arm = pkgs.stdenv.mkDerivation {
    pname = "e1000e-wol-arm";
    version = "1";
    nativeBuildInputs = kernel.moduleBuildDependencies;
    hardeningDisable = [ "pic" "format" "fortify" "stackprotector" ];
    dontStrip = true;
    dontUnpack = true;
    src = pkgs.writeText "e1000e-wol-arm.c" ''
      #include <linux/module.h>
      #include <linux/pci.h>

      static int arm = 1;
      module_param(arm, int, 0444);
      MODULE_PARM_DESC(arm, "Call e1000e shutdown and enable PME (default 1)");

      MODULE_LICENSE("GPL");
      MODULE_DESCRIPTION("Arm I218-V Wake-on-LAN before the ACPI S5 bypass");

      static int __init e1000e_wol_arm_init(void)
      {
        struct pci_dev *pdev;
        int ret;

        pdev = pci_get_device(PCI_VENDOR_ID_INTEL, 0x15a1, NULL);
        if (!pdev) {
          pr_err("e1000e-wol-arm: I218-V absent\n");
          return 0;
        }
        if (!arm) {
          pr_info("e1000e-wol-arm: %s driver=%s (arm=0)\n",
                  pci_name(pdev),
                  pdev->driver ? pdev->driver->name : "none");
          pci_dev_put(pdev);
          return 0;
        }
        if (!pdev->driver || !pdev->driver->shutdown) {
          pr_err("e1000e-wol-arm: %s sans shutdown\n", pci_name(pdev));
          pci_dev_put(pdev);
          return 0;
        }
        pr_info("e1000e-wol-arm: shutdown %s\n", pci_name(pdev));
        pdev->driver->shutdown(pdev);
        ret = pci_enable_wake(pdev, PCI_D3cold, true);
        if (ret)
          pr_err("e1000e-wol-arm: pci_enable_wake %d\n", ret);
        else
          pr_info("e1000e-wol-arm: PME arme\n");
        pci_dev_put(pdev);
        return 0;
      }
      module_init(e1000e_wol_arm_init);

      static void __exit e1000e_wol_arm_exit(void) {}
      module_exit(e1000e_wol_arm_exit);
    '';
    buildPhase = ''
      cp "$src" e1000e-wol-arm.c
      printf '%s\n' 'obj-m += e1000e-wol-arm.o' > Makefile
      make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build M="$PWD" modules
    '';
    installPhase = ''
      mkdir -p "$out"
      cp e1000e-wol-arm.ko "$out/e1000e-wol-arm.ko"
    '';
  };
  wol-arm-load = pkgs.pkgsStatic.stdenv.mkDerivation {
    name = "wol-arm-load";
    src = pkgs.writeText "wol-arm-load.c" ''
      #include <errno.h>
      #include <fcntl.h>
      #include <stdio.h>
      #include <unistd.h>
      #include <sys/syscall.h>

      int main(int argc, char **argv) {
        int fd;
        if (argc != 2) {
          fprintf(stderr, "usage: wol-arm-load module.ko\n");
          return 2;
        }
        fd = open(argv[1], O_RDONLY);
        if (fd < 0) { perror("open"); return 1; }
        if (syscall(313, fd, "", 0) != 0) { perror("finit_module"); return 1; }
        return 0;
      }
    '';
    dontUnpack = true;
    installPhase = ''
      mkdir -p $out/bin
      $CC -static -Os -o $out/bin/wol-arm-load $src
    '';
  };
  # pkexec lit l'écran X11 dans logind. Hyprland laisse ce champ vide,
  # donc GParted root démarre avec DISPLAY vide. On force :0 après xhost.
  gparted-root = pkgs.writeShellScript "gparted-root" ''
    export DISPLAY=:0
    export GDK_BACKEND=x11
    unset WAYLAND_DISPLAY
    exec ${pkgs.gparted}/bin/gparted "$@"
  '';
  gparted-bin = pkgs.writeShellScriptBin "gparted" ''
    XHOST=${pkgs.xhost}/bin/xhost
    granted=no
    if "$XHOST" >/dev/null 2>&1; then
      if ! "$XHOST" | grep -qi 'SI:localuser:root$'; then
        "$XHOST" +SI:localuser:root
        granted=yes
      fi
    fi
    # Le binaire du store n'est pas setuid : seul le wrapper NixOS l'est.
    /run/wrappers/bin/pkexec ${gparted-root} "$@"
    status=$?
    if [ "$granted" = yes ]; then
      "$XHOST" -SI:localuser:root
    fi
    exit $status
  '';
  gparted-ecran = pkgs.runCommand "gparted-ecran" { } ''
    mkdir -p $out/bin $out/share/applications $out/share/polkit-1/actions
    ln -s ${pkgs.gparted}/share/icons $out/share/icons
    ln -s ${gparted-bin}/bin/gparted $out/bin/gparted
    sed 's|^Exec=.*|Exec=${gparted-bin}/bin/gparted %f|' \
      ${pkgs.gparted}/share/applications/gparted.desktop \
      > $out/share/applications/gparted.desktop
    cat > $out/share/polkit-1/actions/org.local.gparted-ecran.policy << EOF
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN" "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="org.local.gparted-ecran">
        <description>Lancer GParted</description>
        <message>Le mot de passe est demandé pour modifier les partitions</message>
        <defaults>
          <allow_any>auth_admin</allow_any>
          <allow_inactive>auth_admin</allow_inactive>
          <allow_active>auth_admin</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">${gparted-root}</annotate>
        <annotate key="org.freedesktop.policykit.exec.allow_gui">false</annotate>
      </action>
    </policyconfig>
    EOF
  '';
  # Quatre volets du logo Windows 10, en bleu #00A4EF.
  windows-logo = pkgs.runCommand "windows-10-logo.png" {
    nativeBuildInputs = [ pkgs.librsvg ];
  } ''
    rsvg-convert -w 256 -h 256 -o "$out" ${pkgs.writeText "windows-10.svg" ''
      <svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="-20 -16 128 120">
        <path fill="#00A4EF" d="M0 12.402l35.687-4.86.016 34.423-35.67.203zm35.67 33.529l.028 34.453L.028 75.48.026 45.7zm4.326-39.025L87.314 0v41.527l-47.318.376zm47.329 39.349l-.011 41.34-47.318-6.678-.066-34.739z"/>
      </svg>
    ''}
  '';
  # Écrit « Windows » pour un seul démarrage, puis vérifie que ce choix
  # est dans le bloc btrfs (pas dans le fichier, que GRUB ne peut pas effacer).
  reboot-windows-root = pkgs.writeShellScript "reboot-windows-root" ''
    set -eu
    editenv=${pkgs.grub2}/bin/grub-editenv
    envfile=/boot/grub/grubenv
    ${pkgs.grub2}/sbin/grub-reboot Windows
    if ${pkgs.gnugrep}/bin/grep -a -q '^next_entry=' "$envfile"; then
      "$editenv" "$envfile" unset next_entry
      echo "Redémarrage annulé : le choix Windows est resté dans le fichier GRUB." >&2
      exit 1
    fi
    if ! "$editenv" "$envfile" list | ${pkgs.gnugrep}/bin/grep -qx 'next_entry=Windows'; then
      echo "Redémarrage annulé : GRUB n'a pas enregistré l'entrée Windows." >&2
      exit 1
    fi
    exec ${pkgs.systemd}/bin/systemctl reboot
  '';
  reboot-windows-bin = pkgs.writeShellScriptBin "reboot-windows" ''
    set -eu
    err=$(/run/wrappers/bin/pkexec ${reboot-windows-root} 2>&1) || {
      ${pkgs.libnotify}/bin/notify-send -a "Reboot sur Windows 10" "Reboot sur Windows 10" "$err" || true
      printf '%s\n' "$err" >&2
      exit 1
    }
  '';
  reboot-windows = pkgs.runCommand "reboot-windows" { } ''
    mkdir -p $out/bin $out/share/applications \
      $out/share/icons/hicolor/256x256/apps \
      $out/share/polkit-1/actions
    ln -s ${reboot-windows-bin}/bin/reboot-windows $out/bin/reboot-windows
    cp ${windows-logo} $out/share/icons/hicolor/256x256/apps/reboot-windows.png
    cat > $out/share/applications/reboot-windows.desktop << EOF
    [Desktop Entry]
    Type=Application
    Name=Reboot sur Windows 10
    Comment=Redémarre une fois sur Windows 10. Le démarrage suivant revient sur NixOS.
    Exec=${reboot-windows-bin}/bin/reboot-windows
    Icon=${windows-logo}
    Terminal=false
    Categories=System;
    Keywords=Windows;reboot;
    StartupNotify=false
    EOF
    cat > $out/share/polkit-1/actions/org.local.reboot-windows.policy << EOF
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN" "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="org.local.reboot-windows">
        <description>Redémarrer sur Windows 10</description>
        <message>Redémarrer une fois sur Windows 10</message>
        <defaults>
          <allow_any>no</allow_any>
          <allow_inactive>no</allow_inactive>
          <allow_active>yes</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">${reboot-windows-root}</annotate>
        <annotate key="org.freedesktop.policykit.exec.allow_gui">false</annotate>
      </action>
    </policyconfig>
    EOF
  '';
in
{
  # ---------- Démarrage ----------
  # Le PC démarre en BIOS legacy (pas d'UEFI) : GRUB sur le SSD Samsung (chemin stable, pas /dev/sdX).
  # NixOS est la première entrée, donc le choix par défaut.
  # Windows est sur le Kingston. bootmgr est sur la partition SETUP
  # (4E94C5C82EB36740), le système et League of Legends sur WIN-SSD.
  # « Windows » charge ce bootmgr. « Windows Setup » relance le WinPE
  # (sources/boot.wim) avec le BCD d'origine de l'ISO, sans toucher au
  # BCD qui démarre Windows. drivemap fait du Kingston le disque BIOS 0x80,
  # sinon l'installeur prend le Samsung pour disque d'amorçage.
  boot.loader.timeout = 10;
  boot.loader.grub = {
    enable = true;
    device = "/dev/disk/by-id/ata-Samsung_SSD_850_EVO_250GB_S3R0NF0JB03798Y";
    fsIdentifier = "provided"; # requis pour les sous-volumes btrfs
    configurationLimit = 10;
    extraFiles = {
      "wimboot" = "${pkgs.wimboot}/share/wimboot/wimboot.x86_64.efi";
      "windows-setup.bcd" = ./windows-setup.bcd;
    };
    extraEntries = ''
      menuentry "Windows" --class windows {
        insmod part_msdos
        insmod ntfs
        insmod ntldr
        search --no-floppy --fs-uuid --set=root 4E94C5C82EB36740
        ntldr /bootmgr
      }

      menuentry "Windows Setup" --class windows {
        insmod part_msdos
        insmod btrfs
        insmod ntfs
        insmod regexp
        insmod drivemap
        insmod linux
        search --no-floppy --fs-uuid --set=setup 4E94C5C82EB36740
        search --no-floppy --fs-uuid --set=root 1527cf97-a994-48fd-8322-d7e371b8b197
        linux16 /boot/wimboot
        initrd16 newc:bootmgr:($setup)/bootmgr newc:bcd:/boot/windows-setup.bcd newc:boot.sdi:($setup)/boot/boot.sdi newc:boot.wim:($setup)/sources/boot.wim
        set setupdisk=hd0
        regexp --set=1:setupdisk '^(hd[0-9]+),' $setup
        if [ $setupdisk != hd0 ]; then
          drivemap -s (hd0) ($setupdisk)
        fi
        boot
      }
    '';
    # NixOS ne lit que le fichier grubenv. Sur ce btrfs, grub-reboot écrit
    # next_entry dans le bloc réservé (env_block=512+1, sur la partition
    # UUID 1527cf97-a994-48fd-8322-d7e371b8b197). On le charge et on l'efface
    # là, sinon Windows resterait le défaut. Le délai tombe à 1 s pour ce boot.
    extraConfig = ''
      insmod part_msdos
      insmod btrfs
      insmod regexp
      search --no-floppy --fs-uuid --set=nixdisk 1527cf97-a994-48fd-8322-d7e371b8b197
      if [ "''${env_block}" ]; then
        if regexp '^[0-9]' "''${env_block}"; then
          set env_block="(''${nixdisk})''${env_block}"
        fi
        load_env -f "''${env_block}"
      fi
      if [ "''${next_entry}" ]; then
        set default="''${next_entry}"
        set next_entry=
        save_env -f "''${env_block}" next_entry
        set timeout=1
      fi
    '';
    # Secours : si l'installeur Windows écrase le MBR du Samsung, le menu
    # de boot du BIOS (F8) sur Disque Jeux relance encore GRUB / NixOS.
    # Le premier secteur de partition est à 264192, la zone d'embedding est libre.
    extraInstallCommands = ''
      ${pkgs.grub2}/sbin/grub-install --target=i386-pc --recheck --boot-directory=/boot \
        /dev/disk/by-id/ata-WDC_WD10EZEX-00BN5A0_WD-WCC3F1RTJ09T
    '';
  };
  # Noyau récent : pilote Wi-Fi RTL8851BU (TP-Link TX10UB) inclus à partir de 6.17
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # ---------- Réseau ----------
  networking.hostName = "neyqoh-pc";
  networking.networkmanager.enable = true;
  services.tailscale.enable = true;
  # Opérateur : l'icône de la barre (tailscale systray) peut connecter/déconnecter sans sudo.
  services.tailscale.extraSetFlags = [ "--operator=neyqoh" ];
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
  # Suivi du visage iPhone (Waidayo / VMC) vers VSeeFace : 39539 = réception VMC
  # de VSeeFace, 39540 = port par défaut de Waidayo ; 49983 = iFacialMocap.
  networking.firewall.allowedUDPPorts = [ 39539 39540 49983 ];
  # Câble (eno1) et clé Wi-Fi sur le même réseau : sans ça, la clé répond aussi
  # à l'ARP de l'IP du câble et la box route le flux iPhone par le Wi-Fi USB
  # (moitié moins de paquets, trous de 0,8 s).
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.arp_ignore" = 1;
    "net.ipv4.conf.all.arp_announce" = 2;
  };

  # Partage Windows du dossier du jeu, en lecture seule.
  # Écoute sur le câble (eno1). Le pare-feu n'accepte ces ports qu'en IPv4
  # depuis 192.168.1.0/24 : pas le Wi-Fi USB, pas Tailscale, pas l'IPv6 Free.
  # Identifiant Windows : neyqoh. Le mot de passe Samba est distinct du mot de passe Linux.
  services.samba = {
    enable = true;
    openFirewall = false;
    winbindd.enable = false;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "neyqoh-pc";
        "netbios name" = "NEYQOH-PC";
        "server min protocol" = "SMB2";
        "bind interfaces only" = "yes";
        "interfaces" = "lo eno1";
        "hosts allow" = "192.168.1. 127.0.0.1";
        "hosts deny" = "0.0.0.0/0 ::/0";
        "map to guest" = "Never";
        "load printers" = "no";
        "printing" = "bsd";
        "printcap name" = "/dev/null";
        "disable spoolss" = "yes";
      };
      RSDragonwilds = {
        path = "/mnt/jeux/RSDragonwilds";
        comment = "RuneScape Dragonwilds";
        browseable = "yes";
        "read only" = "yes";
        "guest ok" = "no";
        "valid users" = "neyqoh";
      };
    };
  };
  # Le PC apparaît dans le voisinage réseau de Windows (câble uniquement).
  services.samba-wsdd = {
    enable = true;
    openFirewall = false;
    interface = "eno1";
    workgroup = "WORKGROUP";
    hostname = "NEYQOH-PC";
    extraOptions = [ "--shortlog" "--ipv4only" ];
  };
  networking.firewall.extraCommands = ''
    # SMB et découverte Windows : IPv4 du réseau local seulement.
    iptables -A nixos-fw -p tcp -s 192.168.1.0/24 --dport 445 -j nixos-fw-accept
    iptables -A nixos-fw -p tcp -s 192.168.1.0/24 --dport 139 -j nixos-fw-accept
    iptables -A nixos-fw -p tcp -s 192.168.1.0/24 --dport 5357 -j nixos-fw-accept
    iptables -A nixos-fw -p udp -s 192.168.1.0/24 --dport 137 -j nixos-fw-accept
    iptables -A nixos-fw -p udp -s 192.168.1.0/24 --dport 138 -j nixos-fw-accept
    iptables -A nixos-fw -p udp -s 192.168.1.0/24 --dport 3702 -j nixos-fw-accept
    # T3 Code : le téléphone sur le Wi-Fi de la maison se connecte au serveur local.
    iptables -A nixos-fw -p tcp -s 192.168.1.0/24 --dport 3773 -j nixos-fw-accept
  '';

  # Wake-on-LAN (Intel I218-V, MAC AC:9E:17:83:4C:CA) : magic packet, à chaque apparition de l'interface
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", NAME=="eno1", RUN+="${pkgs.ethtool}/bin/ethtool -s eno1 wol g"
    # Écran débranché en cours de route : réessayer l'écran virtuel
    ACTION=="change", SUBSYSTEM=="drm", TAG+="systemd", ENV{SYSTEMD_WANTS}="ecran-virtuel.service"
  '';

  # ---------- Région ----------
  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "fr_FR.UTF-8";
  console.keyMap = "fr";
  # Verr Num allumé avant l'écran de connexion et sur les consoles.
  # Hyprland le reprend ensuite (numlock_by_default dans home/bureau/hyprland.nix).
  systemd.services.verr-num = {
    description = "Activer Verr Num";
    wantedBy = [ "multi-user.target" ];
    before = [ "display-manager.service" "getty.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = pkgs.writeShellScript "verr-num" ''
        for tty in /dev/tty{1..6}; do
          ${pkgs.kbd}/bin/setleds -D +num < "$tty" || true
        done
      '';
    };
  };
  services.xserver.xkb.layout = "fr,us";
  services.xserver.xkb.options = "grp:win_space_toggle";

  # ---------- Bureau : Hyprland (configuré dans home/bureau) + KDE Plasma en secours ----------
  # Secret Service (Nexus / compte Microsoft). greetd déverrouille le trousseau
  # avec le mot de passe de connexion ; la prise en compte demande une reconnexion.
  services.gnome.gnome-keyring.enable = true;
  programs.hyprland.enable = true;
  programs.hyprland.xwayland.enable = true;
  services.desktopManager.plasma6.enable = true; # session de secours, à choisir sur l'écran de connexion
  # Écran de connexion : Noctalia Greeter (greetd). Il reprend le fond et les couleurs de Noctalia,
  # donc la saison, à chaque changement (shell.greeter_sync.auto_sync dans home/bureau/shell.nix).
  services.displayManager.noctalia-greeter = {
    enable = true;
    passwordlessSyncUsers = [ "neyqoh" ]; # synchro de l'apparence sans mot de passe (rien d'autre)
    cursorTheme = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Ice"; };
    settings.keyboard.layout = "fr";
  };
  services.displayManager.defaultSession = "hyprland";
  # Sans écran physique, l'écran virtuel pose /run/ecran-virtuel avant greetd.
  # La session s'ouvre alors toute seule (Sunshine démarre avec elle).
  # Avec l'écran branché, ce script se termine et le greeter Noctalia s'affiche.
  services.greetd.settings.initial_session = {
    user = "neyqoh";
    command = pkgs.writeShellScript "session-si-ecran-virtuel" ''
      if [ -f /run/ecran-virtuel ]; then
        exec ${config.programs.hyprland.package}/bin/start-hyprland
      fi
      exit 0
    '';
  };
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1"; # applis Electron/Chromium en Wayland natif
    LIBVA_DRIVER_NAME = "nvidia";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };
  xdg.portal.enable = true;
  services.gvfs.enable = true; # Fichiers (Nautilus) : volumes de disques.nix dans la barre latérale
  security.polkit.enable = true;
  # sudo sans mot de passe pour neyqoh : les IA (Claude Code, Grok) lancent rebuilds et commandes root seules.
  # Contrepartie : tout programme lancé par neyqoh peut devenir root.
  security.sudo.extraRules = [
    {
      users = [ "neyqoh" ];
      commands = [ { command = "ALL"; options = [ "NOPASSWD" ]; } ];
    }
  ];
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;
  hardware.bluetooth.enable = true;

  # ---------- NVIDIA RTX 5060 (Blackwell : pilote « open » obligatoire) ----------
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.nvidia = {
    open = true;
    modesetting.enable = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  # nv_pci_shutdown bloque, et retirer la carte du bus appelle le même code.
  # Les disques sont déjà synchronisés. Extinction : armer le Wake-on-LAN de
  # eno1 (le pilote e1000e le fait dans son shutdown), puis S5 via ACPI.
  # Redémarrage : reset matériel (KBC / CF9). Binaires dans le ramfs d'arrêt.
  systemd.shutdownRamfs.storePaths = [
    "${acpi-s5}/bin/acpi-s5"
    "${hw-reboot}/bin/hw-reboot"
    "${wol-arm-load}/bin/wol-arm-load"
    "${e1000e-wol-arm}/e1000e-wol-arm.ko"
    "${pkgs.coreutils}/bin/sleep"
  ];
  systemd.shutdownRamfs.contents."/etc/systemd/system-shutdown/nvidia-poweroff".source =
    pkgs.writeShellScript "nvidia-poweroff" ''
      case "$1" in
        poweroff|halt)
          # Si l'armement reste bloqué dans le noyau, on coupe quand même.
          ${wol-arm-load}/bin/wol-arm-load ${e1000e-wol-arm}/e1000e-wol-arm.ko &
          pid=$!
          i=0
          while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 100 ]; do
            i=$((i + 1))
            ${pkgs.coreutils}/bin/sleep 0.2
          done
          if kill -0 "$pid" 2>/dev/null; then
            echo "wol-arm: toujours en cours, extinction quand meme" > /dev/kmsg || true
          else
            wait "$pid" || echo "wol-arm: echec" > /dev/kmsg || true
          fi
          exec ${acpi-s5}/bin/acpi-s5
          ;;
        reboot) exec ${hw-reboot}/bin/hw-reboot ;;
      esac
    '';

  # ---------- Utilisateur ----------
  users.users.neyqoh = {
    isNormalUser = true;
    description = "Guillaume";
    extraGroups = [ "wheel" "networkmanager" "video" "input" "lp" "scanner" "docker" ];
  };
  # ---------- Nix ----------
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  # Claude Code, Steam, Discord, VS Code, REAPER, Spotify, Chrome, ngrok… sont propriétaires
  nixpkgs.config.allowUnfree = true;

  # Exécuter les binaires génériques (outils téléchargés, AppImage…)
  programs.nix-ld.enable = true;
  services.flatpak.enable = true;
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  # ---------- Jeux ----------
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    gamescopeSession.enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };
  programs.gamemode.enable = true;

  # Streaming : Sunshine (serveur). Sans écran branché, ecran-virtuel (plus bas)
  # présente la prise HDMI comme connectée pour que la capture KMS ait une image.
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true; # capture KMS
    openFirewall = true;
    # Réglages repris de Windows (sans adapter_name). Gérés ici : l'interface web ne peut plus les changer.
    settings = {
      encoder = "nvenc";
      locale = "fr";
      min_threads = 4;
      nvenc_h264_cavlc = "enabled";
      nvenc_preset = 1;
    };
    applications.apps = [
      { name = "Desktop"; image-path = "desktop.png"; }
      {
        name = "Steam Big Picture";
        image-path = "steam.png";
        detached = [ "setsid steam steam://open/bigpicture" ];
        prep-cmd = [ { do = ""; undo = "setsid steam steam://close/bigpicture"; } ];
      }
    ];
  };

  # Aucune sortie DRM connectée : réinjecter l'EDID du Samsung sur HDMI-A-1 et
  # forcer la prise. Sunshine capture alors cet écran, et Moonlight peut s'y connecter.
  systemd.services.ecran-virtuel = {
    description = "Écran virtuel quand aucun écran n'est branché";
    wantedBy = [ "display-manager.service" ];
    before = [ "display-manager.service" ];
    after = [ "systemd-udevd.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "ecran-virtuel" ''
        set -u
        flag=/run/ecran-virtuel
        edid=${./edid-s27d390.bin}
        for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
          if ls /sys/class/drm/card*-HDMI-A-1/status >/dev/null 2>&1; then
            break
          fi
          sleep 1
        done
        for st in /sys/class/drm/card*-*/status; do
          [ -e "$st" ] || continue
          if [ "$(cat "$st")" = connected ]; then
            echo "Un écran est branché ($st)"
            exit 0
          fi
        done
        if [ ! -d /sys/kernel/debug/dri ]; then
          mount -t debugfs none /sys/kernel/debug || true
        fi
        force=""
        for d in /sys/kernel/debug/dri/*/HDMI-A-1 /sys/kernel/debug/dri/*/DP-1; do
          if [ -e "$d/edid_override" ] && [ -e "$d/force" ]; then
            force=$d
            break
          fi
        done
        if [ -z "$force" ]; then
          echo "Pas de prise à forcer dans debugfs ; Hyprland créera une sortie headless" >&2
          touch "$flag"
          exit 0
        fi
        cat "$edid" > "$force/edid_override"
        echo on > "$force/force"
        echo "Écran virtuel sur $force"
        touch "$flag"
      '';
    };
  };

  # ---------- Services ----------
  # Ollama (IA locale) retiré : la compilation CUDA est très longue. À remettre plus tard :
  # services.ollama = { enable = true; package = pkgs.ollama-cuda; };
  virtualisation.docker.enable = true;
  hardware.nvidia-container-toolkit.enable = true;
  services.printing = {
    enable = true;
    drivers = [ pkgs.hplip ];
  };
  hardware.logitech.wireless.enable = true; # Solaar (récepteurs Bolt/Unifying)
  programs.kdeconnect.enable = true;
  hardware.ledger.enable = true; # règles udev pour Ledger Live
  services.openssh.enable = false;

  # ---------- Paquets système ----------
  environment.systemPackages = with pkgs; [
    # Le greeter lit les sessions dans XDG_DATA_DIRS : y exposer toutes les sessions (Plasma de secours, Steam…)
    config.services.displayManager.sessionData.desktops
    # Session « Hyprland (uwsm-managed) » masquée : UWSM n'est pas utilisé (la session classique suffit)
    (lib.hiPrio (writeTextDir "share/wayland-sessions/hyprland-uwsm.desktop" "[Desktop Entry]\nName=Hyprland (uwsm-managed)\nType=Application\nExec=false\nHidden=true\nNoDisplay=true\n"))
    git
    vim
    curl
    wget
    pciutils
    usbutils
    ethtool
    ntfs3g
    nvtopPackages.nvidia
    gparted-ecran
    reboot-windows
  ];

  # Bureau : réglages propres à cette machine (le reste du bureau est commun, voir home/ et theme/)
  home-manager.users.neyqoh.bureau.ville = "Fontenay-aux-Roses, France";

  # Ne jamais changer après l'installation : version de NixOS de la première installation
  system.stateVersion = "26.05";
}
