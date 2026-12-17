# Explicit sharing and manual peers

A dataset name groups related content. Only a separate `sync` declaration grants plaintext access. An external device has its own local Yen declaration and no NixOS target. Only service requests and explicit shares are accepted. Enrollment remains a separate trusted step.

```nix
{ yen, ... }: {
  yen = {
    aspects.notes.resources.state.vault = {
      path = "vault";
      dataset = "notes/shared";
      sync = "rw";
    };
    external.mobile.use = [ yen.aspects.mobile ];
    aspects.mobile.resources = {
      shares."notes/shared" = "ro";
      needs = [ "catalog/search" ];
    };
  };
}
```

Select the notes aspect on a user. Inspect `plan.external.mobile` for the manual peer's view. Phone setup, secrets and deployment never come from the peer. Pair reviewed device IDs separately. An unmanaged device can retain plaintext after revocation.

## Experimental Syncthing adapter

```nix
imports = [ (resources.lib.experimental.syncthing {
  inherit node;
  rows = projection.rows;
  user = "writer";
  group = "users";
  home = "/var/lib/notes-sync";
  peers.mobile = { idFile = "/run/pins/mobile"; address = "tcp://mobile:22000"; };
}) ];
```

Use a dedicated non-root account, pre-existing folders and a private persistent service home. Run `syncthing generate --home=/var/lib/notes-sync` as that account once. Verify the public device IDs out of band and provision each pin file. The adapter owns the entire config.xml and replaces it on each start. Never point it at a personal Syncthing installation. The GUI, discovery, relays and NAT traversal are disabled. The listener defaults to loopback. Provision inbound routing separately. Restart after pin changes.

Two writers use bidirectional sync. One writer with readers uses send-only at the writer and receive-only at readers. A reader can change its own local files. Mixed multiple writers plus readers are rejected by the adapter. One account per node and one binding per dataset per node. A local-only path cannot sync. Review every added peer. Stop the service and revoke pins on remaining endpoints when removing access.

The test uses isolated guests and Syncthing 2.2.0. Native negotiation observed TLS 1.3 with AES-128-GCM and ordinary device certificates. This does **not** meet the production profile. Keep this adapter in isolated tests until protected carriage and identity requirements are satisfied. Sync can propagate deletion. Enable independent backup history on one chosen writer if needed. No sync peer counts as a verified backup.
