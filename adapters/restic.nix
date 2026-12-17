# Bind one planned job to an HTTPS REST repository, without credentials.
{ job, rows, external ? {} }:
let
  inherit (import ../lib/check.nix) fields label positive require validPath;
  selected = builtins.filter (s: s.id == job.stateId && s.node == job.source) rows;
  row = builtins.head selected;
  vault = job.destination;
  remote = vault.receiver == null;
  endpoint = if remote then fields "external REST endpoint" [ "host" "port" ]
    (external.${vault.id} or {}) else { host = vault.receiver.node; port = 9090; };
  port = endpoint.port or 443;
in
  require (builtins.length selected == 1 && row.class == "private" && row.backups > 0 &&
    validPath false row.path && job.protection == "source-encrypted" &&
    label vault.id && label (endpoint.host or null) && positive port && port <= 65535 &&
    (!remote || vault.uploader == job.source))
    "invalid or unbound backup job for ${job.stateId}" {
      inherit (row) path;
      repository = "rest:https://${endpoint.host}:${toString port}/${vault.id}/";
    }
