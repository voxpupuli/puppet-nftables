# frozen_string_literal: true

require 'spec_helper'

describe 'nftables::rules::blocklist' do
  let(:pre_condition) { 'include nftables' }

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      context 'default options' do
        it { is_expected.to compile.with_all_deps }

        it {
          is_expected.to contain_nftables__set('blocklist_v4').with(
            type: 'ipv4_addr',
            table: 'inet-filter',
            order: '90',
            flags: ['interval'],
            timeout: nil,
            elements: nil,
            auto_merge: true,
          )
        }

        it {
          is_expected.to contain_nftables__set('blocklist_v6').with(
            type: 'ipv6_addr',
            table: 'inet-filter',
            order: '90',
            flags: ['interval'],
            timeout: nil,
            elements: nil,
            auto_merge: true,
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_v4').with(
            table: 'inet-filter',
            content: 'ip saddr @blocklist_v4 counter drop',
            order: '05',
          )
        }

        it {
          is_expected.to contain_nftables__rule('default_in-blocklist_v6').with(
            table: 'inet-filter',
            content: 'ip6 saddr @blocklist_v6 counter drop',
            order: '05',
          )
        }
      end

      context 'with custom chain, elements, counter disabled, and file_set_blocklists' do
        let(:params) do
          {
            chain: 'INPUT',
            order: '04',
            counter: false,
            elements_v4: ['198.51.100.0/24'],
            elements_v6: ['2001:db8:bad::/48'],
            default_src_dir_base: 'puppet:///modules/profile/blocklists',
            file_set_blocklists: {
              'spam' => {
                'dport' => [25, 587],
              },
              'scanners' => {
                'elements_v4' => ['203.0.113.0/24'],
              },
            },
          }
        end

        it { is_expected.to compile.with_all_deps }

        it {
          is_expected.to contain_nftables__set('blocklist_v4').with(
            elements: ['198.51.100.0/24'],
          )
        }

        it {
          is_expected.to contain_nftables__rule('INPUT-blocklist_v4').with(
            content: 'ip saddr @blocklist_v4 drop',
            order: '04',
          )
        }

        it {
          is_expected.to contain_nftables__rule('INPUT-blocklist_v6').with(
            content: 'ip6 saddr @blocklist_v6 drop',
            order: '04',
          )
        }

        it {
          is_expected.to contain_nftables__rules__file_set_blocklist('spam').with(
            src_dir: 'puppet:///modules/profile/blocklists/spam',
            dport: [25, 587],
          )
        }

        it {
          is_expected.to contain_nftables__rules__file_set_blocklist('scanners').with(
            elements_v4: ['203.0.113.0/24'],
          )
        }
      end
    end
  end
end
