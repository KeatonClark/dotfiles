{
  cfg,
  config,
  pkgs,
  ...
}:
let
  hostName = config.networking.hostName;
  domain = config.networking.domain;
in
{
  services.resolved.enable = false;

  services.unbound = {
    enable = true;

    settings = {
      server = {
        interface = [ "127.0.0.1" ];
        port = 5453;

        module-config = "\"respip validator iterator\"";

        tls-cert-bundle = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";

        qname-minimisation = true;
        hide-identity = true;
        hide-version = true;
      };

      forward-zone = [
        {
          name = ".";
          forward-tls-upstream = true;

          forward-addr = [
            "9.9.9.9@853#dns.quad9.net"
            "149.112.112.112@853#dns.quad9.net"
          ];
        }
      ];

      rpz = [
        {
          name = "hagezi";
          url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/rpz/pro.txt";
          rpz-log = true;
        }
      ];
    };
  };

  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = true;

    settings = {
      interface = builtins.attrNames cfg.vlans;
      bind-interfaces = true;

      server = [
        "127.0.0.1#5453"
      ];
      domain-needed = true;
      bogus-priv = true;
      no-resolv = true;
      cache-size = 1000;

      inherit domain;
      local = "/${domain}/";
      expand-hosts = true;
      dhcp-range = builtins.map (
        vlanName:
        let
          dhcp = cfg.vlans.${vlanName}.dhcp;
        in
        ("set:${vlanName},${dhcp.addrLow},${dhcp.addrHigh},${dhcp.mask},12h")
      ) (builtins.attrNames cfg.vlans);

      dhcp-option =
        builtins.concatLists (
          builtins.map (
            vlanName:
            let
              vlan = cfg.vlans.${vlanName};
            in
            [
              "tag:${vlanName},option:router,${vlan.ipv4.addr}"
              "tag:${vlanName},option:dns-server,${vlan.ipv4.addr}"
            ]
          ) (builtins.attrNames cfg.vlans)
        )
        ++ [
          "option:domain-search,${domain}"
        ];

      dhcp-authoritative = true;
      no-hosts = true;
      host-record = builtins.map (vlan: "${hostName}.${domain},${hostName},${vlan.ipv4.addr}") (
        builtins.attrValues cfg.vlans
      );

      log-queries = true;
      log-dhcp = true;
    };
  };
}
