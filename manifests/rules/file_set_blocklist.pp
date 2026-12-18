# @summary Manage a named blocklist backed by set files or element arrays
#
# Creates `blocklist_<name>_v4` and/or `blocklist_<name>_v6` sets and matching
# drop rules, optionally scoped to destination IPs and/or destination ports.
#
# @example Blocklist loaded from Puppet fileserver (`ipv4.nft` and `ipv6.nft`)
#   nftables::rules::file_set_blocklist { 'spam':
#     src_dir => 'puppet:///modules/profile/blocklists/spam',
#     dport   => [25, 587],
#   }
#
# @example Blocklist populated from static IP/CIDR arrays
#   nftables::rules::file_set_blocklist { 'scanners':
#     elements_v4 => ['198.51.100.0/24', '203.0.113.10'],
#     elements_v6 => ['2001:db8:bad::/48'],
#   }
#
# @param src_dir
#   Optional base Puppet fileserver directory containing `ipv4.nft` and `ipv6.nft`
#   set definitions.
#
# @param source_v4
#   Optional source URI/path for the IPv4 `nftables::set` definition (overrides `${src_dir}/ipv4.nft`).
#
# @param source_v6
#   Optional source URI/path for the IPv6 `nftables::set` definition (overrides `${src_dir}/ipv6.nft`).
#
# @param elements_v4
#   Optional array of IPv4 addresses/CIDRs when managing the set without a raw `.nft` source file.
#
# @param elements_v6
#   Optional array of IPv6 addresses/CIDRs when managing the set without a raw `.nft` source file.
#
# @param dport
#   Optional destination port, port range, or array of ports to match.
#
# @param proto
#   Transport protocol used when `$dport` is set.
#
# @param chain
#   Target chain for the drop rules.
#
# @param order
#   Two-digit rule order within `$chain`.
#
# @param set_order
#   Two-digit concat fragment order for the set definitions in `$table`.
#
# @param table
#   Target nftables table for the sets and drop rules.
#
# @param counter
#   Include packet/byte counters on the drop rules.
#
# @param ipv4_dst_addr
#   Optional array of local destination IPv4 addresses to scope the IPv4 drop rule to.
#
# @param ipv6_dst_addr
#   Optional array of local destination IPv6 addresses to scope the IPv6 drop rule to.
#
define nftables::rules::file_set_blocklist (
  Optional[Stdlib::Filesource] $src_dir = undef,
  Optional[Stdlib::Filesource] $source_v4 = undef,
  Optional[Stdlib::Filesource] $source_v6 = undef,
  Optional[Array[String[1]]] $elements_v4 = undef,
  Optional[Array[String[1]]] $elements_v6 = undef,
  Optional[Nftables::Port] $dport = undef,
  Enum['tcp', 'udp'] $proto = 'tcp',
  Pattern[/^[a-zA-Z0-9_]+$/] $chain = 'default_in',
  Pattern[/^\d\d$/] $order = '05',
  Pattern[/^\d\d$/] $set_order = '90',
  String[1] $table = 'inet-filter',
  Boolean $counter = true,
  Array[Stdlib::IP::Address::V4] $ipv4_dst_addr = [],
  Array[Stdlib::IP::Address::V6] $ipv6_dst_addr = [],
) {
  if $name !~ Pattern[/^[a-zA-Z0-9_]+$/] {
    fail("nftables::rules::file_set_blocklist[${name}]: title must match /^[a-zA-Z0-9_]+$/")
  }

  $_src_v4 = $source_v4 ? {
    undef   => $src_dir ? {
      undef   => undef,
      default => "${src_dir}/ipv4.nft",
    },
    default => $source_v4,
  }
  $_src_v6 = $source_v6 ? {
    undef   => $src_dir ? {
      undef   => undef,
      default => "${src_dir}/ipv6.nft",
    },
    default => $source_v6,
  }

  if $_src_v4 != undef and $elements_v4 != undef {
    fail("nftables::rules::file_set_blocklist[${name}]: pass either source_v4/src_dir or elements_v4, not both")
  }
  if $_src_v6 != undef and $elements_v6 != undef {
    fail("nftables::rules::file_set_blocklist[${name}]: pass either source_v6/src_dir or elements_v6, not both")
  }
  if $_src_v4 == undef and $_src_v6 == undef and $elements_v4 == undef and $elements_v6 == undef {
    fail(
      "nftables::rules::file_set_blocklist[${name}]: specify src_dir, source_v4/source_v6, or elements_v4/elements_v6",
    )
  }

  $_action = $counter ? {
    true    => 'counter drop',
    default => 'drop',
  }

  $_dport_str = $dport ? {
    undef   => '',
    default => " ${proto} dport {${Array($dport, true).join(', ')}}",
  }

  if $_src_v4 != undef or $elements_v4 != undef {
    if $_src_v4 != undef {
      nftables::set { "blocklist_${name}_v4":
        source => $_src_v4,
        table  => $table,
        order  => $set_order,
      }
    } else {
      $_elems_v4 = $elements_v4.empty ? {
        true    => undef,
        default => $elements_v4,
      }
      nftables::set { "blocklist_${name}_v4":
        type       => 'ipv4_addr',
        flags      => ['interval'],
        auto_merge => true,
        elements   => $_elems_v4,
        table      => $table,
        order      => $set_order,
      }
    }

    $_ipv4daddr_str = $ipv4_dst_addr.empty ? {
      true    => '',
      default => " ip daddr { ${ipv4_dst_addr.join(', ')} }",
    }

    nftables::rule { "${chain}-blocklist_${name}_v4":
      table   => $table,
      content => "ip saddr @blocklist_${name}_v4${_ipv4daddr_str}${_dport_str} ${_action}",
      order   => $order,
    }
  }

  if $_src_v6 != undef or $elements_v6 != undef {
    if $_src_v6 != undef {
      nftables::set { "blocklist_${name}_v6":
        source => $_src_v6,
        table  => $table,
        order  => $set_order,
      }
    } else {
      $_elems_v6 = $elements_v6.empty ? {
        true    => undef,
        default => $elements_v6,
      }
      nftables::set { "blocklist_${name}_v6":
        type       => 'ipv6_addr',
        flags      => ['interval'],
        auto_merge => true,
        elements   => $_elems_v6,
        table      => $table,
        order      => $set_order,
      }
    }

    $_ipv6daddr_str = $ipv6_dst_addr.empty ? {
      true    => '',
      default => " ip6 daddr { ${ipv6_dst_addr.join(', ')} }",
    }

    nftables::rule { "${chain}-blocklist_${name}_v6":
      table   => $table,
      content => "ip6 saddr @blocklist_${name}_v6${_ipv6daddr_str}${_dport_str} ${_action}",
      order   => $order,
    }
  }
}
