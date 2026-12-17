# Workspace recovery slice

A standalone consumer of Yen resources. It adapts the Fish history and settings directories, Zed state directories and home-relative notes vault from an existing desktop configuration. All identities, peers, keys, files and storage are synthetic. Fish runs in the test. Zed and the notes GUI are represented by their data paths only. No desktop, plugins, scripts, agents or personal secrets are imported.

## Composition

- The writer selects a shared workspace aspect. Each app owns its declarations. The machine selects reset behavior and declares one external storage site.
- The mobile peer is enrolled independently as a reader. A second guest simulates a manually configured Syncthing device. It receives ordinary note data. Private pairing state has a separate local-only path.
- The desktop requests exactly one independent history job for the vault. A third guest simulates a remote append-only HTTPS repository. Its repository password lives only for the test. Never use these bootstrap procedures for real data.
- The desktop uses ext4 under Preservation. It needs no device placement backend. Network keys are generated at runtime. Both transports remain experimental and below the production crypto profile.

Run from this repository with Nix flakes and an x86_64-linux KVM builder.

```sh
nix eval --json .#plan.nodes.desk
nix eval --json .#plan.external.mobile
nix flake check --no-update-lock-file --show-trace -L
nix log .#checks.x86_64-linux.workspace
```

The check boots three disposable guests. It verifies mount ownership and a real Fish universal variable, cold-boots the desktop, checks for disappearance of scratch and survival of its sync identity, then sends a second note. It saves one snapshot, propagates deletion of a note to the reader and restores the original content into a separate verification directory. The active folder remains deleted.

## Development

The framework is a pinned local Git input because it has not been published. The consumer lock follows that revision's Yen, std, Nixpkgs and Preservation dependencies. For another checkout, update the local URL and revision in flake.nix and run `nix flake lock`. Review the lock diff before building. This checkout and its relative file layout are independent of the framework's code. No system switch or live device is required.
