{
  description = "unix on Apple Silicon and x86_64 NixOS";
  inputs = {
    bubblewrap-src = {
      url = "github:containers/bubblewrap/v0.13.1";
      flake = false;
    };
    drummemory = {
      url = "github:unixteletype/drummemory/bc834d1f57d29c2323427e6182257c88dd6a68d3";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    unixteletype = {
      url = "github:unixteletype/unixteletype/404e78803b01f0f4e07f60d173df951bcce12007";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    disk-explorer = {
      url = "github:unixteletype/disk-explorer/20f6bf2cd309386447385cc9aca799d34bdcfac9";
      inputs.home-manager.follows = "home-manager";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    musnix.url = "github:musnix/musnix";
    musnix.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };   # github.com/aaronchall helped with style. PS: Don't over sell it./
  };
  outputs = inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "aarch64-darwin" "x86_64-linux" ];
      flake.templates.app = { path = ./templates/app; description = "Nix application for native CI"; };
      imports = [ ./parts/darwin.nix ./parts/nixos.nix ./parts/dev.nix ./parts/ai.nix ];
    };
}
