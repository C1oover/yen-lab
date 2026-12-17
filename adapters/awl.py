"""Assemble the mutable AWL config on tmpfs from reviewed policy and runtime credentials."""
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import sys
import tempfile


def pin(name):
    value = (Path(policy["pinDir"]) / name).read_text().strip()
    if not re.fullmatch(r"[1-9A-HJ-NP-Za-km-z]{40,100}", value) or value in seen:
        sys.exit("Invalid or duplicate AWL public pin for " + name)
    seen.add(value)
    return value


policy = json.loads(Path(sys.argv[1]).read_text())
mesh = policy["mesh"]
seen = set()
identity = json.loads(Path(policy["identity"]).read_text())
if identity["peerId"] != pin(policy["name"]) or not identity["identity"]:
    sys.exit("AWL identity does not match local enrollment")
known = {}
bootstrap = list(policy["bootstrap"])
network = ipaddress.ip_interface(f'{mesh["address"]}/{policy["prefix"]}').network
for name, peer in mesh["peers"].items():
    peer_id = pin(name)
    known[peer_id] = dict(peerId=peer_id, name=peer["alias"], alias=peer["alias"],
                          domainName=peer["domain"], ipAddr=peer["address"],
                          confirmed=True, declined=False, weAllowUsingAsExitNode=False,
                          allowedUsingAsExitNode=False)
    if name in policy["endpoints"]:
        bootstrap.append(policy["endpoints"][name] + "/p2p/" + peer_id)
for peer in [mesh, *mesh["peers"].values()]:
    addr = ipaddress.ip_address(peer["address"])
    if addr not in network or addr in (network.network_address, network.broadcast_address):
        sys.exit("Invalid AWL overlay subnet")
if not bootstrap and not policy["defaultBootstrap"]:
    sys.exit("Set explicit bootstrap peers or pinned endpoints")

config = dict(
    version="", loggerLevel="info", httpListenAddress="127.0.0.1:8639",
    httpListenOnAdminHost=False,
    httpBasicAuth=dict(username="admin", password=secrets.token_urlsafe(32)),
    p2pNode=dict(peerId=identity["peerId"], identity=identity["identity"],
                 name=mesh["alias"], bootstrapPeers=bootstrap,
                 ignoreDefaultBootstrapPeers=not policy["defaultBootstrap"], listenAddresses=policy["listen"],
                 reconnectionIntervalSec=policy["reconnect"], autoAcceptAuthRequests=False,
                 useDedicatedConnForEachStream=False, parallelSendingStreamsCount=1),
    vpn=dict(disableVPNInterface=False, interfaceName=policy["interface"],
             ipNet=f'{mesh["address"]}/{policy["prefix"]}'),
    socks5=dict(listenerEnabled=policy["socks5"], proxyingEnabled=policy["socks5"],
                listenAddress="127.0.0.1:8080"),
    dns=dict(disableDNS=not policy["dns"], listenAddress="127.0.0.66:53"), knownPeers=known, blockedPeers={},
    update=dict(trayAutoCheckEnabled=False, trayAutoCheckInterval="8h"),
)
with tempfile.NamedTemporaryFile(mode="w", dir="/run/awl", delete=False) as out:
    json.dump(config, out)
os.replace(out.name, "/run/awl/config_awl.json")
