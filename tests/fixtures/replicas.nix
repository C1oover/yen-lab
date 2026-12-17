{ yen, std, ... }: {
  imports = [ std.modules.all ../../adapters/yen.nix ];
  yen.aspects = {
    common.use = [ yen.aspects.probe yen.aspects.status ];
    probe = {
      nixos.imports = [ ./probe.nix ];
      resources.state.settings = "/var/lib/probe";
    };
    status.resources.offers."example/status" = { port = 5000; perNode = true; };
  };
}
