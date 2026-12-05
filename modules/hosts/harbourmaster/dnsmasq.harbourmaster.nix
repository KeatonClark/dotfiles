{ lib, ... }:
let
  lanIf = "lan0";
  lanIp = "192.168.192.1";
  domain = "internal";
in
{
  services.resolved.enable = false;
  networking.firewall.interfaces.${lanIf} = {
    allowedUDPPorts = [
      53
      67
    ];
    allowedTCPPorts = [ 53 ];
  };
  networking.hosts = {
    "127.0.0.2" = lib.mkForce [ ];
    "192.168.192.1" = [
      "harbourmaster.internal"
      "harbourmaster"
    ];
  };
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = true;

    settings = {
      interface = lanIf;
      bind-interfaces = true;

      server = [
        "1.1.1.1"
        "9.9.9.9"
      ];
      domain-needed = true;
      bogus-priv = true;
      no-resolv = true;
      cache-size = 1000;

      inherit domain;
      local = "/${domain}/";
      expand-hosts = true;

      dhcp-range = [ "192.168.192.100,192.168.192.200,255.255.255.0,12h" ];
      dhcp-option = [
        "option:router,${lanIp}"
        "option:dns-server,${lanIp}"
        "option:domain-search,${domain}"
      ];
      dhcp-authoritative = true;

      no-hosts = true;
      host-record = [
        "harbourmaster.internal,harbourmaster,192.168.192.1"
      ];

      log-queries = true;
      log-dhcp = true;
    };
  };
}
