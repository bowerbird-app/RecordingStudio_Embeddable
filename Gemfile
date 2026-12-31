# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in recording_studio_embeddable.gemspec
gemspec

# These gems are not published to RubyGems; resolve the gemspec pins from GitHub.
gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"
gem "recording_studio", "~> 7.12", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"
gem "recording_studio_accessible", "~> 0.71",
    github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.71.0"
# Per-type enable_embed contracts need API >= 1.29. Moveable and Icons are not on RubyGems.
gem "recording_studio_api", "~> 1.34",
    github: "bowerbird-app/RecordingStudio_api", tag: "v1.34.0"
# Artifacts 0.4.7 requires recording_studio < 7. 0.7.0 is the current pin.
gem "recording_studio_artifacts", "~> 0.7",
    github: "bowerbird-app/RecordingStudio_artifacts", tag: "v0.7.0"
gem "recording_studio_attachable", "~> 0.50",
    github: "bowerbird-app/RecordingStudio_attachable", tag: "v0.50.0"
gem "recording_studio_cache", "~> 0.11",
    github: "bowerbird-app/RecordingStudio_cache", tag: "v0.11.0"
gem "recording_studio_icons", "~> 0.6",
    github: "bowerbird-app/RecordingStudio_icons", tag: "v0.6.0"
gem "recording_studio_logs", "~> 0.10",
    github: "bowerbird-app/RecordingStudio_logs", tag: "v0.10.0"
gem "recording_studio_metrics", "~> 0.12",
    github: "bowerbird-app/RecordingStudio_metrics",
    tag: "v0.12.0"
gem "recording_studio_moveable", "~> 6.1",
    github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.2.0"
gem "recording_studio_publishable", "~> 1.19",
    github: "bowerbird-app/RecordingStudio_publishable", tag: "v1.19.0"
gem "recording_studio_trashable", "~> 1.3",
    github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.4.0"
gem "view_component", ">= 4.14", "< 5"

gem "devise"

gem "puma", "~> 8.2"
gem "sprockets-rails"

group :development, :test do
  gem "bundler-audit", require: false
  gem "debug"
  gem "simplecov", require: false
end

group :development do
  gem "rubocop", require: false
  gem "rubocop-rails", require: false
end
