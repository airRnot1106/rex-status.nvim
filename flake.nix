{
  description = "Relay Rex program status (OSC 7501) from Neovim terminals";

  inputs = {
    flake-utils.url = "github:numtide/flake-utils";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      flake-utils,
      git-hooks,
      nixpkgs,
      treefmt-nix,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        formatter = treefmt-nix.lib.mkWrapper pkgs {
          projectRootFile = "flake.nix";
          programs = {
            nixfmt.enable = true;
            oxfmt = {
              enable = true;
              includes = [
                "*.md"
                "*.toml"
                "*.yaml"
              ];
            };
            stylua.enable = true;
          };
        };

        hooks = git-hooks.lib.${system}.run {
          src = ./.;
          hooks = {
            gitleaks.enable = true;
            selene.enable = true;
            treefmt = {
              enable = true;
              package = formatter;
            };
          };
        };
      in
      {
        inherit formatter;

        checks = {
          pre-commit = hooks;
        };

        devShells.default = pkgs.mkShellNoCC {
          inherit (hooks) shellHook;
          packages = hooks.enabledPackages;
        };
      }
    );
}
