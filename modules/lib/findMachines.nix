{
  config,
  inputs,
  lib,
  ...
}:
let
  cfg = config.wat;

  wat.lib.findMachines =
    dir:
    let
      machineNames = lib.pipe dir [
        builtins.readDir
        (lib.filterAttrs (key: val: !lib.hasPrefix "." key && val == "directory"))
        lib.attrNames
      ];
      loadMachine =
        name:
        let
          path = dir + "/${name}";
          machineArgs = {
            inherit inputs;
            mkMachine = cfg.lib.mkMachine { inherit name path; };
            flakes = lib.warn ''
              wat: `flakes` is deprecated in ${toString path}. Request `inputs` instead.
            '' inputs;
          };
        in
        import path machineArgs;
    in
    lib.genAttrs machineNames loadMachine;
in
{
  inherit wat;
}
