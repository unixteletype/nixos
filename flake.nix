{
  description = "unix on Apple Silicon and x86_64 NixOS";
  inputs = {
    bubblewrap-src = {
      url = "github:containers/bubblewrap/v0.13.1";
      flake = false;
    };
    drummemory = {
      url = "github:unixteletype/drummemory/af5a222522f2b51ebc74437884b356b324d0f8d2";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    unixteletype = {
      url = "github:unixteletype/unixteletype/97ee3468d31e74726fb19d7e7065c6358d1cc37a";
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
