{ yen, std, instances, count, ... }:
let
  service = "example/status";
  replicas = instances { prefix = "replica"; inherit count; } {
    workloads = [ yen.workload.sample ];
  };
in {
  imports = [ std.modules.all ../../adapters/yen.nix ];
  yen = {
    host = replicas // { controller.use = [ yen.aspects.remote ]; };
    workload.sample.use = [ yen.aspects.probe ];
    aspects = {
      probe = {
        nixos.imports = [ ./probe.nix ];
        resources = {
          state.settings = "/var/lib/probe";
          offers.${service} = { port = 5000; perNode = true; };
        };
      };
      remote.resources.needs = [ { inherit service; select = "all"; } ];
    };
  };
}
