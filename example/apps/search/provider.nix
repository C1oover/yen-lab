{ yen, ... }: {
  yen.aspects.search.resources.offers.${import ./_contract.nix} = 5000;
}
