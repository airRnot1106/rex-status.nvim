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
          settings.global.excludes = [ "CHANGELOG.md" ];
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
            jactionlint = rec {
              enable = true;
              package = pkgs.jactionlint;
              entry = "${pkgs.lib.getExe package} --shellcheck=${pkgs.lib.getExe pkgs.shellcheck}";
              files = "^\\.github/(workflows/.*|dependabot)\\.ya?ml$|(^|/)action\\.ya?ml$";
              excludes = [ "^\\.github/workflows/pullfrog\\.yml$" ];
            };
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
          test = pkgs.runCommand "rex-status-nvim-test" { nativeBuildInputs = [ pkgs.neovim ]; } ''
            export HOME=$(mktemp -d)
            cd ${self}
            nvim --headless --clean -l tests/run.lua
            touch $out
          '';
          event-orders =
            pkgs.runCommand "rex-status-nvim-event-orders" { nativeBuildInputs = [ pkgs.neovim ]; }
              ''
                export HOME=$(mktemp -d)
                cd ${self}
                nvim --headless --clean -l verification/event-orders.lua
                touch $out
              '';
          pre-commit = hooks;
        };

        devShells.default = pkgs.mkShellNoCC {
          inherit (hooks) shellHook;
          packages = hooks.enabledPackages;
        };
      }
    );
}
