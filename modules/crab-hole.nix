{ ... }:
{
  # NetworkManager owns 10.42.0.1:53 for the hotspot. Leave resolvconf alone.
  services.crab-hole = {
    enable = true;
    openFirewall = false;
    settings = {
      blocklist = {
        include_subdomains = true;
        lists = [
          "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/fakenews-gambling-porn/hosts"
          "https://s3.amazonaws.com/lists.disconnect.me/simple_tracking.txt"
        ];
      };
      downstream =
        map
          (listen: {
            inherit listen;
            protocol = "udp";
            port = 53;
          })
          [
            "127.0.0.1"
            "::1"
          ];
      # Both IPv6 DoT destinations timed out from this host. A and AAAA
      # lookups both work over either of Cloudflare's IPv4 addresses.
      upstream.name_servers =
        map
          (socket_addr: {
            inherit socket_addr;
            protocol = "tls";
            tls_dns_name = "1dot1dot1dot1.cloudflare-dns.com";
            trust_nx_responses = false;
          })
          [
            "1.1.1.1:853"
            "1.0.0.1:853"
          ];
    };
  };
}
