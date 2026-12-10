{ config, lib, ... }:

let
  inherit (lib)
    mkOption
    types
    attrNames
    elem
    filter
    filterAttrs
    groupBy
    length
    concatLists
    concatMap
    concatStringsSep
    mapAttrs
    mapAttrsToList
    optional
    imap0
    drop
    take
    elemAt
    foldl'
    toInt
    toLower
    hasAttr
    range
    mod
    ;

  cfg = config.harbourmaster;

  # ipv4 helpers
  pow2 = n: foldl' (acc: _: acc * 2) 1 (range 1 n);

  octetRe = "(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])";
  ipRe = "${octetRe}\\.${octetRe}\\.${octetRe}\\.${octetRe}";
  prefixRe = "${ipRe}/(3[0-2]|[12]?[0-9])";

  octetsToInt = foldl' (acc: o: acc * 256 + toInt o) 0;

  intToIp =
    i:
    concatStringsSep "." (
      map (n: toString (mod (i / pow2 (8 * n)) 256)) [
        3
        2
        1
        0
      ]
    );

  # "192.168.1.5" -> int, or null if invalid
  parseIp =
    s:
    let
      m = builtins.match ipRe s;
    in
    if m == null then null else octetsToInt m;

  # "192.168.1.5/24" -> { addr, cidr, size, mask, network, broadcast } (all ints), or null if invalid
  parsePrefix =
    s:
    let
      m = builtins.match prefixRe s;
    in
    if m == null then
      null
    else
      let
        addr = octetsToInt (take 4 m);
        cidr = toInt (elemAt m 4);

        size = pow2 (32 - cidr);
        mask = (pow2 32) - size;

        network = addr - mod addr size;
        broadcast = network + size - 1;
      in
      {
        inherit
          addr
          cidr
          size
          mask
          network
          broadcast
          ;
      };

  vlanModule =
    { config, ... }:
    {
      options = {
        id = mkOption {
          type = types.ints.between 1 4094;
          description = "802.1Q VLAN ID. Must be unique across all VLANs.";
          example = 2;
        };

        ipv4 = mkOption {
          type = types.str;
          description = ''
            Router address on this VLAN in CIDR notation (`address/prefix-length`).
            The netmask, network and broadcast addresses are derived from it, see `subnet`.
          '';
          example = "192.168.192.1/24";
        };

        dhcp = {
          addrLow = mkOption {
            type = types.str;
            description = "First address of the DHCP pool. Must lie inside the subnet.";
            example = "192.168.192.100";
          };
          addrHigh = mkOption {
            type = types.str;
            description = "Last address of the DHCP pool. Must lie inside the subnet.";
            example = "192.168.192.200";
          };
        };

        allowedTo = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = ''
            Names of VLANs (keys of `vlans`) that hosts on this VLAN may initiate
            connections to. The default (empty) means no inter-VLAN access.
          '';
          example = [ "iot" ];
        };

        internet = mkOption {
          type = types.bool;
          default = true;
          description = ''
            Whether hosts on this VLAN may initiate connections to the WAN.
            Inter-VLAN access is controlled separately by `allowedTo`.
          '';
        };

        subnet = mkOption {
          type = types.lazyAttrsOf types.raw;
          readOnly = true;
          description = ''
            Values derived from `ipv4`: `address`, `cidr`, `mask`, `network` and `broadcast`.
            Intended to be consumed by other modules (e.g. DHCP and firewall config).
          '';
        };
      };

      config.subnet =
        let
          p = parsePrefix config.ipv4;
        in
        if p == null then
          throw "harbourmaster: '${config.ipv4}' is not a valid IPv4 address/prefix"
        else
          {
            address = intToIp p.addr;
            cidr = p.cidr;
            mask = intToIp p.mask;
            network = intToIp p.network;
            broadcast = intToIp p.broadcast;
          };
    };

  macOption = mkOption {
    type = types.strMatching "([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}";
    description = "MAC address of the physical interface, used to match it.";
    example = "a8:b8:e0:06:e2:6c";
  };

  lanModule = {
    options = {
      mac = macOption;
      vlans = mkOption {
        type = types.listOf types.str;
        description = "Names of VLANs (keys of `vlans`) carried on this port. Must include `untagged`.";
        example = [
          "iot"
          "admin"
        ];
      };
      untagged = mkOption {
        type = types.str;
        description = "Name of the VLAN (key of `vlans`) carried untagged on this port. Must also be listed in `vlans`.";
        example = "admin";
      };
    };
  };
in
{
  options.harbourmaster = {

    vlans = mkOption {
      type = types.attrsOf (types.submodule vlanModule);
      default = { };
      description = "VLAN definitions, keyed by VLAN name.";
    };

    interfaces = {
      wan.mac = macOption;

      lans = mkOption {
        type = types.attrsOf (types.submodule lanModule);
        default = { };
        description = "LAN ports, keyed by interface name (e.g. `lan0`, max. 15 characters).";
      };
    };

    firewall = {
      sshVlans = mkOption {
        type = types.listOf types.str;
        description = ''
          Names of VLANs (keys of `vlans`) whose hosts may SSH to the router.
        '';
        example = [ "admin" ];
      };
    };
  };

  config.assertions =
    let
      vlans = cfg.vlans;
      lans = cfg.interfaces.lans;
      prefixes = mapAttrs (_: v: parsePrefix v.ipv4) vlans;

      check = title: errs: {
        assertion = errs == [ ];
        message = "harbourmaster: ${title}:\n  - " + concatStringsSep "\n  - " errs;
      };

      vlanNames = attrNames vlans;

    in
    [

      (check "VLAN ids must be unique" (
        mapAttrsToList (id: l: "id ${id} is used by ${concatStringsSep ", " (map (x: x.name) l)}") (
          filterAttrs (_: l: length l > 1) (
            groupBy (x: toString x.id) (
              mapAttrsToList (name: v: {
                inherit name;
                inherit (v) id;
              }) vlans
            )
          )
        )
      ))

      (check "malformed IPv4 values" (
        concatLists (
          mapAttrsToList (
            n: v:
            optional (
              parsePrefix v.ipv4 == null
            ) "vlans.${n}.ipv4 = \"${v.ipv4}\" is not a valid address/prefix (expected a.b.c.d/0-32)"
            ++
              concatMap
                (
                  f:
                  optional (
                    parseIp v.dhcp.${f} == null
                  ) "vlans.${n}.dhcp.${f} = \"${v.dhcp.${f}}\" is not a valid IPv4 address"
                )
                [
                  "addrLow"
                  "addrHigh"
                ]
          ) vlans
        )
      ))

      (check "DHCP range problems" (
        concatLists (
          mapAttrsToList (
            n: v:
            let
              sub = parsePrefix v.ipv4;
              lo = parseIp v.dhcp.addrLow;
              hi = parseIp v.dhcp.addrHigh;
            in
            if sub == null || lo == null || hi == null then
              [ ]
            else
              optional (
                lo > hi
              ) "vlans.${n}.dhcp: addrLow (${v.dhcp.addrLow}) is above addrHigh (${v.dhcp.addrHigh})"
              ++
                optional (lo < sub.network || hi > sub.broadcast)
                  "vlans.${n}.dhcp: range ${v.dhcp.addrLow} - ${v.dhcp.addrHigh} is outside subnet ${intToIp sub.network}/${toString sub.cidr}"
          ) vlans
        )
      ))

      (check "VLAN subnets must not overlap" (
        let
          pairs = concatLists (imap0 (i: a: map (b: { inherit a b; }) (drop (i + 1) vlanNames)) vlanNames);
        in
        (concatMap (
          { a, b }:
          let
            pa = prefixes.${a};
            pb = prefixes.${b};
          in
          optional (
            pa != null && pb != null && pa.network <= pb.broadcast && pb.network <= pa.broadcast
          ) "vlans.${a} (${vlans.${a}.ipv4}) overlaps vlans.${b} (${vlans.${b}.ipv4})"
        ) pairs)
      ))

      (check "MAC addresses must be unique" (
        mapAttrsToList (mac: l: "${mac} is used by ${concatStringsSep ", " (map (x: x.owner) l)}") (
          filterAttrs (_: l: length l > 1) (
            groupBy (x: toLower x.mac) (
              [
                {
                  owner = "interfaces.wan";
                  mac = cfg.interfaces.wan.mac;
                }
              ]
              ++ mapAttrsToList (n: l: {
                owner = "interfaces.lans.${n}";
                mac = l.mac;
              }) lans
            )
          )
        )
      ))

      (check "references to undefined VLANs (known: ${concatStringsSep ", " vlanNames})" (
        concatLists (
          mapAttrsToList (
            n: l:
            map (v: "interfaces.lans.${n}.vlans: unknown VLAN '${v}'") (filter (v: !hasAttr v vlans) l.vlans)
            ++ optional (
              !hasAttr l.untagged vlans
            ) "interfaces.lans.${n}.untagged: unknown VLAN '${l.untagged}'"
          ) lans
        )
      ))

      (check "untagged VLAN must be part of the port's vlans" (
        concatLists (
          mapAttrsToList (
            n: l:
            optional (!elem l.untagged l.vlans)
              "interfaces.lans.${n}: untagged VLAN '${l.untagged}' is not in its vlans [ ${concatStringsSep ", " l.vlans} ]"
          ) lans
        )
      ))

      (check "allowedTo references undefined VLANs" (
        concatLists (
          mapAttrsToList (
            n: v:
            map (t: "vlans.${n}.allowedTo: unknown VLAN '${t}'") (filter (t: !hasAttr t vlans) v.allowedTo)
          ) vlans
        )
      ))

      (check "VLAN names must be valid interface names" (
        map (n: "vlans.${n}: '${n}' is not a valid interface name (1-15 characters of [A-Za-z0-9_.-])") (
          filter (n: builtins.match "[A-Za-z0-9_.-]{1,15}" n == null) vlanNames
        )
      ))

      (check "firewall.sshVlans references undefined VLANs" (
        map (n: "firewall.sshVlans: unknown VLAN '${n}'") (
          filter (n: !hasAttr n vlans) cfg.firewall.sshVlans
        )
      ))

    ];
}
