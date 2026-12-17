# Dry-run projection. Supply only the selected machine and its local accounts.
{ node, users, backing ? "/persist", durableHomes ? [] }:
let
  c = import ../lib/check.nix;
  inherit (builtins) all any deepSeq elem filter head stringLength substring;
  inherit (c) require;
  # Paths here are consumed by mount units and tmpfiles. Reject specifiers,
  # globs and escaping instead of interpreting them in a second language.
  absolute = path: c.validPath false path &&
    builtins.match "/[a-zA-Z0-9._+@/-]+" path != null;
  account = name: users.${name} or (throw "resources: missing account ${name}");
  homeOf = name: let path = (account name).home or null;
    in require (absolute path) "invalid effective home for ${name}" path;
  groupOf = user: let group = (account user).group or null;
    in require (c.label group) "missing primary group for ${user}" group;
  reset = node.root == "reset";
  effective = s:
    let
      path = if s.user == null then s.path else "${homeOf s.user}/${s.path}";
      group = if s.group == null then groupOf s.owner else s.group;
    in require (absolute path && users ? ${s.owner}) "invalid effective path or owner for ${s.id}"
      (require (!reset || s.placement != "native" || elem (homeOf s.user) durableHomes)
        "unverified native home for ${s.id}" (s // { inherit path group; }));
  rows = map effective node.state;
  whole = map (user: {
    id = "whole home of ${user}";
    path = homeOf user;
    owner = user;
    group = groupOf user;
    mode = "0700";
    kind = "directory";
  }) node.wholeHomes;
  inside = parent: path: path == parent || substring 0 (stringLength parent + 1) path == parent + "/";
  overlap = a: b: inside a b || inside b a;
  check = a: others:
    let conflicts = filter (b: b.id != a.id && overlap a.path b.path) others;
    in require (conflicts == []) "effective path collision between ${a.id} and ${(head conflicts).id}" true;
  valid = all (s: check s rows) rows && all (h: check h whole &&
    check h (filter (s: s.user != h.owner) rows)) whole;
  binds = if reset then whole ++ filter (s: s.placement == "bind") rows else [];
  # Preserve granular entries relative to their account. Preservation creates
  # writable ancestors for user entries, including on the first reset boot.
  scoped = s: (s.user or null) != null;
  grouped = builtins.groupBy (s: s.user) (filter scoped binds);
  entries = selected:
    let ofKind = kind: map (s: {
      ${kind} = s.path;
      user = s.owner;
      inherit (s) group mode;
    }) (filter (s: s.kind == kind) selected);
    in { directories = ofKind "directory"; files = ofKind "file"; };
  relative = user: selected:
    let home = homeOf user;
    in { inherit home; } // entries (map (s: s // {
      path = substring (stringLength home + 1) (-1) s.path;
    }) selected);
  projection = {
    inherit rows;
    preservation = if binds == [] then { enable = false; } else {
      enable = true;
      preserveAt.${backing} = entries (filter (s: !(scoped s)) binds) // {
        users = builtins.mapAttrs relative grouped;
      };
    };
  };
in
  require (valid && absolute backing && (!reset ||
    !(any (s: overlap s.path backing) (rows ++ whole)))) "unsafe preservation backing"
    (deepSeq projection projection)
