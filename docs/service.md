# Service boundary

An approved deployment supplies a scoped offer and a consumer request. The planner joins them by contract, rejects ambiguity and projects an application request at each endpoint. Placement alone grants nothing. Receiver activation is the revocation boundary. Roll out removals to receivers first. A disconnected receiver keeps its installed policy.

Run `nix build --no-link -L .#checks.x86_64-linux.service`. The test uses the real example edge to configure an isolated parent and guest role on a test VLAN, plus an unrelated peer. It pins runtime-generated, self-signed leaf certificates through the trusted test driver. The client key belongs to a dedicated account. The synthetic nginx backend listens on loopback at the declared port. Stunnel 5.80 exposes only mutual TLS on the test VLAN. Both peers must fail to reach the original socket directly while the backend still answers locally, including during transport loss and after revocation. A separate public HTTP listener grants no private access. A receiver specialisation compiled from the removed request drops the listener and firewall rule.

TLS 1.3 does not require hybrid key exchange. A loopback control in the same VM negotiates plain P-384 and hybrid P-384 plus ML-KEM-1024 separately, both with TLS 1.3, the same ML-DSA-87 certificate and AES-256-GCM. The protected listener accepts only the hybrid exchange. Check the negotiated group separately from the cipher and signature.

The pinned OpenSSL 3.5.9 supports SecP384r1MLKEM1024, ML-DSA-87 and TLS_AES_256_GCM_SHA384 directly. This small service fixture avoids requiring an IPsec topology or discovery service. The test checks the negotiated profile, denies a different certificate and plaintext, rejects weaker exchange, signature and cipher choices, and exercises shutdown, reconnect and receiver activation.

This is a test-only TLS endpoint. Authentication uses PQ signatures alone. The fixture does not establish composite authentication, key rotation, rekey, arbitrary app confinement, real nested guest hosting or mesh routing. No production transport is exported. Evaluate strongSwan separately if network-layer routing is required. Public proxy ingress would require an explicit protected backend request.

## Experimental adapter

Use `config = resources.lib.experimental.tls { inherit pkgs node; bind = ...; };` in a NixOS module. See [the executable fixture](../tests/service.nix). The function `bind { edge, client }` supplies a unique local name, dedicated tunnel port and absolute runtime paths `cert`, `key`, `peerCert`. The client also supplies a server host and a dedicated account. Provision a separate verified leaf pin per peer and scope. No private material enters evaluation. Only a selected incoming edge opens a TCP port. Keep the actual backend bound to loopback. Review the host firewall and local reachability separately.

The client connects through `/run/yen-tls-<name>/socket`. Any process using that account can use the socket. Services receive keys through systemd credentials. Restart after rotating credentials. Removing a request and building the receiver is insufficient until the updated configuration is activated. Confirm the listener and credentials are retired and test access using the old client. Keep these experimental tunnels on isolated networks.
