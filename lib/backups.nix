c: { units, state, siteOf }:
let
  inherit (builtins) attrValues concatMap filter foldl' hashString length sort toJSON;
  inherit (c) fields index label require;
  # A deployment may publish its own repository or bind an external one.
  target = u:
    let x = fields u.app [ "id" "externalSite" ] u.body.vault;
        external = x ? externalSite;
        site = x.externalSite or (siteOf u.node);
    in require (label (x.id or null) && label site) ("missing vault ID or site at " + u.app)
       {
         inherit (x) id;
         offeredBy = u.origin;
         inherit site;
         uploader = if external then u.node else null;
         receiver = if external then null else u.subject;
       };
  vaults = attrValues (index "vault" (v: v.id)
    (map target (filter (u: u.body ? vault) units)));
  choose = row:
    let
      source = siteOf row.node;
      candidates = filter (v: v.site != source &&
        (v.uploader == null || v.uploader == row.node)) vaults;
      score = v: hashString "sha256" (toJSON [ row.id v.id ]);
      better = a: b: if score a == score b then a.id < b.id else score a > score b;
      chosen = foldl' (acc: v:
        if length acc >= row.backups || builtins.any (a: a.site == v.site) acc
        then acc else acc ++ [ v ]) [] (sort better candidates);
    in require (label source && length chosen == row.backups)
       ("insufficient independent sites or missing source site for " + row.id)
       (map (v: {
         source = row.node;
         stateId = row.id;
         requestedBy = row.origin;
         destination = v;
         protection = "source-encrypted";
         status = "planned";
       }) chosen);
in
  builtins.deepSeq vaults (concatMap choose (filter (r: r.backups > 0) state))
