# @summary Allow outbound NTP and optional NTS key exchange for chrony
# @param servers Restrict NTP and NTS traffic to these server IP addresses. An empty list allows any destination.
# @param nts Allow Network Time Security key exchange (NTS-KE) over TCP port 4460 in addition to NTP over UDP port 123.
class nftables::rules::out::chrony (
  Array[Stdlib::IP::Address] $servers = [],
  Boolean $nts = false,
) {
  if empty($servers) {
    nftables::rule { 'default_out-chrony':
      content => 'udp dport 123 accept',
    }
    if $nts {
      nftables::rule { 'default_out-chrony_nts':
        content => 'tcp dport 4460 accept',
      }
    }
  } else {
    $ipv6_servers = $servers.filter |$ip| { $ip =~ Stdlib::IP::Address::V6 }
    $ipv4_servers = $servers.filter |$ip| { $ip =~ Stdlib::IP::Address::V4 }
    unless empty($ipv6_servers) {
      $ipv6_daddr = "ip6 daddr {${join($ipv6_servers, ',')}}"
      nftables::rule { 'default_out-chrony_v6':
        content => "${ipv6_daddr} udp dport 123 accept",
      }
      if $nts {
        nftables::rule { 'default_out-chrony_nts_v6':
          content => "${ipv6_daddr} tcp dport 4460 accept",
        }
      }
    }
    unless empty($ipv4_servers) {
      $ipv4_daddr = "ip daddr {${join($ipv4_servers, ',')}}"
      nftables::rule { 'default_out-chrony_v4':
        content => "${ipv4_daddr} udp dport 123 accept",
      }
      if $nts {
        nftables::rule { 'default_out-chrony_nts_v4':
          content => "${ipv4_daddr} tcp dport 4460 accept",
        }
      }
    }
  }
}
