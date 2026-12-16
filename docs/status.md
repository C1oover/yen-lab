# Development status

The 31 seed assertions and example worked on real Nix. Commit 3411cf7 adds empty-scope collection, locked inputs, negative diagnostics and integration checks. All 51 pure assertions now pass. The reset check booted two disposable machines twice and verified declared directory/file contents and modes, and different undeclared-marker outcomes. Next test protected service access and revocation. See README and docs/preservation.md for commands.
