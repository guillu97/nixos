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
  };

  outputs = { nixpkgs, home-manager, stylix, grok-build-nix, grok-bot, chatgpt-desktop, ... }: {
    nixosConfigurations.neyqoh-pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/neyqoh-pc/hardware-configuration.nix
        ./hosts/neyqoh-pc/configuration.nix
        ./hosts/neyqoh-pc/disques.nix
        (import ./common/desktop.nix { inherit home-manager stylix; })
        ({ pkgs, ... }: {
          environment.systemPackages = [
            grok-build-nix.packages.${pkgs.stdenv.hostPlatform.system}.grok
            (pkgs.callPackage ./pkgs/grok-bot.nix {
              grok-bot = grok-bot.packages.${pkgs.stdenv.hostPlatform.system}.grok-bot;
            })
          ];
        })
        {
          nixpkgs.config.allowUnfree = true;

          environment.systemPackages = [
            chatgpt-desktop.packages.x86_64-linux.default
          ];

          services.gnome.gnome-keyring.enable = true;
          security.pam.services.login.enableGnomeKeyring = true;
        }
      ];
    };
  };
}
