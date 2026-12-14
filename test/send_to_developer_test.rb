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
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("not-an-email")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?("")
    refute RecordingStudioEmbeddable::SendToDeveloper.valid_email?(nil)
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
end
