{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    listToAttrs
    map
    attrNames
    attrValues
    toString
  ;

  mapAttrs' =
    f: attrs:
    listToAttrs (map (name: f name attrs.${name}) (attrNames attrs));
  cfg = config.harbourmaster;
in
{
  config = {
    networking = {
      hostName = "harbourmaster";
      domain = "internal";
      useNetworkd = true;
    };

    systemd.network = {
      enable = true;
      netdevs = {
        "10-lanbr" = {
          netdevConfig = {
            Name = "lanbr";
            Kind = "bridge";
          };
          extraConfig = ''
            [Bridge]
            VLANFiltering=yes
            DefaultPVID=none
          '';
        };
      }
      // (mapAttrs' (name: value: {
        name = "30-${name}";
        value = {
          netdevConfig = {
            Name = name;
            Kind = "vlan";
          };
          vlanConfig.Id = value.id;
        };
      }) cfg.vlans);

      links = mapAttrs' (name: value: {
        name = "10-${name}";
        value = {
          matchConfig.MACAddress = value.mac;
          linkConfig.Name = name;
        };
      }) (cfg.interfaces.lans // { wan = cfg.interfaces.wan; });

      networks = {
        "10-wan" = {
          matchConfig.Name = "wan";
          linkConfig.RequiredForOnline = "routable";
          networkConfig.DHCP = "ipv4";
        };
        "10-lanbr" = {
          matchConfig.Name = "lanbr";
          networkConfig.VLAN = attrNames cfg.vlans;
          bridgeVLANs = map (vlan: { VLAN = toString vlan.id; }) (
            attrValues cfg.vlans
          );
        };
      }
      // (mapAttrs' (name: value: {
        name = "30-${name}";
        value = {
          matchConfig.Name = name;
          networkConfig.IPMasquerade = "ipv4";
          address = [ "${value.subnet.address}/${toString value.subnet.cidr}" ];
        };
      }) cfg.vlans)
      // (mapAttrs' (name: value: {
        name = "20-${name}";
        value = {
          matchConfig.Name = name;
          networkConfig = {
            Bridge = "lanbr";
          };
          linkConfig.RequiredForOnline = "no";
          bridgeVLANs = map (
            vlanName:
            let
              vlanId = cfg.vlans.${vlanName}.id;
            in
            {
              VLAN = vlanId;
            }
            // (
              if value.untagged == vlanName then
                {
                  PVID = vlanId;
                  EgressUntagged = vlanId;
                }
              else
                { }
            )
          ) (value.vlans);
        };
      }) cfg.interfaces.lans);
    };
  };
}
