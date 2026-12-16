# Service boundary

An approved deployment supplies a scoped offer and a consumer request. The planner joins them by contract, rejects ambiguity and projects a workload edge at each endpoint. Placement alone grants nothing. Receiver activation is the revocation boundary. Roll out removals to receivers first. A disconnected receiver keeps its installed policy.

Run `nix build --no-link -L .#checks.x86_64-linux.service`. The test uses the real example edge to configure an isolated parent and guest role on a test VLAN, plus an unrelated peer. It pins runtime-generated, self-signed leaf certificates through the trusted test driver. The client key belongs to a dedicated account. Only mutual TLS serves the test protocol. A separate public HTTP listener grants no private access. A receiver specialisation compiled from the removed request drops the listener and firewall rule.

The pinned OpenSSL 3.5.9 supports SecP384r1MLKEM1024, ML-DSA-87 and TLS_AES_256_GCM_SHA384 directly. This small service fixture avoids requiring an IPsec topology or discovery service. The test checks the negotiated profile, denies a different certificate and plaintext, rejects weaker exchange and cipher choices, and exercises shutdown, reconnect and receiver activation.

This is a test-only TLS endpoint. Authentication uses PQ signatures alone. The fixture does not establish composite authentication, key rotation, rekey, arbitrary app confinement, real nested guest hosting or mesh routing. No production transport is exported. Evaluate strongSwan separately if network-layer routing is required. Public proxy ingress would require an explicit protected backend request.
