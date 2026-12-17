# Evaluation profiles. These require additional artifacts and never autostart on the lab.
{ inputs, systems }:
let
  hardware = system: module: system.extendModules {
    modules = [ inputs.lanzaboote.nixosModules.lanzaboote ./hardware/secure-boot.nix module ];
  };
  gpu = systems.athena.extendModules {
    modules = [
      ({ pkgs, config, ... }: {
        imports = [ (import (inputs.strata + "/module.nix") { self = {}; }) ];
        age.secrets.strata = { file = "/persist/enrollment/strata.age"; mode = "0400"; };
        services.strata = {
          enable = true;
          package = pkgs.callPackage (inputs.strata + "/package.nix") {
            strataSrc = inputs.engine;
            llamaSrc = inputs.llama;
            cudaArchs = "86-real";
          };
          host = "0.0.0.0";
          port = 5000;
          modelName = "athena";
          model = "TQ3_0";
          modelPaths = [ "/persist/models/primary.gguf" "/persist/models/draft.gguf" ];
          context = 262144;
          apiKeyFile = config.age.secrets.strata.path;
        };
        services.comfyui = { enable = true; listen = [ "127.0.0.1" ]; };
        systemd.services.comfyui.wantedBy = inputs.nixpkgs.lib.mkForce [];
        systemd.services.strata.environment.STRATA_CACHE_MESSAGE_BOUNDARY = "1";
      })
    ];
  };
  licensed = systems.foundryvtt.extendModules {
    modules = [
      ({ pkgs, ... }: {
        imports = [ (import (inputs.foundry + "/modules/foundryvtt") {}) ];
        nixpkgs.config.allowUnfree = true;
        services.foundryvtt = {
          enable = true;
          package = (pkgs.callPackage (inputs.foundry + "/pkgs/foundryvtt") {}).overrideAttrs {
            majorVersion = "14";
            releaseType = "stable";
          };
          upnp = false;
          hostName = "foundryvtt";
          port = 30000;
        };
      })
    ];
  };
in {
  inherit gpu licensed;
  tabletBoot = hardware systems.artemis ./hardware/artemis.nix;
  workstationBoot = hardware systems.athena ./hardware/athena.nix;
}
