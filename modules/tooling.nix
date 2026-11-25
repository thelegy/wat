{ inputs, ... }:
{
  config.perSystem = { system, ... }: import ../nix/repoTooling.nix { inherit inputs system; };
}
