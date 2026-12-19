{
  description = "PC fixe de Guillaume (neyqoh-pc) : NixOS + Hyprland + NVIDIA RTX 5060, thème forêt des saisons";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Binaire signé Grok Build, suivi du canal stable. Pris en paquet direct, sans overlay.
    grok-build-nix = {
      url = "github:AodhanHayter/grok-build-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Grok Bot : .deb officiel (x86_64), pas encore dans nixpkgs. Canal stable, paquet direct.
    grok-bot = {
      url = "github:jordangarrison/grok-bot-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    #chat gpt desktop
    chatgpt-desktop.url = "github:B-Shinchan/chatgpt-desktop-nixos";
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, stylix, grok-build-nix, grok-bot, chatgpt-desktop, lanzaboote, ... }:
  let
    aiApplications = { pkgs, ... }: {
      environment.systemPackages = [
        chatgpt-desktop.packages.x86_64-linux.default
        grok-build-nix.packages.${pkgs.stdenv.hostPlatform.system}.grok
        (pkgs.callPackage ./pkgs/grok-bot.nix {
          grok-bot = grok-bot.packages.${pkgs.stdenv.hostPlatform.system}.grok-bot;
        })
      ];
    };

    laptopModules = [
      ./hosts/laptop/hardware-configuration.nix
      ./hosts/laptop/configuration.nix
      ./hosts/laptop/jeux.nix
      (import ./common/desktop.nix { inherit home-manager stylix; })
      ./common/logiciels.nix
      ./common/tailscale.nix
      ./common/reboot-windows-systemd.nix
      aiApplications
    ];
  in {
    nixosConfigurations.neyqoh-pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/neyqoh-pc/hardware-configuration.nix
        ./hosts/neyqoh-pc/configuration.nix
        ./hosts/neyqoh-pc/disques.nix
        (import ./common/desktop.nix { inherit home-manager stylix; })
        ./common/logiciels.nix
        ./common/tailscale.nix
        aiApplications
        {
          nixpkgs.config.allowUnfree = true;

          services.gnome.gnome-keyring.enable = true;
          security.pam.services.login.enableGnomeKeyring = true;
        }
      ];
    };

    # Première installation, avec systemd-boot et Secure Boot temporairement désactivé.
    nixosConfigurations.neyqoh-laptop-bootstrap = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = laptopModules;
    };

    # Profil final : activer après le premier démarrage et la création des clés sbctl.
    nixosConfigurations.neyqoh-laptop = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = laptopModules ++ [
        lanzaboote.nixosModules.lanzaboote
        ./hosts/laptop/secure-boot.nix
      ];
    };
  };
}
