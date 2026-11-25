# Tooling outputs shared by both repository entry points.
{ inputs, system }:
let
  pkgs = import inputs.nixpkgs {
    inherit system;
    overlays = [ inputs.wat.overlays.default ];
  };
  wat = inputs.wat.packages.${system}.default;
  app = {
    type = "app";
    program = "${wat}/bin/wat";
  };
in
{
  packages = {
    inherit (pkgs) wat-deploy-tools;
  };

  apps = {
    default = app;
    wat = app;
  };

  devShells.default = pkgs.mkShellNoCC {
    name = "wat";
    packages = [
      pkgs.wat-deploy-tools
      wat
    ];
  };
}
