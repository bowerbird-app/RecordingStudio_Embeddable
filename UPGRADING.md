# Upgrading Recording Studio Embeddable

## 1.15.0

Bump `recording_studio_embeddable` to `1.15.0`. No migration.

The Embed screen can email the iframe snippet to a developer. The host must be able to send mail.

1. Set Action Mailer on the host: `delivery_method`, `default_url_options`, and `ActionMailer::Base.default[:from]` or `ApplicationMailer` `default from:`.
2. Leave `config.mail_from` blank to use that host from address. Set it when this gem should use a different from address.
3. For absolute iframe URLs on the Rails mount, set `config.public_url_host` or Rails URL options. Same lookup as 1.9.2.
4. Optional: `config.send_to_developer_rate_limit` (default 10) and `config.send_to_developer_rate_limit_window` (default 3600). The counter is per sender, in `Rails.cache`.

The gem does not store a recipient list. Featured In only needs this pin.

Earlier versions: see [CHANGELOG.md](CHANGELOG.md).
