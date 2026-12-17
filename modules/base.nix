{ yen, std, yenModules, ... }: {
  imports = [ std.modules.all yenModules.resources ];
  yen.aspects.consumer = {
    at = yen.kinds.host;
    out = { host, sinks, ... }: { modules.${host.name} = sinks.nixos; };
  };
}
