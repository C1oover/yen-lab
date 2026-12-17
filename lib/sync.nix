# Explicit plaintext bindings only. A matching dataset alone never enrolls a reader.
c: { state, manual }:
let
  inherit (builtins) attrValues concatMap filter groupBy;
  local = map (s: {
    inherit (s) node dataset origin;
    mode = s.sync;
    stateId = s.id;
  }) (filter (s: s.sync != null) state);
  external = concatMap (u: c.each (dataset: mode:
    c.require (c.contract dataset && builtins.elem mode [ "ro" "rw" ])
      ("invalid external share at " + u.origin)
      { inherit (u) node origin; inherit dataset mode; stateId = null; })
    (u.body.shares or {})) manual;
  resolve = bindings:
    let
      inherit (builtins.head bindings) dataset;
      members = attrValues (c.index ("sync binding for " + dataset + " on") (m: m.node) bindings);
      writers = filter (m: m.mode == "rw") members;
      peers = m: map (p: { inherit (p) node mode; })
        (filter (p: p.node != m.node && (p.mode == "rw" || m.mode == "rw")) members);
    in c.require (writers != [] && builtins.length members > 1)
      ("sync requires a writer and a peer for " + dataset)
      (map (m: m // { peers = peers m; }) members);
  links = concatMap resolve (attrValues (groupBy (s: s.dataset) (local ++ external)));
in node: filter (m: m.node == node) links
