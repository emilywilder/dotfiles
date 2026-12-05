{
  description = "dotfiles dev shell";

  # Indirect ref: resolved through the flake registry, so a machine's own
  # (system/user) nixpkgs entry wins; otherwise the global registry's
  # github:NixOS/nixpkgs/nixpkgs-unstable is used.
  inputs.nixpkgs.url = "nixpkgs";

  outputs = { nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = [
            pkgs.stow
            pkgs.just
          ];
        };
      });
    };
}
