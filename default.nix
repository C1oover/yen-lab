# Entry point for the generated facts from the Yen adapter. No Nixpkgs or I/O.
facts:
let
  c = import ./lib/check.nix;
  inherit (builtins) attrNames attrValues concatLists deepSeq elem
    filter hasAttr isAttrs isList mapAttrs toJSON;
  inherit (c) each fields index label require;
  input = fields "generated facts" [ "hosts" "guests" "users" ] facts;
  hosts = input.hosts or {};
  guests = input.guests or {};
  users = input.users or {};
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
      body = fields app [ "site" "root" "home" "runAs" "state" "needs" "offers" "vault" ] entry.body;
      system = user == null;
    in require (label app) ("invalid aspect name on " + node)
    (require ((!(body ? site) || (system && hasAttr node hosts && label body.site)) &&
        (!(body ? root) || (system && elem body.root [ "persistent" "reset" ])) &&
        (!(body ? home) || (!system && elem body.home [ "whole" "granular" "native" ])) &&
        (!(body ? runAs) || (system && label body.runAs)) &&
        isAttrs (body.state or {}) && isAttrs (body.offers or {}) && isList (body.needs or []))
       ("invalid deployment policy at " + toJSON subject)
       (subject // { inherit subject body; origin = entry.origin or app; }));
  machineUnits = concatLists (each (node: apps: map (unit node null) apps) machines);
  userUnits = concatLists (each (node: byUser:
    require (hasAttr node machines) ("user without a machine " + node)
      (concatLists (each (user: apps: require (label user)
        ("invalid account on " + node) (map (unit node user) apps)) byUser))) users);
  units = attrValues (index "app in scope" (u: toJSON u.subject) (machineUnits ++ userUnits));
  sites = index "site on host" (u: u.node) (filter (u: u.body ? site) units);
  siteOf = node: sites.${parents.${node} or node}.body.site or null;
  storage = import ./lib/state.nix c units;
  state = storage.rows;
  services = import ./lib/services.nix c units;
  backups = import ./lib/backups.nix c { inherit units state siteOf; };
  project = node: _: {
    root = storage.rootOf node;
    wholeHomes = storage.wholeOn node;
    parent = parents.${node} or null;
    guests = filter (g: parents.${g} == node) (attrNames guests);
    state = filter (s: s.node == node) state;
    offers = filter (p: p.provider.node == node) services.offers;
    incoming = filter (e: e.provider.node == node) services.flows;
    outgoing = filter (e: e.consumer.node == node) services.flows;
    backups = filter (j: j.source == node) backups;
  };
  plan = { schema = 1; stage = "intent"; nodes = mapAttrs project machines; };
in
  require (hosts != {} && builtins.all label (attrNames hosts)) "missing or invalid hosts"
    (deepSeq [ parents units sites state services backups plan ] plan)
