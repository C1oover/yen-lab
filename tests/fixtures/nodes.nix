# Route the modules selected by Yen into disposable NixOS test nodes.
{ yen, ... }: {
  yen.aspects.test-nodes = {
    at = yen.kinds.host;
    out = { host, sinks, ... }: { testNodes.${host.name}.imports = sinks.nixos; };
  };
}
