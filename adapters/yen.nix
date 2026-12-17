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
in {
  yen = {
    # Yen forwards only nonempty sinks. Mark each selected machine, even when it contributes no resources of its own.
    aspects.yen-resources-scope = {
      at = yen.at.anyOf [ yen.kinds.host yen.kinds.guest yen.kinds.external ];
      resources = {};
    };
    kinds = {
      root.spawns.external = _: yen.external;
      external.sinks.resources = sink ({ external, resources, ... }: {
        resourceFacts.external.${external.name} = collect resources;
      });
      host.sinks.resources = sink ({ host, resources, ... }: {
        resourceFacts.hosts.${host.name} = collect resources;
      });
      guest.sinks.resources = sink ({ guest, parent, resources, ... }: {
        resourceFacts.guests.${guest.name} = {
          on = parent.name;
          apps = collect resources;
        };
      });
      user.sinks.resources = sink ({ user, parent, resources, ... }: {
        resourceFacts.users.${parent.name}.${user.name} = collect resources;
      });
    };
  };
}
