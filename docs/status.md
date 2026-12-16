# Development status

The 31 seed assertions and example worked on real Nix. Commit 3411cf7 adds empty-scope collection, locked inputs, negative diagnostics and integration checks. All 51 pure assertions now pass. The reset check booted two disposable machines twice and verified declared directory/file contents and modes, and different undeclared-marker outcomes. The three-machine TLS test passed access, denial, no fallback, reconnect, revocation and public-listener checks. Next exercise storage and recovery. See README and docs/preservation.md for commands.
