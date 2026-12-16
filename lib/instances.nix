# Expand a shared Yen declaration before collection. Always number even
# a single instance, so growing the group never renames its first member.
{ prefix, count }: template:
let
  inherit (builtins) genList isAttrs isInt listToAttrs match stringLength;
  inherit (import ./check.nix) require;
  name = n: "${prefix}-${toString n}";
in
require (isInt count && count >= 0) "invalid instance count" (
  require (builtins.isString prefix && match "[a-z0-9]([a-z0-9-]*[a-z0-9])?" prefix != null &&
    stringLength (name count) <= 63) "invalid instance prefix" (
    require (isAttrs template) "expected an instance template" (
      listToAttrs (genList (i: { name = name (i + 1); value = template; }) count)
    )
  )
)
