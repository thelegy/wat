{ inputs, lib, ... }:
let
  wat = inputs.wat;
  mkWatRepo = wat.lib.mkWatRepo;
in
{
  flake.tests.mkWatRepo =
    let
      inputs = {
        self.packages.test-system.value = 2;
        nixpkgs = {
          inherit lib;
          outPath = builtins.toFile "mock-nixpkgs.nix" ''
            _: {
              wat-deploy-tools = "deployment-tools";
              mkShellNoCC = args: args;
            }
          '';
          __toString = self: self.outPath;
        };
        example.packages.test-system.value = 40;
      };
      result = mkWatRepo lib inputs (
        {
          toNamespace,
          fromNamespace,
          mkModule,
          hostModule,
          ...
        }:
        {
          systems = [ ];
          namespace = [ "repo" ];
          dontLoadWatModules = true;
          dontLoadWatOverlay = true;
          outputs = {
            namespaced = toNamespace [ "feature" ] 42;
            extracted = fromNamespace [ "feature" ] { wat.repo.feature = 43; };
            module = mkModule [ "feature" ] { };
            overlays = hostModule.nixpkgs.overlays;
            primed =
              (lib.evalModules {
                modules = [
                  (mkModule [ "primed" ] (
                    { inputs', self', ... }:
                    {
                      config.value = inputs'.example.packages.value + self'.packages.value;
                    }
                  ))
                  {
                    config._module.args.pkgs.stdenv.hostPlatform.system = "test-system";
                    options.value = lib.mkOption { type = lib.types.int; };
                    config.wat.repo.primed.enable = true;
                  }
                ];
              }).config.value;
          };
        }
      );
    in
    {
      testNamespace = {
        expr = result.namespaced;
        expected.wat.repo.feature = 42;
      };
      testExtraction = {
        expr = result.extracted;
        expected = 43;
      };
      testModule = {
        expr = lib.isFunction result.module;
        expected = true;
      };
      testNoOverlays = {
        expr = result.overlays;
        expected = [ ];
      };
      testOverlayFinalPackageSet = {
        expr =
          let
            repo = mkWatRepo lib inputs (
              { hostModule, ... }:
              {
                dontLoadWatModules = true;
                dontLoadWatOverlay = true;
                loadOverlays = [
                  (final: prev: {
                    answer = final.base + prev.increment;
                  })
                ];
                outputs.overlays = hostModule.nixpkgs.overlays;
              }
            );
            pkgs = lib.fix (
              lib.extends (lib.composeManyExtensions repo.overlays) (_: {
                base = 40;
                increment = 2;
              })
            );
          in
          pkgs.answer;
        expected = 42;
      };
      testSystemArguments = {
        expr = result.primed;
        expected = 42;
      };
      testTooling = {
        expr =
          let
            repo =
              mkWatRepo lib
                (
                  inputs
                  // {
                    nixpkgs = builtins.toFile "mock-nixpkgs.nix" ''
                      _: {
                        wat-deploy-tools = "deployment-tools";
                        mkShellNoCC = args: args;
                      }
                    '';
                  }
                )
                (_: {
                  systems = [ "x86_64-linux" ];
                  outputs.packages.x86_64-linux.extra = "extra-package";
                });
          in
          {
            inherit (repo) packages;
            shell = repo.devShells.x86_64-linux.default;
            apps = repo.apps.x86_64-linux;
          };
        expected = {
          packages.x86_64-linux = {
            wat-deploy-tools = "deployment-tools";
            extra = "extra-package";
          };
          apps =
            let
              app = {
                type = "app";
                program = "${wat.packages.x86_64-linux.default}/bin/wat";
              };
            in
            {
              default = app;
              wat = app;
            };
          shell = {
            name = "wat";
            packages = [
              "deployment-tools"
              wat.packages.x86_64-linux.default
            ];
          };
        };
      };
      testToolingOverrides = {
        expr =
          let
            repo = mkWatRepo lib inputs (_: {
              systems = [ "test-system" ];
              outputs = {
                packages.test-system.wat-deploy-tools = "custom-tools";
                devShells.test-system.default = "custom-shell";
                apps.test-system = {
                  default = "custom-default-app";
                  wat = "custom-wat-app";
                };
              };
            });
          in
          {
            tools = repo.packages.test-system.wat-deploy-tools;
            shell = repo.devShells.test-system.default;
            apps = repo.apps.test-system;
          };
        expected = {
          tools = "custom-tools";
          shell = "custom-shell";
          apps = {
            default = "custom-default-app";
            wat = "custom-wat-app";
          };
        };
      };
      testDefaultToolingSystems = {
        expr = builtins.attrNames (mkWatRepo lib inputs (_: { })).packages;
        expected = builtins.attrNames wat.packages;
      };
      testUnknownSettings = {
        expr =
          (builtins.tryEval (
            mkWatRepo lib inputs (_: {
              typo = true;
            })
          )).success;
        expected = false;
      };
      testEmptyOutputs = {
        expr = mkWatRepo lib inputs (_: {
          systems = [ ];
        });
        expected = {
          packages = { };
          apps = { };
          devShells = { };
        };
      };
    };
}
