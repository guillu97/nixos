# Tailscale : commun à toutes les machines NixOS du dépôt.
# La commande `tailscale` et l'icône de la barre (services.tailscale-systray)
# sont déjà communes via home/default.nix ; sans ce module le démon manque et
# la barre tourne dans le vide (« dial unix /var/run/tailscale/tailscaled.sock »).
{ ... }:

{
  services.tailscale.enable = true;
  # Opérateur : l'icône de la barre peut connecter/déconnecter sans sudo.
  services.tailscale.extraSetFlags = [ "--operator=neyqoh" ];
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
}
