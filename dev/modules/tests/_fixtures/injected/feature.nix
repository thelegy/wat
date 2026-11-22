{
  wat,
  moduleName,
  inputs,
  ...
}:
wat.mkModule [ moduleName ] (
  {
    cfg,
    token,
    lib,
    ...
  }:
  {
    namespaceOptions.amount = lib.mkOption {
      default = inputs.example.value;
    };
    config.result = cfg.amount + token;
  }
)
