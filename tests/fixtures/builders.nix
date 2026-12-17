# Synthetic, trusted build pool. Access and key provisioning belong to the deployment.
{ yen, std, ... }: {
  imports = [ std.modules.all std.kits.remote-builders ];
  yen = {
    host = {
      builder = { addr = "builder"; system = yen.system.x86_64-linux; };
      client.system = yen.system.x86_64-linux;
    };
    assemblies.builds = yen.kits.remote-builders {
      builder.at = yen.host.builder;
      client = {
        at = yen.host.client;
        settings = { protocol = "ssh-ng"; sshKey = "/run/keys/builder"; };
      };
    };
  };
}
