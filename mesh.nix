{ inputs, name, node, endpoints, root ? "/persist/enrollment", rekey ? null }:
{ config, ... }: {
  imports = [
    (import ./secrets.nix { inherit inputs root rekey; })
    (inputs.resources.lib.experimental.awl {
      inherit name node endpoints;
      inherit (inputs) awl;
      identity = config.age.secrets.awl.path;
      pinDir = "${root}/pins";
      public = if name == "foundryvtt" then [ "games/foundry" ] else [];
    })
  ];
  networking.firewall.allowedTCPPorts = [ 4100 ];
}
