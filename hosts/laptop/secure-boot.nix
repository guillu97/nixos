{ lib, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.sbctl ];

  # Lanzaboote remplace le module systemd-boot après la première installation.
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
  };
}
