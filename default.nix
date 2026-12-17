# Entry point for the generated facts from the Yen adapter. No Nixpkgs or I/O.
facts:
let
  c = import ./lib/check.nix;
  inherit (builtins) attrNames attrValues concatLists deepSeq elem
    filter hasAttr isAttrs isList mapAttrs toJSON;
  inherit (c) each fields index label require;
  input = fields "generated facts" [ "hosts" "guests" "users" "external" ] facts;
  scopes = name:
    let entries = input.${name} or {};
    in require (isAttrs entries) ("expected a set of " + name) entries;
  hosts = scopes "hosts";
  guests = scopes "guests";
  users = scopes "users";
  external = scopes "external";
  parents = mapAttrs (g: raw:
    let x = fields g [ "on" "apps" ] raw;
    in require (label g && !(hasAttr g hosts) && label (x.on or null) &&
        hasAttr x.on hosts && isList (x.apps or null))
      ("invalid guest placement for " + g) x.on) guests;
  machines = hosts // mapAttrs (_: g: g.apps) guests;
  unit = node: user: raw:
    let
      entry = fields node [ "app" "body" "origin" ] raw;
      app = entry.app or null;
      subject = { inherit node user app; };
      origin = entry.origin or app;
      body = fields (origin + " on " + node)
        (if hasAttr node external then [ "needs" "shares" "mesh" ]
         else [ "site" "root" "home" "runAs" "state" "needs" "offers" "vault" "mesh" ]) (entry.body or null);
      system = user == null;
    in require (label app && builtins.isString origin && origin != "") ("invalid aspect name or origin on " + node)
    (require ((!(body ? site) || (system && hasAttr node hosts && label body.site)) &&
        (!(body ? root) || (system && elem body.root [ "persistent" "reset" ])) &&
        (!(body ? home) || (!system && elem body.home [ "whole" "granular" "native" ])) &&
        (!(body ? runAs) || (system && label body.runAs)) &&
        isAttrs (body.shares or {}) && isAttrs (body.state or {}) && isAttrs (body.offers or {}) && isList (body.needs or []))
       ("invalid deployment policy at " + toJSON subject)
       (subject // { inherit subject body origin; }));
  contributions = node: user: apps:
    require (isList apps) ("expected a list of aspects on " + node)
      (map (unit node user) apps);
  machineUnits = concatLists (each (node: contributions node null) machines);
  userUnits = concatLists (each (node: byUser:
    require (hasAttr node machines && isAttrs byUser) ("invalid user scope on " + node)
      (concatLists (each (user: apps: require (label user)
        ("invalid account on " + node) (contributions node user apps)) byUser))) users);
  manual = concatLists (each (node: apps:
    require (label node && !(hasAttr node machines)) ("invalid external peer " + node)
      (contributions node null apps)) external);
  units = attrValues (index "app in scope" (u: toJSON u.subject) (machineUnits ++ userUnits ++ manual));
  sites = index "site on host" (u: u.node) (filter (u: u.body ? site) units);
  siteOf = node: sites.${parents.${node} or node}.body.site or null;
  storage = import ./lib/state.nix c units;
  state = storage.rows;
  sync = import ./lib/sync.nix c { inherit state manual; };
  mesh = import ./lib/mesh.nix c units;
  services = import ./lib/services.nix c { inherit units parents mesh; };
  backups = import ./lib/backups.nix c { inherit units state siteOf; };
  access = node: mesh.project node // {
    outgoing = filter (e: e.consumer.node == node) services.flows;
    sync = sync node;
  };
  project = node: _: access node // {
    root = storage.rootOf node;
    wholeHomes = storage.wholeOn node;
    parent = parents.${node} or null;
    guests = filter (g: parents.${g} == node) (attrNames guests);
    state = filter (s: s.node == node) state;
    offers = filter (p: p.provider.node == node) services.offers;
    incoming = filter (e: e.provider.node == node) services.flows;
    backups = filter (j: j.source == node) backups;
  };
  plan = { schema = 2; stage = "intent"; nodes = mapAttrs project machines;
    external = mapAttrs (name: _: access name) external; };
in
  require (hosts != {} && builtins.all label (attrNames hosts)) "missing or invalid hosts"
    (deepSeq [ parents units sites state services backups plan ] plan)
