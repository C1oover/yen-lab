c: units:
let
  inherit (builtins) all attrNames concatMap elem filter isInt isString
    length stringLength substring toJSON;
  inherit (c) each fields index label positive require validPath;
  # A home or root policy is a local contribution, with a single writer.
  homes = index "home policy" (u: toJSON [ u.node u.user ])
    (filter (u: u.body ? home) units);
  roots = index "root policy" (u: u.node) (filter (u: u.body ? root) units);
  rootOf = node: roots.${node}.body.root or "persistent";
  wholeOn = node: map (u: u.user) (filter (u: u.node == node && u.body.home == "whole")
    (builtins.attrValues homes));
  normalize = u: key: raw:
    let
      x = fields (u.app + "." + key)
        [ "path" "kind" "owner" "group" "mode" "dataset" "class"
          "sync" "backups" "performance" "redundancy" ]
        (if isString raw then { path = raw; } else raw);
      inherit (u) node user app;
      id = toJSON [ node user app key ];
      home = homes.${toJSON [ node user ]}.body.home or "granular";
      root = rootOf node;
      kind = x.kind or "directory";
      owner = x.owner or (if user != null then user else u.body.runAs or "root");
      group = x.group or null;
      mode = x.mode or (if kind == "file" then "0600" else "0700");
      class = x.class or "private";
      dataset = x.dataset or null;
      sync = x.sync or null;
      backups = x.backups or 0;
      performance = fields id [ "write" "rest" "read" ] (x.performance or {});
      redundancy = fields id [ "copies" "parity" ] (x.redundancy or {});
      placement =
        if root == "persistent" || home == "native" then "native"
        else if home == "whole" then "home"
        else "bind";
      path = x.path or null;
    in
      require (label key && validPath (user != null) path) ("invalid path or name " + id)
      (require (elem kind [ "directory" "file" ] && label owner &&
          (group == null || label group) && isString mode &&
          builtins.match "0[0-7][0-7][0-7]" mode != null)
        ("invalid permissions or kind " + id)
      (require (elem class [ "private" "local" ] &&
          (dataset == null || c.contract dataset) && isInt backups && backups >= 0 &&
          (sync == null || (elem sync [ "ro" "rw" ] && dataset != null &&
            kind == "directory" && class == "private")) &&
          (class != "local" || backups == 0))
        ("invalid data policy or export of local data " + id)
      (require (all label (builtins.attrValues performance) &&
          length (attrNames redundancy) <= 1 && all positive (builtins.attrValues redundancy))
        ("invalid placement or redundancy " + id)
      {
        inherit (u) origin; inherit id node user app key path kind owner group mode class dataset
          sync backups performance redundancy placement;
      })));
  rows = concatMap (u: each (normalize u) (u.body.state or {})) units;
  below = a: b: substring 0 (stringLength a + 1) b == a + "/";
  conflict = a: b: a.id != b.id && a.node == b.node && a.user == b.user &&
    (a.path == b.path || below a.path b.path);
  checked = a:
    let overlaps = filter (conflict a) rows;
    in require (overlaps == [])
    ("overlapping state at " + a.id + " and " + (builtins.head overlaps).id) a;
in
  builtins.deepSeq [ homes roots ] {
    inherit rootOf wholeOn;
    rows = map checked rows;
  }
