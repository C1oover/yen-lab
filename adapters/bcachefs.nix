# Translate one normalized row to requested per-inode options, without IO.
{ row, targets }:
let
  inherit (import ../lib/check.nix) label require;
  inherit (row) performance redundancy;
  set = key: option:
    if !(performance ? ${key}) then {} else
    let
      name = performance.${key};
      target = targets.${name} or null;
    in require (label target) "unbound placement ${name} for ${row.id}" { ${option} = target; };
  redundancyOptions =
    if redundancy == {} then {}
    else if redundancy ? copies then
      require (redundancy.copies <= 2) "untested copy count for ${row.id}" {
        data_replicas = redundancy.copies;
        erasure_code = 0;
      }
    else require (redundancy.parity == 1) "untested parity count for ${row.id}" {
      data_replicas = 2;
      erasure_code = 1;
    };
in
  set "write" "foreground_target" // set "rest" "background_target" //
  set "read" "promote_target" // redundancyOptions
