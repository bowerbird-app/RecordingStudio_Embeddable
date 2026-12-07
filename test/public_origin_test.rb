# frozen_string_literal: true

require "test_helper"
require "active_record"
require_relative "../app/models/recording_studio_embeddable/application_record"
require_relative "../app/models/recording_studio_embeddable/embed"

class PublicOriginTest < Minitest::Test
  FakeRoutes = Struct.new(:default_url_options)
  FakeMailer = Struct.new(:default_url_options)
  FakeConfig = Struct.new(:action_mailer)
  FakeApp = Struct.new(:routes, :config)

  ARTIFACT_URL = "https://artifacts.example.test/recording_studio_artifacts/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"

  class RecordingProbe
    include RecordingStudioEmbeddable::RecordingMethods

    attr_accessor :embed
  end

  class EmbedForCode
    attr_reader :sizing

    def initialize(url:)
      @url = url
      @sizing = { "width" => "100%", "height" => "auto" }
    end

    def public_url(**)
      @url
    end

    def cdn_url_strategy?
      false
    end
  end

  def setup
    RecordingStudioEmbeddable.reset_configuration!
  end

  def teardown
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_origin_from_config_host
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"

    assert_equal "https://embeds.example.com", RecordingStudioEmbeddable::PublicOrigin.call(app: empty_app)
  end

  def test_origin_from_config_host_without_scheme_uses_https
    RecordingStudioEmbeddable.configuration.public_url_host = "embeds.example.com"

    assert_equal "https://embeds.example.com", RecordingStudioEmbeddable::PublicOrigin.call(app: empty_app)
  end

  def test_origin_from_config_host_keeps_protocol_and_port
    RecordingStudioEmbeddable.configuration.public_url_host = "http://localhost:3000"

    assert_equal "http://localhost:3000", RecordingStudioEmbeddable::PublicOrigin.call(app: empty_app)
  end

  def test_origin_from_routes_default_url_options
    app = app_with(routes: { host: "routes.example", protocol: "http", port: 3000 })

    assert_equal "http://routes.example:3000", RecordingStudioEmbeddable::PublicOrigin.call(app: app)
  end

  def test_origin_from_action_mailer_default_url_options
    app = app_with(mailer: { host: "mailer.example", protocol: "https" })

    assert_equal "https://mailer.example", RecordingStudioEmbeddable::PublicOrigin.call(app: app)
  end

  def test_config_host_wins_over_routes_and_mailer
    RecordingStudioEmbeddable.configuration.public_url_host = "https://config.example"
    app = app_with(
      routes: { host: "routes.example", protocol: "https" },
      mailer: { host: "mailer.example", protocol: "https" }
    )

    assert_equal "https://config.example", RecordingStudioEmbeddable::PublicOrigin.call(app: app)
  end

  def test_routes_win_over_mailer_when_config_host_is_blank
    app = app_with(
      routes: { host: "routes.example", protocol: "https" },
      mailer: { host: "mailer.example", protocol: "http", port: 80 }
    )

    assert_equal "https://routes.example", RecordingStudioEmbeddable::PublicOrigin.call(app: app)
  end

  def test_relative_fallback_when_nothing_sets_a_host
    assert_nil RecordingStudioEmbeddable::PublicOrigin.call(app: empty_app)
    assert_equal(
      "/recording_studio_embeddable/embeds/tok",
      RecordingStudioEmbeddable::PublicOrigin.url_for(
        "/recording_studio_embeddable/embeds/tok",
        app: empty_app
      )
    )
  end

  def test_embed_code_iframe_src_is_absolute_from_config_host
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
    url = RecordingStudioEmbeddable::PublicOrigin.url_for(
      "/recording_studio_embeddable/embeds/tok",
      app: empty_app
    )
    recording = RecordingProbe.new
    recording.embed = EmbedForCode.new(url: url)

    html = recording.embed_code

    assert_includes html, 'src="https://embeds.example.com/recording_studio_embeddable/embeds/tok"'
  end

  def test_dedicated_public_url_uses_origin_when_host_omitted
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"

    url = dedicated_embed.public_url

    assert_equal "https://embeds.example.com/recording_studio_embeddable/embeds/tok", url
  end

  def test_dedicated_public_url_falls_back_to_relative_path
    assert_equal "/recording_studio_embeddable/embeds/tok", dedicated_embed.public_url
  end

  def test_explicit_host_still_wins_on_dedicated_strategy
    RecordingStudioEmbeddable.configuration.public_url_host = "https://config.example"

    url = dedicated_embed.public_url(host: "caller.example", protocol: "http")

    assert_equal "http://caller.example/recording_studio_embeddable/embeds/tok", url
  end

  def test_cdn_strategy_keeps_artifact_url_and_ignores_origin
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
    embed = cdn_embed

    assert_equal ARTIFACT_URL, embed.public_url
    assert_equal ARTIFACT_URL, embed.public_url(host: "app.example.com", protocol: "https")
    refute_includes embed.public_url, "recording_studio_embeddable"
  end

  private

  def dedicated_embed
    embed = RecordingStudioEmbeddable::Embed.allocate
    embed.define_singleton_method(:cdn_url_strategy?) { false }
    embed.define_singleton_method(:dedicated_public_path) { "/recording_studio_embeddable/embeds/tok" }
    embed
  end

  def cdn_embed
    embed = RecordingStudioEmbeddable::Embed.allocate
    embed.define_singleton_method(:cdn_url_strategy?) { true }
    embed.define_singleton_method(:artifact_public_url) { ARTIFACT_URL }
    embed.define_singleton_method(:dedicated_public_path) { "/recording_studio_embeddable/embeds/tok" }
    embed
  end

  def empty_app
    app_with
  end

  def app_with(routes: {}, mailer: {})
    FakeApp.new(FakeRoutes.new(routes), FakeConfig.new(FakeMailer.new(mailer)))
  end
end
