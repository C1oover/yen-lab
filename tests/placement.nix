let
  translate = import ../adapters/bcachefs.nix;
  project = performance: redundancy: translate {
    targets = { fast = "tier1"; bulk = "tier2"; };
    row = { inherit performance redundancy; id = "synthetic"; };
  };
  rejects = x: !(builtins.tryEval (builtins.deepSeq x true)).success;
in {
  noImplicitPolicy = project {} {} == {};
  storageLabels = project { write = "fast"; read = "fast"; rest = "bulk"; } {} == {
    foreground_target = "tier1"; background_target = "tier2"; promote_target = "tier1";
  };
  missingTarget = rejects (project { read = "unknown"; } {});
  unsupportedParity = rejects (project {} { parity = 2; });
  unsupportedCopies = rejects (project {} { copies = 4; });
}
