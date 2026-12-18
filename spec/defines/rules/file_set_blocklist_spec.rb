# frozen_string_literal: true

require 'spec_helper'

describe 'nftables::rules::file_set_blocklist' do
  let(:title) { 'spam' }
  let(:pre_condition) { 'include nftables' }

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      context 'with src_dir and default filters' do
        let(:params) do
          {
            src_dir: 'puppet:///modules/profile/blocklists/spam',
          }
        end

        it { is_expected.to compile.with_all_deps }

        it {
          is_expected.to contain_nftables__set('blocklist_spam_v4').with(
            source: 'puppet:///modules/profile/blocklists/spam/ipv4.nft',
            table: 'inet-filter',
            order: '90',
          )
        }

        it {
          is_expected.to contain_nftables__set('blocklist_spam_v6').with(
            source: 'puppet:///modules/profile/blocklists/spam/ipv6.nft',
            table: 'inet-filter',
            order: '90',
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_spam_v4').with(
            content: 'ip saddr @blocklist_spam_v4 counter drop',
            order: '05',
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_spam_v6').with(
            content: 'ip6 saddr @blocklist_spam_v6 counter drop',
            order: '05',
          )
        }
      end

      context 'with destination addresses, ports, protocol, and element arrays' do
        let(:params) do
          {
            elements_v4: ['198.51.100.0/24', '203.0.113.5'],
            elements_v6: ['2001:db8:dead::/48'],
            dport: [25, 587],
            proto: 'tcp',
            ipv4_dst_addr: ['192.0.2.10', '192.0.2.11'],
            ipv6_dst_addr: ['2001:db8::10'],
          }
        end

        it { is_expected.to compile.with_all_deps }

        it {
          is_expected.to contain_nftables__set('blocklist_spam_v4').with(
            type: 'ipv4_addr',
            flags: ['interval'],
            auto_merge: true,
            elements: ['198.51.100.0/24', '203.0.113.5'],
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_spam_v4').with(
            content: 'ip saddr @blocklist_spam_v4 ip daddr { 192.0.2.10, 192.0.2.11 } tcp dport {25, 587} counter drop',
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_spam_v6').with(
            content: 'ip6 saddr @blocklist_spam_v6 ip6 daddr { 2001:db8::10 } tcp dport {25, 587} counter drop',
          )
        }
      end

      context 'when no source or elements are specified' do
        let(:params) { {} }

        it { is_expected.not_to compile }
      end

      context 'when title contains invalid hyphen character' do
        let(:title) { 'bad-name' }
        let(:params) do
          {
            src_dir: 'puppet:///modules/profile/blocklists/bad',
          }
        end

        it { is_expected.not_to compile }
      end
    end
  end
end
