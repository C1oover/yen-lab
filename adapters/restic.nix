# Internal fixture adapter. Bind one planned job to its effective source.
# Runtime credentials and repository trust are supplied by the test guests.
{ job, rows }:
let
  inherit (import ../lib/check.nix) require;
  selected = builtins.filter (s: s.id == job.stateId && s.node == job.source) rows;
  row = builtins.head selected;
  vault = job.destination;
in
  require (builtins.length selected == 1 && row.class == "private" && row.backups > 0 &&
    job.protection == "source-encrypted" && vault.receiver != null)
    "invalid internal backup job for ${job.stateId}" {
      inherit (row) path;
      repository = "rest:https://${vault.receiver.node}:9090/${vault.id}/";
    }
