# Entry point for the generated facts from the Yen adapter. No Nixpkgs or I/O.
facts:
let
  c = import ./lib/check.nix;
  inherit (builtins) attrNames attrValues concatLists deepSeq elem
    filter hasAttr isAttrs isList mapAttrs toJSON;
  inherit (c) each fields index label require;
  input = fields "generated facts" [ "hosts" "guests" "users" "workloads" ] facts;
  scopes = name:
    let entries = input.${name} or {};
    in require (isAttrs entries) ("expected a set of " + name) entries;
  hosts = scopes "hosts";
  guests = scopes "guests";
  users = scopes "users";
  parents = mapAttrs (g: raw:
    let x = fields g [ "on" "apps" ] raw;
    in require (label g && !(hasAttr g hosts) && label (x.on or null) &&
        hasAttr x.on hosts && isList (x.apps or null))
      ("invalid guest placement for " + g) x.on) guests;
  machines = hosts // mapAttrs (_: g: g.apps) guests;
  unit = node: user: workload: raw:
    let
      entry = fields node [ "app" "body" "origin" ] raw;
      app = entry.app or null;
      subject = { inherit node user app; } // (if workload == null then {} else { inherit workload; });
      origin = entry.origin or app;
      body = fields (origin + " on " + node)
        [ "site" "root" "home" "runAs" "state" "needs" "offers" "vault" ] (entry.body or null);
      system = user == null;
    in require (label app && builtins.isString origin && origin != "") ("invalid aspect name or origin on " + node)
    (require ((workload == null || !(body ? root || body ? site || body ? home || body ? vault)) &&
        (!(body ? site) || (system && hasAttr node hosts && label body.site)) &&
        (!(body ? root) || (system && elem body.root [ "persistent" "reset" ])) &&
        (!(body ? home) || (!system && elem body.home [ "whole" "granular" "native" ])) &&
        (!(body ? runAs) || (system && label body.runAs)) &&
        isAttrs (body.state or {}) && isAttrs (body.offers or {}) && isList (body.needs or []))
       ("invalid deployment policy at " + toJSON subject)
       (subject // { inherit subject body origin; }));
  contributions = node: user: apps:
    require (isList apps) ("expected a list of aspects on " + node)
      (map (unit node user null) apps);
  machineUnits = concatLists (each (node: contributions node null) machines);
  userUnits = concatLists (each (node: byUser:
    require (hasAttr node machines && isAttrs byUser) ("invalid user scope on " + node)
      (concatLists (each (user: apps: require (label user)
        ("invalid account on " + node) (contributions node user apps)) byUser))) users);
  group = raw:
    let
      w = fields "workload" [ "node" "user" "name" "apps" ] raw;
      user = w.user or null;
    in require (label (w.name or null) && label (w.node or null) && hasAttr w.node machines &&
        (user == null || label user) && isList (w.apps or null))
      "invalid workload placement"
      {
        inherit (w) name node;
        inherit user;
        members = map (unit w.node user w.name) w.apps;
      };
  groups = attrValues (index "workload in scope" (w: toJSON [ w.node w.user w.name ])
    (map group (attrValues (scopes "workloads"))));
  # Grouping changes the enforcement boundary, never the identity of stored state.
  appKey = u: toJSON (builtins.removeAttrs u.subject [ "workload" ]);
  units = attrValues (index "app in scope" appKey
    (machineUnits ++ userUnits ++ builtins.concatMap (w: w.members) groups));
  sites = index "site on host" (u: u.node) (filter (u: u.body ? site) units);
  siteOf = node: sites.${parents.${node} or node}.body.site or null;
  storage = import ./lib/state.nix c units;
  state = storage.rows;
  services = import ./lib/services.nix c { inherit units parents; };
  backups = import ./lib/backups.nix c { inherit units state siteOf; };
  project = node: _:
    let localGroups = filter (w: w.node == node) groups;
    in {
    root = storage.rootOf node;
    wholeHomes = storage.wholeOn node;
    parent = parents.${node} or null;
    guests = filter (g: parents.${g} == node) (attrNames guests);
    state = filter (s: s.node == node) state;
    offers = filter (p: p.provider.node == node) services.offers;
    incoming = filter (e: e.provider.node == node) services.flows;
    outgoing = filter (e: e.consumer.node == node) services.flows;
    backups = filter (j: j.source == node) backups;
  } // (if localGroups == [] then {} else {
    workloads = map (w: {
      inherit (w) name user;
      apps = builtins.sort builtins.lessThan (map (u: u.app) w.members);
    }) localGroups;
  });
  plan = { schema = 1; stage = "intent"; nodes = mapAttrs project machines; };
in
  require (hosts != {} && builtins.all label (attrNames hosts)) "missing or invalid hosts"
    (deepSeq [ parents units sites state services backups plan ] plan)
