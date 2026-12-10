{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (lib)
    attrNames
    map
    concatLists
    attrValues
    ;

  hostName = config.networking.hostName;
  domain = config.networking.domain;
  cfg = config.harbourmaster;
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
      interface = attrNames cfg.vlans;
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
      dhcp-range = map (
        vlanName:
        let
          dhcp = cfg.vlans.${vlanName}.dhcp;
          subnet = cfg.vlans.${vlanName}.subnet;
        in
        ("set:${vlanName},${dhcp.addrLow},${dhcp.addrHigh},${subnet.mask},12h")
      ) (attrNames cfg.vlans);

      dhcp-option =
        concatLists (
          map (
            vlanName:
            let
              vlan = cfg.vlans.${vlanName};
            in
            [
              "tag:${vlanName},option:router,${vlan.subnet.address}"
              "tag:${vlanName},option:dns-server,${vlan.subnet.address}"
            ]
          ) (attrNames cfg.vlans)
        )
        ++ [
          "option:domain-search,${domain}"
        ];

      dhcp-authoritative = true;
      no-hosts = true;
      host-record = map (vlan: "${hostName}.${domain},${hostName},${vlan.subnet.address}") (
        attrValues cfg.vlans
      );

      log-queries = true;
      log-dhcp = true;
    };
  };
}
