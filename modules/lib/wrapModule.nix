{
  config,
  lib,
  ...
}:
let

  settings = config.wat;

  wat.build = {
    inherit wrapModule;
  };

  additionalModuleArgs =
    { path, name }:
    let
      wat = settings.lib;
      moduleName = name;
      applyIfFunction = value: arg: if lib.isFunction value then value arg else value;
      legacyModule =
        {
          options ? { },
          config,
        }:
        {
          # Retain the original import depth and file location.
          imports = [
            (wat.mkModule [ moduleName ] (
              { cfg, ... }:
              let
                absoluteOptions = applyIfFunction options cfg;
                moduleNamespace = wat.namespacePath [ moduleName ];
              in
              {
                _file = path;
                options = absoluteOptions;
                namespaceOptions = lib.recursiveUpdate {
                  enable = lib.mkEnableOption "the ${name} config layer";
                } (lib.attrByPath moduleNamespace { } absoluteOptions);
                config = applyIfFunction config cfg;
              }
            ))
          ];
        };
    in
    {
      inherit wat moduleName;
      liftToNamespace = lib.warn ''
        wat: `liftToNamespace` is deprecated in ${toString path}.
        Request `{ wat, moduleName, ... }` and replace `liftToNamespace value` with
        `wat.toNamespace [ moduleName ] value`. For declarations inside a new
        `wat.mkModule` or `wat.mkModuleWrapped`, use `namespaceOptions = value` instead
        of `options = liftToNamespace value`.
      '' (value: wat.toNamespace [ moduleName ] value);
      extractFromNamespace = lib.warn ''
        wat: `extractFromNamespace` is deprecated in ${toString path}.
        Request `{ wat, moduleName, ... }` and replace `extractFromNamespace attrs`
        with `wat.fromNamespace [ moduleName ] attrs`. Inside a new constructor's
        module function, use `{ cfg, ... }: ...` to access the local configuration.
      '' (attrs: wat.fromNamespace [ moduleName ] attrs);
      mkModule = lib.warn ''
        wat: injected `mkModule` is deprecated in ${toString path}.
        Request `{ wat, moduleName, ... }` and migrate to
        `wat.mkModuleWrapped [ moduleName ] ({ cfg, ... }: { options = ...; config = ...; })`.
        Evaluate the old `options`/`config` functions with `cfg`; keep absolute options
        in `options`, or put unlifted local declarations in `namespaceOptions`.
        `mkModuleWrapped` retains the legacy import depth. Switching to `wat.mkModule`
        removes that level and can change ordering and output hashes.
      '' legacyModule;
      mkTrivialModule = lib.warn ''
        wat: `mkTrivialModule` is deprecated in ${toString path}.
        Request `{ wat, moduleName, ... }` and replace `mkTrivialModule body` with
        `wat.mkModuleWrapped [ moduleName ] { config = body; }`.
        `mkModuleWrapped` retains the legacy import depth. Switching to `wat.mkModule`
        removes that level and can change ordering and output hashes.
      '' (module: legacyModule { config = module; });

    };

  wrapModule =
    x@{
      path,
      extraArgs ? { },
      ...
    }:
    let
      configuredName = x.name or null;
      name =
        if configuredName == null then
          lib.replaceStrings [ ".nix" ] [ "" ] (baseNameOf path)
        else
          configuredName;
      args = additionalModuleArgs { inherit path name; } // extraArgs;
      filterFunctionArgs = attrs: removeAttrs attrs (lib.attrNames args);
      module = import path;
      value =
        if lib.isFunction module then
          lib.setFunctionArgs (
            moduleArgs:
            let
              loaded = module (args // moduleArgs);
            in
            # A file may return a constructor's module function. Resolve its
            # arguments here without adding an imports level (and changing order).
            if lib.isFunction loaded then
              loaded (
                moduleArgs
                // lib.mapAttrs (name: _: moduleArgs.${name} or moduleArgs.config._module.args.${name}) (
                  lib.functionArgs loaded
                )
              )
            else
              loaded
          ) (filterFunctionArgs (lib.functionArgs module))
        else
          module;
    in
    {
      inherit name value;
    };

in
{
  inherit wat;
}
