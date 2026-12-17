# Render one pinned TCP tunnel per approved edge. The deployment supplies
# credentials and an address for each end, never a second list of grants.
{ pkgs, node, bind, autostart ? true }:
let
  inherit (pkgs) lib;
  c = import ../lib/check.nix;
  protected = builtins.filter (edge: edge.requires.channel != "mesh");
  edges = map (edge: { inherit edge; client = false; }) (protected node.incoming) ++
          map (edge: { inherit edge; client = true; }) (protected node.outgoing);
  endpoint = item: item // { settings = bind item; };
  entries = map endpoint edges;
  unique = c.index "tunnel unit" (e: e.settings.name) entries;
  ports = c.index "tunnel port" (e: toString e.settings.port)
    (builtins.filter (e: !e.client) entries);
  render = { client, edge, settings }:
    let
      inherit (settings) name port key cert peerCert;
      unit = "yen-tls-" + name;
      directory = "/run/credentials/${unit}.service";
      path = p: c.validPath false p && builtins.match "/[a-zA-Z0-9._+@/-]+" p != null;
      config = pkgs.writeText "${unit}.conf" ''
        foreground = yes
        pid =
        [tunnel]
        client = ${if client then "yes" else "no"}
        accept = ${if client then "/run/${unit}/socket" else toString port}
        connect = ${if client then "${settings.host}:${toString port}" else "127.0.0.1:${toString edge.port}"}
        cert = ${directory}/cert
        key = ${directory}/key
        verifyPeer = yes
        requireCert = yes
        CAfile = ${directory}/peer
        sslVersionMin = TLSv1.3
        sslVersionMax = TLSv1.3
        curves = SecP384r1MLKEM1024
        ciphersuites = TLS_AES_256_GCM_SHA384
      '';
    in c.require (edge.protocol == "tcp" && edge.requires.channel == "authenticated-pq" &&
        c.label name && c.positive port && port <= 65535 && builtins.all path [ key cert peerCert ] &&
        (if client then c.label settings.host && c.label settings.account && settings.account != "root"
         else builtins.all (o: o.protocol != "tcp" || port < o.port || port > (o.endPort or o.port)) node.offers))
      ("unsupported tunnel or conflicting port for " + edge.name) {
      networking.firewall.allowedTCPPorts = lib.optional (!client) port;
      systemd.services.${unit} = {
        description = "Pinned TLS for ${edge.name}";
        after = [ "network.target" ];
        wantedBy = lib.optional autostart "multi-user.target";
        preStart = ''
          set -eo pipefail
          for file in "$CREDENTIALS_DIRECTORY/cert" "$CREDENTIALS_DIRECTORY/peer"; do
            test "$(${pkgs.gnugrep}/bin/grep -c 'BEGIN .*CERTIFICATE' "$file")" = 1
            ${pkgs.openssl}/bin/openssl x509 -in "$file" -text -noout |
              ${pkgs.gnugrep}/bin/grep -i 'Public Key Algorithm: ML-DSA-87'
          done
        '';
        serviceConfig = {
          DynamicUser = !client;
          LoadCredential = [ "key:${key}" "cert:${cert}" "peer:${peerCert}" ];
          ExecStart = "${pkgs.stunnel}/bin/stunnel ${config}";
          PrivateTmp = true;
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          UMask = "0077";
        } // lib.optionalAttrs client {
          User = settings.account;
          RuntimeDirectory = unit;
          RuntimeDirectoryMode = "0700";
        };
      };
    };
in builtins.deepSeq ports (lib.mkMerge (map render (builtins.attrValues unique)))
