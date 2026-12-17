c: { units, parents }:
let
  inherit (builtins) all attrValues concatMap elem filter groupBy
    head isBool isInt isString length sort toJSON;
  inherit (c) contract each fields index label positive require;
  exports = concatMap (u: each (name: value:
    let
      p = if isInt value then { port = value; }
          else fields name [ "port" "protocol" "perNode" ] value;
      protocol = p.protocol or "tcp";
      port = p.port or null;
      perNode = p.perNode or false;
    in require (contract name && positive port && port <= 65535 &&
          elem protocol [ "tcp" "udp" ] && isBool perNode)
       ("invalid endpoint " + name + " at " + u.origin + " on " + u.node)
       ({ inherit name port protocol; provider = u.subject; offeredBy = u.origin; } //
        (if perNode then { inherit perNode; } else {})))
    (u.body.offers or {})) units;

  byProvider = c.indexWith (a: b: " from " + toJSON [ a.provider b.provider ]);
  sockets = byProvider "listener" (p: toJSON [ p.provider.node p.protocol p.port ]) exports;
  # Every publisher must opt in, including when a service is currently unused.
  family = name: offers:
    let
      distinct = byProvider ("provider of " + name + " on") (p: p.provider.node) offers;
      repeated = length offers > 1;
    in require (!repeated || all (p: p.perNode or false) offers)
      ("duplicate service " + name + " from " + toJSON (map (p: p.provider) offers))
      (require (all (p: p.protocol == (head offers).protocol) offers)
        ("inconsistent protocols for " + name) distinct);
  providers = builtins.mapAttrs family (groupBy (p: p.name) exports);

  request = u: raw:
    let
      simple = isString raw;
      spec = if simple then { service = raw; }
             else fields u.origin [ "service" "select" "node" ] raw;
      name = spec.service or null;
      valid = if spec ? node then !(spec ? select) && label spec.node
              else elem (spec.select or null) [ "local" "parent" "all" "any" ];
    in require (contract name && (simple || valid))
      ("invalid service request at " + toJSON u.subject)
      { inherit name spec; consumer = u.subject; requestedBy = u.origin; };

  # Rendezvous hashing picks one stable recipient at evaluation time.
  # A newly added provider can only move requests to itself.
  choose = r: candidates:
    let score = p: builtins.hashString "sha256" (toJSON [ r.consumer r.name p.provider.node ]);
    in head (sort (a: b: score a > score b) candidates);

  connect = r:
    let
      inherit (r) name spec consumer;
      candidates = attrValues (providers.${name} or {});
      mode = spec.select or (if spec ? node then "named" else "unique");
      target = if mode == "parent" then parents.${consumer.node} or null
               else spec.node or consumer.node;
      selected =
        if mode == "unique" then
          require (length candidates <= 1) ("ambiguous service " + name + " for " + toJSON consumer) candidates
        else if mode == "all" then candidates
        else if mode == "any" then [ (choose r candidates) ]
        else filter (p: p.provider.node == target) candidates;
      edge = p: p // {
        inherit consumer;
        inherit (r) requestedBy;
        requires = { channel = "authenticated-pq"; scope = "application"; };
      } // (if mode == "unique" then {} else { selection = mode; });
    in require (candidates != [] && selected != [])
      ("unresolved service requested by " + consumer.app + " on " + consumer.node + " " + toJSON spec)
      (map edge selected);
  requests = concatMap (u: map (request u) (u.body.needs or [])) units;
  unique = index "request" (r: toJSON [ r.consumer r.name ]) requests;
in
  builtins.deepSeq [ sockets providers ] {
    offers = concatMap attrValues (attrValues providers);
    flows = concatMap connect (attrValues unique);
  }
