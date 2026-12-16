let
  inherit (builtins) all attrNames elem filter foldl' hasAttr isAttrs
    isInt isString match toJSON;
  require = ok: why: result: if ok then result else throw ("resources: " + why);
  # Only describe the two competing claims. Never dump a declaration body.
  indexWith = describe: what: key: xs: foldl' (acc: x:
    let k = key x;
    in require (!(hasAttr k acc))
      ("duplicate " + what + " " + k + describe acc.${k} x)
      (acc // { ${k} = x; })) {} xs;
in {
  inherit require indexWith;
  label = x: isString x && match "[a-zA-Z0-9_][a-zA-Z0-9_.-]*" x != null;
  contract = x: isString x && match "[a-zA-Z0-9_][a-zA-Z0-9_.-]*/[a-zA-Z0-9_][a-zA-Z0-9_.-]*" x != null;
  positive = x: isInt x && x > 0;
  fields = where: allowed: x:
    require (isAttrs x) ("expected a set at " + where)
      (let extra = filter (k: !(elem k allowed)) (attrNames x);
       in require (extra == []) ("unknown fields at " + where + " " + toJSON extra) x);
  each = f: x: map (k: f k x.${k}) (attrNames x);
  # listToAttrs alone would silently retain one of two claims.
  index = indexWith (_: _: "");
  validPath = relative: p:
    isString p && (builtins.substring 0 1 p == "/") != relative &&
    match "/?[^/]+(/[^/]+)*" p != null &&
    all (part: !(elem part [ "." ".." ])) (filter isString (builtins.split "/" p)) &&
    match ".*[[:cntrl:]].*" p == null;
}
