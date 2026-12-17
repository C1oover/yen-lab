# Composing applications and machines

Use native Yen selection. The shared aspect can live next to the applications. Each machine selects it independently in its own file. See [the common aspect](../tests/fixtures/replicas.nix), [east](../tests/fixtures/east.nix) and [west](../tests/fixtures/west.nix).

```nix
{ yen, ... }: {
  yen.aspects.desktop.use = [ yen.aspects.editor yen.aspects.helper ];
  yen.user.lee.use = [ yen.aspects.desktop ];
  yen.guest.child = { on = yen.host.box; users = [ yen.user.lee ]; };
}
```

A guest is a machine with a parent, users, services and independent identity. It may host several applications. Placing an application in a guest can preserve the user context. A relative path still resolves under that user's home there. A system service uses absolute paths. Moving data between machines or accounts needs explicit migration.

Schema 2 removes the experimental workload scope and ordinal instance helper. Replace group membership with aspect `use` and give each deployment a stable local name. Grouping by itself cannot enforce isolation. If an execution backend needs a security boundary it must supply and verify it explicitly.

Run `nix eval --json .#integration` for user placement on both host and guest. The `instances` check compares test derivations from independent declarations and boots the same artifact twice with separate persistent state. Never clone enrolled identities.
