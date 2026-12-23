# frozen_string_literal: true

require "test_helper"

class DomainPolicyWwwPairTest < Minitest::Test
  FakeEmbed = Struct.new(:allowed_domains, :blocked_domains, :inherit_global_domains, :inherit_capability_domains) do
    def initialize(allowed_domains: [], blocked_domains: [])
      super(allowed_domains, blocked_domains, true, true)
    end
  end

  def setup
    RecordingStudioEmbeddable.reset_configuration!
    RecordingStudioEmbeddable.configuration.allow_any_domain = false
    RecordingStudioEmbeddable.configuration.require_domain_allowlist = true
  end

  def teardown
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_bare_allow_entry_covers_www_host
    embed = FakeEmbed.new(allowed_domains: ["example.com"])

    assert policy(embed, "https://example.com").allowed?
    assert policy(embed, "https://www.example.com").allowed?
    refute policy(embed, "https://blog.example.com").allowed?
    refute policy(embed, "https://www2.example.com").allowed?
  end

  def test_www_allow_entry_covers_bare_host
    embed = FakeEmbed.new(allowed_domains: ["www.example.com"])

    assert policy(embed, "https://www.example.com").allowed?
    assert policy(embed, "https://example.com").allowed?
    refute policy(embed, "https://blog.example.com").allowed?
  end

  def test_subdomain_entry_pairs_only_with_its_www_host
    embed = FakeEmbed.new(allowed_domains: ["blog.example.com"])

    assert policy(embed, "https://blog.example.com").allowed?
    assert policy(embed, "https://www.blog.example.com").allowed?
    refute policy(embed, "https://example.com").allowed?
    refute policy(embed, "https://www.example.com").allowed?
  end

  def test_www_com_does_not_invent_a_counterpart
    embed = FakeEmbed.new(allowed_domains: ["www.com"])

    assert policy(embed, "https://www.com").allowed?
    refute policy(embed, "https://com").allowed?
    refute policy(embed, "https://www.www.com").allowed?
  end

  def test_bare_block_entry_covers_www_host
    embed = FakeEmbed.new(allowed_domains: ["*.example.com"], blocked_domains: ["example.com"])

    refute policy(embed, "https://example.com").allowed?
    refute policy(embed, "https://www.example.com").allowed?
    assert policy(embed, "https://blog.example.com").allowed?
  end

  def test_www_block_entry_covers_bare_host
    embed = FakeEmbed.new(allowed_domains: ["*.example.com"], blocked_domains: ["www.example.com"])

    refute policy(embed, "https://www.example.com").allowed?
    refute policy(embed, "https://example.com").allowed?
    assert policy(embed, "https://docs.example.com").allowed?
  end

  def test_wildcard_allow_and_block_stay_unchanged
    embed = FakeEmbed.new(allowed_domains: ["*.example.com"], blocked_domains: ["blocked.example.com"])

    assert policy(embed, "https://example.com").allowed?
    assert policy(embed, "https://docs.example.com").allowed?
    assert policy(embed, "https://www.example.com").allowed?
    refute policy(embed, "https://blocked.example.com").allowed?
    refute policy(embed, "https://www.blocked.example.com").allowed?
    refute policy(embed, "https://other.test").allowed?

    sources = RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed).frame_ancestors
    assert_equal ["'self'", "https://example.com", "https://*.example.com"], sources
  end

  def test_frame_ancestors_include_www_pair_in_both_directions
    bare = FakeEmbed.new(allowed_domains: ["w3schools.com"])
    www = FakeEmbed.new(allowed_domains: ["www.w3schools.com"])

    assert_equal ["'self'", "https://w3schools.com", "https://www.w3schools.com"],
                 RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: bare).frame_ancestors
    assert_equal ["'self'", "https://w3schools.com", "https://www.w3schools.com"],
                 RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: www).frame_ancestors
  end

  def test_frame_ancestors_deduplicate_when_both_hosts_are_stored
    embed = FakeEmbed.new(allowed_domains: ["example.com", "www.example.com"])

    sources = RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed).frame_ancestors

    assert_equal ["'self'", "https://example.com", "https://www.example.com"], sources
  end

  def test_frame_ancestors_pair_a_non_www_subdomain_without_widening
    embed = FakeEmbed.new(allowed_domains: ["blog.example.com"])

    sources = RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed).frame_ancestors

    assert_equal ["'self'", "https://blog.example.com", "https://www.blog.example.com"], sources
    refute_includes sources, "https://example.com"
  end

  def test_stored_domain_lists_are_not_rewritten
    embed = FakeEmbed.new(allowed_domains: ["example.com"], blocked_domains: ["spam.example"])

    policy(embed, "https://www.example.com").allowed?

    assert_equal ["example.com"], embed.allowed_domains
    assert_equal ["spam.example"], embed.blocked_domains
  end

  private

  def policy(embed, origin)
    RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed, origin: origin)
  end
end
