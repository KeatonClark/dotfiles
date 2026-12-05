{ pkgs, config, ... }:
let
  domain = "internal";
  reverseZone = "192.168.192.in-addr.arpa";
  hostName = config.networking.hostName;

  forwardZoneFile = pkgs.writeText "${domain}.zone" ''
    $TTL 3600
    @ IN SOA ${hostName}.${domain}. admin.${domain}. ( 1 3600 900 604800 300 )
    @ IN NS  ${hostName}.${domain}.
    ${hostName} IN A  192.168.192.1
  '';
  reverseZoneFile = pkgs.writeText "${reverseZone}.zone" ''
    $TTL 3600
    @ IN SOA ${hostName}.${domain}. admin.${domain}. ( 1 3600 900 604800 300 )
    @ IN NS  ${hostName}.${domain}.
    1 IN PTR ${hostName}.${domain}.
  '';
in
{
  services.bind = {
    enable = true;
    checkConfig = false;
    listenOn = [
      "127.0.0.1"
      "192.168.192.1"
    ];
    cacheNetworks = [
      "127.0.0.0/8"
      "::1/128"
      "192.168.192.0/24"
    ];
    forwarders = [
      "1.1.1.1"
      "9.9.9.9"
    ];
    zones = {
      "${domain}" = {
        master = true;
        file = "/var/lib/bind/${domain}.zone";
        extraConfig = "allow-update { 127.0.0.1; ::1; };";
      };
      "${reverseZone}" = {
        master = true;
        file = "/var/lib/bind/${reverseZone}.zone";
        extraConfig = "allow-update { 127.0.0.1; ::1; };";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/bind 0750 named named -"
    "C /var/lib/bind/${domain}.zone 0644 named named - ${forwardZoneFile}"
    "C /var/lib/bind/${reverseZone}.zone 0644 named named - ${reverseZoneFile}"
  ];

  services.kea.dhcp4 = {
    settings = {
      dhcp-ddns = {
        enable-updates = true;
        server-ip = "127.0.0.1";
        server-port = 53001;
      };

      ddns-send-updates = true;
      ddns-override-client-update = true;
      ddns-replace-client-name = "when-not-present";
      ddns-qualifying-suffix = "${domain}.";
    };
  };

  services.kea.dhcp-ddns = {
    enable = true;
    settings = {
      ip-address = "127.0.0.1";
      port = 53001;

      forward-ddns.ddns-domains = [
        {
          name = "${domain}.";
          dns-servers = [
            {
              ip-address = "127.0.0.1";
              port = 53;
            }
          ];
        }
      ];

      reverse-ddns.ddns-domains = [
        {
          name = "${reverseZone}.";
          dns-servers = [
            {
              ip-address = "127.0.0.1";
              port = 53;
            }
          ];
        }
      ];
    };
  };

  networking.firewall.interfaces.lan0 = {
    allowedUDPPorts = [ 53 ];
    allowedTCPPorts = [ 53 ];
  };
}
