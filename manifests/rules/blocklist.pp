# @summary Manage generic IPv4 and IPv6 blocklist sets and drop rules
#
# Creates `@blocklist_v4` and `@blocklist_v6` interval sets and matching drop
# rules so IPs and CIDRs can be blocked statically or added dynamically at
# runtime (`nft add element inet filter blocklist_v4 "{ 198.51.100.0/24 }"`),
# and optionally instantiates file- or array-backed `nftables::rules::file_set_blocklist`
# resources.
#
# @example Enable generic blocklist sets and drop rules
#   include nftables::rules::blocklist
#
# @example Enable via top-level nftables class parameter
#   class { 'nftables':
#     in_blocklist => true,
#   }
#
# @param table
#   Target nftables table for the blocklist sets and drop rules.
#
# @param chain
#   Target chain in `$table` where the drop rules are inserted.
#
# @param order
#   Two-digit rule order within `$chain`.
#
# @param set_order
#   Two-digit concat fragment order for the set definitions in `$table`.
#
# @param set_v4
#   Name of the IPv4 blocklist set.
#
# @param set_v6
#   Name of the IPv6 blocklist set.
#
# @param flags
#   Set flags passed to `nftables::set` for both `$set_v4` and `$set_v6`.
#
# @param timeout
#   Optional default element timeout in seconds.
#
# @param auto_merge
#   Automatically merge adjacent or overlapping elements on interval sets.
#
# @param elements_v4
#   Optional initial IPv4 addresses or CIDR prefixes for `$set_v4`.
#
# @param elements_v6
#   Optional initial IPv6 addresses or CIDR prefixes for `$set_v6`.
#
# @param counter
#   Include packet/byte counters on the drop rules.
#
# @param default_src_dir_base
#   Optional base Puppet fileserver URI used to derive `src_dir` (`"${default_src_dir_base}/${name}"`)
#   for `file_set_blocklists` entries that do not specify `src_dir`, `source_v4`/`source_v6`,
#   or `elements_v4`/`elements_v6`.
#
# @param file_set_blocklists
#   Hash of additional `nftables::rules::file_set_blocklist` resources to declare.
#
class nftables::rules::blocklist (
  String[1] $table = 'inet-filter',
  Pattern[/^[a-zA-Z0-9_]+$/] $chain = 'default_in',
  Pattern[/^\d\d$/] $order = '05',
  Pattern[/^\d\d$/] $set_order = '90',
  Pattern[/^[a-zA-Z0-9_]+$/] $set_v4 = 'blocklist_v4',
  Pattern[/^[a-zA-Z0-9_]+$/] $set_v6 = 'blocklist_v6',
  Array[Enum['constant', 'dynamic', 'interval', 'timeout'], 0, 4] $flags = ['interval'],
  Optional[Integer[1]] $timeout = undef,
  Boolean $auto_merge = true,
  Optional[Array[String[1], 1]] $elements_v4 = undef,
  Optional[Array[String[1], 1]] $elements_v6 = undef,
  Boolean $counter = true,
  Optional[Stdlib::Filesource] $default_src_dir_base = undef,
  Hash[
    Pattern[/^[a-zA-Z0-9_]+$/],
    Struct[{
      Optional['src_dir']       => Stdlib::Filesource,
      Optional['source_v4']     => Stdlib::Filesource,
      Optional['source_v6']     => Stdlib::Filesource,
      Optional['elements_v4']   => Array[String[1]],
      Optional['elements_v6']   => Array[String[1]],
      Optional['dport']         => Nftables::Port,
      Optional['proto']         => Enum['tcp', 'udp'],
      Optional['chain']         => Pattern[/^[a-zA-Z0-9_]+$/],
      Optional['order']         => Pattern[/^\d\d$/],
      Optional['set_order']     => Pattern[/^\d\d$/],
      Optional['table']         => String[1],
      Optional['counter']       => Boolean,
      Optional['ipv4_dst_addr'] => Array[Stdlib::IP::Address::V4],
      Optional['ipv6_dst_addr'] => Array[Stdlib::IP::Address::V6],
    }]
  ] $file_set_blocklists = {},
) {
  $_action = $counter ? {
    true    => 'counter drop',
    default => 'drop',
  }

  nftables::set {
    $set_v4:
      type       => 'ipv4_addr',
      table      => $table,
      order      => $set_order,
      flags      => $flags,
      timeout    => $timeout,
      elements   => $elements_v4,
      auto_merge => $auto_merge;
    $set_v6:
      type       => 'ipv6_addr',
      table      => $table,
      order      => $set_order,
      flags      => $flags,
      timeout    => $timeout,
      elements   => $elements_v6,
      auto_merge => $auto_merge;
  }

  nftables::rule {
    "${chain}-${set_v4}":
      table   => $table,
      content => "ip saddr @${set_v4} ${_action}",
      order   => $order;
    "${chain}-${set_v6}":
      table   => $table,
      content => "ip6 saddr @${set_v6} ${_action}",
      order   => $order;
  }

  $file_set_blocklists.each |String $n, Hash $v| {
    if !('src_dir' in $v) and !('source_v4' in $v) and !('source_v6' in $v) and
    !('elements_v4' in $v) and !('elements_v6' in $v) and $default_src_dir_base != undef {
      $_params = $v + { 'src_dir' => "${default_src_dir_base}/${n}" }
    } else {
      $_params = $v
    }

    nftables::rules::file_set_blocklist {
      $n:
        * => $_params,
    }
  }
}
