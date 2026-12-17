c: units:
let
  inherit (builtins) all attrValues filter fromJSON isInt isList isString mapAttrs match;
  inherit (c) fields index require;
  dns = s: isString s && match "[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?" s != null;
  ipv4 = s:
    let octet = "(0|[1-9][0-9]{0,2})";
        parts = if isString s then match "${octet}[.]${octet}[.]${octet}[.]${octet}" s else null;
    in parts != null && all (x: fromJSON x < 256) parts;
  ports = node: xs:
    require (isList xs) ("invalid mesh ports on " + node)
    (map (x:
      let p = if isInt x then { from = x; to = x; } else fields node [ "from" "to" ] x;
      in require (c.positive (p.from or null) && isInt (p.to or null) && p.from <= p.to && p.to <= 65535)
        ("invalid mesh port range on " + node) p) xs);
  member = u:
    let
      inherit (u) node;
      m = fields node [ "address" "alias" "domain" "tcp" "udp" ] u.body.mesh;
      alias = m.alias or node;
      domain = m.domain or node;
    in require (u.user == null && dns node && dns alias && dns domain && ipv4 (m.address or null))
      ("invalid mesh membership on " + node)
      { inherit node; public = { inherit alias domain; inherit (m) address; };
        tcp = ports node (m.tcp or []); udp = ports node (m.udp or []); };
  members = index "mesh enrollment" (m: m.node) (map member (filter (u: u.body ? mesh) units));
  public = mapAttrs (_: m: m.public) members;
  unique = key: index ("mesh " + key) (m: m.${key}) (attrValues public);
in builtins.deepSeq (map unique [ "address" "domain" "alias" ]) {
  inherit members;
  project = node: if members ? ${node} then {
    mesh = members.${node}.public // {
      inherit (members.${node}) tcp udp;
      peers = builtins.removeAttrs public [ node ];
    };
  } else {};
}
