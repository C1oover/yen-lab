# Explicit node access

Use a mesh for services where access by **every process on the requesting machine** is acceptable. Normal service requests still require authenticated PQ application transport. A service family has one channel, and both endpoints must opt into mesh access. Selecting the parent has no special privileges.

```nix
# A host selects these two aspects.
yen.aspects.gateway.resources.mesh = {
  address = "10.40.0.1";
  tcp = [ 22 ];
};
yen.aspects.catalog.resources.offers."catalog/read" = {
  port = 8000;
  mesh = true;
};

# A separate guest on the host selects these.
yen.aspects.enrollment.resources.mesh.address = "10.40.0.2";
yen.aspects.reader.resources.needs = [
  { service = "catalog/read"; select = "parent"; mesh = true; }
];
```

The example grants every enrolled peer TCP 22. Only guests selecting the reader request get port 8000 on their respective parent. Use `perNode = true` on all offers when several hosts publish the same contract. An external device can declare membership and request a named node. An external enrollment produces a peer and intended access, never a deployment. Keep the public identity exchange and user consent independent from discovery.

A machine has one address, optional DNS-safe `alias` and `domain`, and optional mesh-wide `tcp` and `udp` lists. Entries are ports or inclusive `{ from = 10000; to = 10010; }` ranges. Source-specific offers support `endPort` and `protocol = "udp"`. Overlapping service listeners, collisions with mesh-wide grants and duplicate addresses or labels are errors. See [negative cases](../tests/mesh.nix).

## Experimental AWL adapter

Supply the pinned Anywherelanix input in the consumer. Import the result as a NixOS module.

```nix
resources.lib.experimental.awl {
  inherit awl;
  name = "client";
  node = plan.nodes.client;
  identity = "/run/agenix/awl";
  pinDir = "/persist/enrollment/pins";
  endpoints.gateway = "/ip4/192.168.77.1/tcp/4100";
}
```

Provision a root-only JSON file containing the AWL `peerId` and `identity` fields. Provision one verified public peer ID per file under `pinDir`, named after each enrolled machine including self. Every start reconstructs the confirmed peer set and runtime config. Missing pins, duplicate pins, a mismatched local ID or an invalid subnet block startup. Rotate the private credential and corresponding pins through your secret manager, then restart and verify the service. File changes alone do not trigger a restart.

The adapter expects one IPv4 subnet, prefix 24 by default, interface `awl0`, TCP 4100 and explicit bootstrap multiaddresses or pinned endpoints. The consumer must permit the chosen underlay port. Options include `prefix`, `interface`, `listen`, `bootstrap`, `defaultBootstrap` and `reconnect` in seconds. Public bootstrap is off by default. Names resolve through static `.awl` host entries. Optional `dns` and `socks5` listeners stay on loopback. The optional DNS listener was verified with systemd-resolved. Under openresolv the listener answered direct queries but AWL failed to install its OS DNS configuration. Verify the default resolver when enabling this option. Administrative HTTP and SOCKS access are restricted to root. Peer auto-acceptance and exit-node grants stay disabled.

The receiver checks interface, peer address, destination and port before ordinary NixOS firewall rules. A removed request takes effect after receiver activation. An offline receiver keeps the old rules. Mesh forwarding is blocked. To permit an intentional direct listener, list its service name under `public` and configure the normal NixOS firewall separately. Public access inherently permits bypass of the mesh for that service. Review all other routes and unrelated listeners.

This compatibility adapter relies on AWL's association of source IPs with authenticated peers. It does not demonstrate resistance to a malicious carrier, enforce per-process access, establish PQ authentication or guarantee a particular TLS cipher. Keep it on synthetic networks. See [service verification](service.md) and [release gates](release.md).
