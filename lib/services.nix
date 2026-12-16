c: units:
let
  inherit (builtins) attrValues concatMap toJSON;
  inherit (c) contract each fields index positive require;
  exports = concatMap (u: each (name: value:
    let p = if builtins.isInt value then { port = value; }
            else fields name [ "port" "protocol" ] value;
        protocol = p.protocol or "tcp";
        port = p.port or null;
    in require (contract name && positive port && port <= 65535 &&
          builtins.elem protocol [ "tcp" "udp" ])
       ("invalid endpoint " + name)
       { inherit name port protocol; provider = u.subject; })
    (u.body.offers or {})) units;
  sockets = index "listener" (p: toJSON [ p.provider.node p.protocol p.port ]) exports;
  providers = index "service" (p: p.name) exports;
  connect = u: name:
    require (contract name && builtins.hasAttr name providers)
      ("unresolved service requested by " + u.app + " " + toJSON name)
      (providers.${name} // {
        consumer = u.subject;
        channel = "authenticated-pq";
        # This is the required granularity, never silently widen to the node.
        enforcement = "workload";
      });
  edges = concatMap (u: map (connect u) (u.body.needs or [])) units;
  key = edge: toJSON [ edge.consumer edge.name ];
in
  builtins.deepSeq [ sockets providers ] {
    offers = attrValues providers;
    flows = attrValues (index "request" key edges);
  }
