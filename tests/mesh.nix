let
  resolve = import ../default.nix;
  entry = body: { app = "edge"; inherit body; };
  host = { mesh = { address = "10.0.0.1"; tcp = [ 22 ]; };
    offers."lab/api" = { port = 8000; endPort = 8010; mesh = true; }; };
  request = { node = "edge"; service = "lab/api"; mesh = true; };
  peer = { mesh.address = "10.0.0.2"; needs = [ request ]; };
  pair = h: p: { hosts.edge = [ (entry h) ]; external.remote = [ (entry p) ]; };
  rejects = facts: !(builtins.tryEval (resolve facts)).success;
  plan = resolve (pair host peer);
in {
  peerProjection = plan.nodes.edge.mesh.peers.remote.address == peer.mesh.address &&
    plan.nodes.edge.incoming == plan.external.remote.outgoing &&
    (builtins.head plan.nodes.edge.incoming).requires.scope == "node";
  noDowngrade = rejects (pair host (peer // { needs = [ request.service ]; }));
  noImplicitEnrollment = rejects (pair host (removeAttrs peer [ "mesh" ]));
  noSharedAddress = rejects (pair host (peer // { inherit (host) mesh; }));
  noSharedDomain = rejects (pair host (peer // { mesh = peer.mesh // { domain = "edge"; }; }));
  badIp = rejects (pair host (peer // { mesh.address = "256.0.0.1"; }));
  malformedRange = rejects (pair host (peer // { mesh = peer.mesh // { udp = [ { from = 3; to = 1; } ]; }; }));
  overlappingRange = rejects (pair (host // { offers = host.offers // { "lab/db" = 8005; }; }) peer);
  globalConflict = rejects (pair (host // { mesh = host.mesh // { tcp = [ 8010 ]; }; }) peer);
  mixedChannels = rejects { hosts = {
    a = [ (entry { mesh.address = "10.0.0.1"; offers."lab/test" = { port = 92; perNode = true; mesh = true; }; }) ];
    b = [ (entry { offers."lab/test" = { port = 92; perNode = true; }; }) ];
  }; };
  noUserEnrollment = rejects ((pair host peer) // { users.edge.bob = [ (entry peer) ]; });
}
