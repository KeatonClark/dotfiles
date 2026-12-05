{ config, ... }:
{
  networking.firewall.interfaces.lan0.allowedUDPPorts = [ 67 ];
  services = {
    kea.dhcp4 = {
      enable = true;
      settings = {
        interfaces-config.interfaces = [ "lan0" ];
        lease-database = {
          type = "memfile";
          persist = true;
          name = "/var/lib/kea/dhcp4.leases";
        };
        control-socket = {
          socket-type = "unix";
          socket-name = "/run/kea/dhcp4.sock";
        };
        valid-lifetime = 4000;
        renew-timer = 1000;
        rebind-timer = 2000;
        subnet4 = [
          {
            id = 1;
            subnet = "192.168.192.0/24";
            pools = [ { pool = "192.168.192.100 - 192.168.192.200"; } ];

            option-data = [
              {
                name = "routers";
                data = "192.168.192.1";
              }
              {
                name = "domain-name-servers";
                data = "192.168.192.1";
              }
              {
                name = "domain-name";
                data = "internal";
              }
            ];
          }
        ];
      };
    };
    prometheus = {
      exporters.kea = {
        enable = true;
        port = 9547;
        listenAddress = "127.0.0.1";
        controlSocketPaths = [ "/run/kea/dhcp4.sock" ];
      };
      scrapeConfigs = [
        {
          job_name = "kea";
          static_configs = [
            {
              targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.kea.port}" ];
            }
          ];
        }
      ];
    };
  };
}
