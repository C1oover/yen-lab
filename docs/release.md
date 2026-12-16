# Boundaries and release checks

The draft stops after collection, resolution and per-machine projection. The following are acceptance criteria for adding renderers.

## Trust

Use a reviewed, authenticated configuration revision and trusted evaluation/build path. A compromised machine can report arbitrary local state and use its own authorized access. Never accept peer-supplied grants, generated policy from an untrusted builder or untrusted runtime labels as proof of identity. Keep private keys, provider credentials and plaintext out of Nix values, logs and the store.

## Storage

1. Check native backing, resolve accounts and actual home paths, and recheck all overlaps. Treat dynamic service identities through their service manager's state mechanism.
2. Map reset-root state to Preservation, leaving storage layout to the host. A whole home covers child mounts only. Keep child classifications, snapshot needs and backup exclusions.
3. Apply and verify storage policy on the backing path. Reject unsupported mandatory redundancy, incompatible nesting and unsafe cross-filesystem assumptions. A guest disk image may limit the host to image-level policy.
4. Plan snapshots and their retention explicitly. Distinguish application-consistent exports from filesystem snapshots. Refuse an export that silently includes local-only descendants.
5. For backups, verify writer scope, recipients, historical retention, capacity and independent recovery. Create any necessary upload flow from the chosen job before final service resolution. Validate a restore before retiring a prior copy. Treat availability, freshness and integrity as separate observations.

## Network and workloads

A trusted request grants only the declared service. Validate the compiled access on both ends. Deployment must bind the subject to an enforceable identity and the peer to a pinned credential. A shared IP cannot distinguish arbitrary apps. If enforcement is unavailable, reject the requested granularity. Do not silently widen access to the machine.

A mandatory crypto profile must cover peer authentication, key exchange, bulk protection, rekey and refusal of fallback. Discovery and carrier selection grant no application access. A local guest path may shorten the transport while retaining both endpoint identities. Default deny direct ingress and egress, including alternative interfaces, IPv6 and DNS paths.

App isolation is a design test only. Move the same app to a separate guest in a fixture and change its placement. Its required state and contracts should follow. The new placement must have no ambient Internet, host shares, device access or unrelated credentials. A shared app group shares the privileges of that boundary unless a finer mechanism is demonstrated.

## Release gate

- Run the Nix and Yen checks in the README on a recorded pair of compatible revisions. Commit a reviewed example lockfile. Test an update against the same expected projections.
- Validate scope and provenance handling for diamonds, multiple users, reused aspects and guest placement. Add a check for missing entire scopes, including places without explicit resources.
- Diff effective new readers, renamed datasets, changed destinations, new ports and guest identity recipients. Require explicit review of expansions. Ensure a renderer cannot be enabled on an unresolved plan.
- Test reboot, restore, loss of a vault, unsupported crypto, key rotation and rollback on disposable machines. Verify runtime denial when the protected channel is down.
- Publish with an intentional license, documented compatibility, versioned schema and migration notes. Keep personal installations, data and key material outside the release.
