# Keep Yen scope and element details at this boundary.
{ yen, ... }:
let
  app = element: {
    app = element.aspect;
    inherit (element) origin;
    body = element.value;
  };
  collect = resources: map app (builtins.filter (e: e.value != {}) resources);
  sink = emit: { reduce = yen.reduce.elements; into.out = emit; };
  withWorkloads = emit: {
    fields.workloads = yen.types.opt (yen.types.listOf yen.kinds.workload) [];
    spawns.workload = parent:
      (import ../lib/check.nix).index "workload selection" (w: w.name) parent.workloads;
    sinks.resources = sink emit;
  };
in {
  yen = {
    # Yen forwards only nonempty sinks. Mark each selected machine and
    # workload, even when it contributes no resources of its own.
    aspects.yen-resources-scope = {
      at = yen.at.anyOf [ yen.kinds.host yen.kinds.guest yen.kinds.workload ];
      resources = {};
    };
    kinds = {
      host = withWorkloads ({ host, resources, ... }: {
        resourceFacts.hosts.${host.name} = collect resources;
      });
      guest = withWorkloads ({ guest, parent, resources, ... }: {
        resourceFacts.guests.${guest.name} = {
          on = parent.name;
          apps = collect resources;
        };
      });
      user = withWorkloads ({ user, parent, resources, ... }: {
        resourceFacts.users.${parent.name}.${user.name} = collect resources;
      });
      workload.sinks.resources = sink ({ workload, parent, resources, ... }:
        let forUser = yen.renderKind parent.kind == "user";
        in {
          # The merge key is opaque outside Yen. Never parse scope IDs.
          resourceFacts.workloads.${workload.id} = {
            inherit (workload) name;
            node = if forUser then parent.parent.name else parent.name;
            user = if forUser then parent.name else null;
            apps = collect resources;
          };
        });
    };
  };
}
