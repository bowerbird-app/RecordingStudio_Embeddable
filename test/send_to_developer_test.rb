# frozen_string_literal: true

require "test_helper"

class SendToDeveloperTest < Minitest::Test
  def setup
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_config_defaults
    assert_nil RecordingStudioEmbeddable.configuration.mail_from
    assert_equal 10, RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit
    assert_equal 3600, RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window
  end

  def test_valid_email
    assert RecordingStudioEmbeddable::SendToDeveloper.valid_email?("dev@example.com")
    assert RecordingStudioEmbeddable::SendToDeveloper.valid_email?("  dev@example.com  ")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("not-an-email")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?(nil)
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("a@b.com\r\nBcc:x@y.com")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("a@b.com,c@d.com")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("Ada <ada@example.com>")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("#{'a' * 243}@example.com")
  end

  def test_rate_limit_per_sender
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = 1
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window = 3600
    first = Struct.new(:id).new("sender-a")
    second = Struct.new(:id).new("sender-b")

    assert RecordingStudioEmbeddable::SendToDeveloper.allow?(first)
    refute RecordingStudioEmbeddable::SendToDeveloper.allow?(first)
    assert RecordingStudioEmbeddable::SendToDeveloper.allow?(second)
  ensure
    Rails.cache = previous_cache
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_rate_limit_allows_when_cache_is_null_or_missing
    previous_cache = Rails.cache
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = 1
    actor = Struct.new(:id).new("sender-null")

    Rails.cache = ActiveSupport::Cache::NullStore.new
    assert RecordingStudioEmbeddable::SendToDeveloper.allow?(actor)
    assert RecordingStudioEmbeddable::SendToDeveloper.allow?(actor)

    Rails.cache = nil
    assert RecordingStudioEmbeddable::SendToDeveloper.allow?(actor)
  ensure
    Rails.cache = previous_cache
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_sender_name_uses_name_then_email_then_someone
    named = Struct.new(:full_name, :name, :email).new("Ada Lovelace", "Ada", "ada@example.com")
    assert_equal "Ada Lovelace", RecordingStudioEmbeddable::SendToDeveloper.sender_name(named)

    emailed = Struct.new(:email).new("ada@example.com")
    assert_equal "ada@example.com", RecordingStudioEmbeddable::SendToDeveloper.sender_name(emailed)

    blank = Object.new
    assert_equal "Someone", RecordingStudioEmbeddable::SendToDeveloper.sender_name(blank)
  end
end
