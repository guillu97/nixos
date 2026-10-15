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
  };

  outputs = { nixpkgs, home-manager, stylix, ... }: {
    nixosConfigurations.neyqoh-pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./hosts/neyqoh-pc/hardware-configuration.nix
        ./hosts/neyqoh-pc/configuration.nix
        ./hosts/neyqoh-pc/disques.nix
        home-manager.nixosModules.home-manager
        stylix.nixosModules.stylix
        ./theme
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "sauvegarde";
          home-manager.users.neyqoh = import ./home;
        }
      ];
    };
  };
}
