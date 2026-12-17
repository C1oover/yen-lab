# Development status

Start with [the consumer guide](README.md) and [remaining work](TODO.md). The framework pin is 750edb7. Keep this unpublished consumer separate. Use only synthetic lab data.

## Verified on x86_64-linux

| Level | Evidence |
| --- | --- |
| Evaluation | Six default NixOS systems, separate GPU and licensed profiles, and a second Yen selection with thirteen media grants. Niri validated both KDL configurations. |
| Build | Athena and Artemis system closures plus Pi, cfingress, FoundryVTT and Home Assistant runners. The default Foundry guest contains state and network policy only. The licensed package is confined to the separate evaluation profile. |
| Boot | Three network test machines. A separate offline Home Assistant QEMU microVM reached HTTP 8123 twice and preserved the identity across a cold start. |
| Mesh runtime | AWL 0.17.0 TUN and peer pins. Pi reached TCP 5000 and 8081 and a UDP range on Athena. The separately enrolled Artemis was denied. Both reached 22. Broad firewall allowances did not open direct access. A separate public echo endpoint was reachable. Switching Athena to the revoked configuration terminated access without a sender rebuild. |
| Enrollment | Disposable age recipients and encrypted AWL identities. Upstream agenix-rekey helpers and agenix installation, wrong recipients, non-root denial, replacement of the age recipient, restart and duplicate pin refusal. No real master key, external authority or production enrollment. |
| Names and local proxy | Static .awl names, direct and system DNS with systemd-resolved, SOCKS listener and non-root denial. No exit-node or Internet forwarding test. |
| Recovery | Separate workspace fixture with Fish, reset, read-only Syncthing replica, synchronized deletion and independent Restic restore. |

The mesh test runs selected contracts against echo services. The appliance test omits network hardware and does not start AWL. Neither test runs the complete Athena bridge or demonstrates a working desktop, live inference, Foundry sessions, external ingress, physical radios or production cryptography. The full uploaded configuration has not been migrated. The local Git URL belongs to this consumer only.
