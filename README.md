# Yen resources

This is a framework. Consumers supply the systems and decide what to build and activate. All concrete declarations here are synthetic examples or tests.

The [lab branch](https://github.com/C1oover/yen-lab/tree/lab) contains a separate consumer with its own flake and commit history. It pins a framework revision from this branch. See its [runtime checks](https://github.com/C1oover/yen-lab/blob/lab/STATUS.md) for what has been built and tested. Keep machine-specific changes on that branch.

Declare state, service contracts and backup intent beside the feature that needs them. Select aspects locally with Yen. A pure Nix resolver derives ownership, placement and directed service edges. No central inventory is required.

```nix
_: {
  yen.aspects.editor.resources.state = {
    settings = ".config/zed";
    data = ".local/share/zed";
  };
}
```

See the [example](example) for user selection, a placed guest, one search request and two off-site backup candidates. [Declarations](docs/declarations.md) describes defaults and conflicts. The [release gates](docs/release.md) distinguish intent from runtime guarantees.

## API

- Import `yenModules.resources` alongside `std.modules.all`. The bridge collects selected host, guest, user and manually enrolled external scopes via `yen.reduce.elements`. Consume `resourceFacts` only after checking `yen.ok`. See [flake.nix](flake.nix) and [example/base.nix](example/base.nix).
- `lib.resolve facts` (also `import ./default.nix`) returns schema 2 with `stage = "intent"`. Give renderers only the relevant `nodes.<name>`. Keep the overall graph in trusted evaluation. The resolver uses builtins alone.
- `plan`, `integration` and `tests` exercise synthetic deployments. Backup proposals and requested channels carry no evidence of protection.

See [reset and Preservation](docs/preservation.md) for the dry-run projection and nested VM test. Full flake checks require a KVM-capable NixOS test builder.

[Service verification](docs/service.md) covers the test-only mutual TLS profile and receiver revocation.

[Mesh access](docs/mesh.md) covers opt-in node grants, manual peers and the experimental Anywherelanix adapter.

[Storage policy](docs/storage.md) covers the host-selected bcachefs module and read-only snapshots.

[Sharing](docs/sync.md) covers manual peers and the experimental Syncthing backend.

[Recovery](docs/backup.md) covers encrypted upload and independent restore on a synthetic repository.

[Aspect composition](docs/workloads.md) covers independently enrolled machines. See the [synthetic fixture](tests/fixtures/replicas.nix).

[Distributed builds](docs/builders.md) uses Yen std and Nix to build for a separate client.

Use the [status](docs/status.md) and [work queue](docs/todo.md) to review evidence and release blockers. Experimental transport and backup adapters are for synthetic deployments only.

## Development

Use Nix with flakes and nix-command. The pure checks work offline without flake inputs. Development shell and builds target x86_64-linux.

```sh
nix-instantiate --eval --strict --json tests/default.nix
nix develop --command bash tests/diagnostics.sh
nix eval --json .#tests
nix eval --json .#integration
nix eval --json .#plan.nodes.studio
nix flake check --no-update-lock-file --show-trace -L
```

For a single target use `nix build --no-link -L .#checks.x86_64-linux.reset`. Substitute `sync`, `service`, `storage`, `backup`, `instances` or `builders` for the other VM cases. Use `nix log .#checks.x86_64-linux.reset` for the builder log. Nix may reuse previously built tests. The `pure` and `yen` targets produce JSON reports. Run `nix develop` for jq, Git, nixfmt, deadnix and statix.

Nix warns about custom outputs such as `tests` and `plan`. The standard `checks` output forces the pure results, the Yen integration assertions and the synthetic plan before building the reports.

Tested with Nix 2.35.6. Core and std use vic/yen at `eeaf17e73672bb7f92147fa57696b474ec17bf3d`, with std loaded from `dir=std`. Nixpkgs uses the 082643466abd release archive. See [flake.lock](flake.lock) for hashes. Update both Yen URLs together, review the lock diff and compare the example plan before and after. The [sink](https://yen.oeiuwq.com/behavior/sinks-and-reducers/) and [guest](https://yen.oeiuwq.com/recipes/guests-and-cross-host/) contracts are confined to [the bridge](adapters/yen.nix).
