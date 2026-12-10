{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    attrNames
    concatStringsSep
    filter
    map
    optionalString
    ;

  cfg = config.harbourmaster;

  vlanNames = attrNames cfg.vlans;
  internetVlans = filter (n: cfg.vlans.${n}.internet) vlanNames;
  sshVlans = cfg.firewall.sshVlans;

  quote = s: "\"${s}\"";

  # nftables anonymous set: { "admin", "standard" }
  ifaceSet = names: "{ ${concatStringsSep ", " (map quote names)} }";

  # Rules allowing a VLAN to initiate connections to the VLANs in its allowedTo.
  interVlanRules = map (
    source:
    optionalString (cfg.vlans.${source}.allowedTo != [ ]) ''
      iifname ${quote source} oifname ${ifaceSet cfg.vlans.${source}.allowedTo} accept
    ''
  ) vlanNames;
in
{
  config = {
    # IPMasquerade on the VLAN networks already implies this, but make it
    # explicit so routing does not silently break if that changes.
    systemd.network.config.networkConfig.IPv4Forwarding = true;

    networking = {
      nftables.enable = true;

      firewall = {
        enable = true;
        filterForward = true;

        # No new inbound connections on the WAN and no ping replies there.
        # Internal VLANs get an explicit echo-request rule below.
        allowPing = false;

        logRefusedConnections = true;

        extraInputRules = ''
          ${optionalString (vlanNames != [ ]) ''
            # DHCP + DNS for every internal VLAN
            iifname ${ifaceSet vlanNames} udp dport { 67, 53 } accept
            iifname ${ifaceSet vlanNames} tcp dport 53 accept

            # Allow internal clients to ping the router
            iifname ${ifaceSet vlanNames} icmp type echo-request accept
          ''}
          ${optionalString (sshVlans != [ ]) ''
            # Router management
            iifname ${ifaceSet sshVlans} tcp dport 22 accept
          ''}
        '';

        extraForwardRules = ''
          ${optionalString (internetVlans != [ ]) ''
            # VLAN internet access
            iifname ${ifaceSet internetVlans} oifname "wan" accept
          ''}
          ${concatStringsSep "\n" interVlanRules}
        '';
      };
    };
  };
}
