# Only this boundary translates Yen scopes and provenance to planner input.
{ yen, ... }:
let
  app = e:
    let a = e.aspect;
    in {
      app = if builtins.isString a then a else a.name or
        (throw "resources: missing stable Yen aspect name");
      body = e.value;
    };
  sink = emit: { reduce = yen.reduce.elements; into.out = emit; };
in {
  yen.kinds.host.sinks.resources = sink ({ host, resources, ... }: {
    resourceFacts.hosts.${host.name} = map app resources;
  });
  yen.kinds.guest.sinks.resources = sink ({ guest, parent, resources, ... }: {
    resourceFacts.guests.${guest.name} = {
      on = parent.name;
      apps = map app resources;
    };
  });
  yen.kinds.user.sinks.resources = sink ({ user, parent, resources, ... }:
    if resources == [] then {} else {
      resourceFacts.users.${parent.name}.${user.name} = map app resources;
    });
}
