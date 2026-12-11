# Harbourmaster
NixOS homelab router config and reusable module.

`harbourmaster.nix` is the entrypoint: it defines the `harbourmaster` NixOS module split into multiple, non-flake-parts submodules for readability (`options`, `networking`, `firewall`, `dnsmasq`) and a concrete `nixosConfigurations.harbourmaster` host.

Not everything in a router config abstracts cleanly, but the module covers the common knobs:

- **VLANs** — ID, router address/subnet, DHCP pool, inter-VLAN `allowedTo`, per-VLAN internet access
- **Interfaces** — WAN/LAN matched by MAC, per-port VLAN membership and untagged VLAN
- **Firewall** — nftables, forwarding/NAT, SSH limited to selected VLANs
- **DNS/DHCP** — dnsmasq on internal VLANs, Unbound upstream over DoT with Hagezi RPZ

To build your own, copy the `nixosConfigurations.harbourmaster` block in `harbourmaster.nix` and replace the host-specific bits (disk, platform, keys, interface MACs, VLAN layout). This should get you most of the way to a working NixOS router.

[back](/README.md#nixos-configurations)
