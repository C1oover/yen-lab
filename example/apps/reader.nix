{ yen, ... }: {
  yen.aspects.reader.resources.needs = [ (import ./search/_contract.nix) ];
}
