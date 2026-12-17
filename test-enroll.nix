# Runs only inside the disposable VM. The offline throwaway daemon uses loopback.
{ pkgs, awl, name, inputs, root ? "/run/enroll" }:
let
  # The test authority lives for one boot. Real rekeying belongs off the target.
  target = inputs.nixpkgs.lib.nixosSystem {
    system = pkgs.stdenv.hostPlatform.system;
    modules = [ (import ./secrets.nix {
      inherit inputs;
      inherit root;
      rekey = {
        masterIdentities = [ "${root}/authority" ];
        hostPubkey = "${root}/recipient.pub";
        localStorageDir = "/run/rekeyed";
        ciphertext = "${root}/master.age";
      };
    }) ];
  };
  tools = import (inputs.rekey + "/nix/lib.nix") {
    inherit pkgs;
    userFlake = inputs.self;
    nodes = { inherit target; };
    agePackage = p: p.age;
  };
  init = pkgs.writeText "offline.json" (builtins.toJSON {
    p2pNode = {
      bootstrapPeers = [ "/ip4/127.0.0.1/tcp/9/p2p/12D3KooWJMUjt9b5T1umzgzjLv5yG2ViuuF4qjmN65tsRXZGS1p8" ];
      ignoreDefaultBootstrapPeers = true;
      listenAddresses = [ "/ip4/127.0.0.1/tcp/0" ];
    };
    httpListenAddress = "127.0.0.1:8639";
    httpListenOnAdminHost = false;
    vpn.disableVPNInterface = true;
    dns.disableDNS = true;
    socks5 = { listenerEnabled = false; proxyingEnabled = false; };
  });
in pkgs.writeShellScript "enroll" ''
  set -euo pipefail
  umask 077
  export PATH=${pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.age pkgs.jq ]}
  mkdir -p ${root}/pins
  cd ${root}
  test ! -s identity.age || exit 0
  tmp=$(mktemp -d /run/.seed.XXXXXX)
  trap 'rm -rf "$tmp"' EXIT
  cp ${init} "$tmp/config_awl.json"
  chmod 600 "$tmp/config_awl.json"
  AWL_DATA_DIR="$tmp" ${awl}/bin/awl > "$tmp/log" 2>&1 &
  pid=$!
  for _ in {1..100}; do
    jq -e '.p2pNode | (.identity | length) > 0 and (.peerId | length) > 0' "$tmp/config_awl.json" >/dev/null 2>&1 && break
    sleep .1
  done
  kill "$pid" || true
  wait "$pid" || true
  age-keygen -o recipient 2>/dev/null
  age-keygen -y recipient > recipient.pub
  jq -er '.p2pNode.peerId | select(length > 0)' "$tmp/config_awl.json" > pins/${name}
  age-keygen -o authority 2>/dev/null
  jq -ec '.p2pNode | {peerId, identity}' "$tmp/config_awl.json" | ${tools.ageMasterEncrypt} -o master.age
  ${tools.ageMasterDecrypt} master.age | ${tools.ageHostEncrypt target} -o "$tmp/cipher"
  if age -d -i recipient master.age >/dev/null 2>&1; then exit 1; fi
  if age -d -i authority "$tmp/cipher" >/dev/null 2>&1; then exit 1; fi
  rm authority
  mv "$tmp/cipher" identity.age
''
