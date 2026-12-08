# frozen_string_literal: true

# Sample host resolver for the dummy app. Page stays on its own colours.
# Article can match the journal. Widget is locked to the press center.
class DummyEmbedTheme
  def self.resolve(recording:, embed:)
    return if recording.nil? && embed.nil?

    case recording&.recordable_type
    when "Article"
      {
        tokens: {
          background_color: "#fff7ed",
          text_color: "#7c2d12",
          accent_color: "#c2410c"
        },
        label: "Journal",
        url: "/journal/style"
      }
    when "Widget"
      {
        tokens: {
          background_color: "#042f2e",
          text_color: "#ccfbf1",
          accent_color: "#0f766e",
          accent_text_color: "#f0fdfa"
        },
        label: "Press center",
        url: "/press-center/style"
      }
    end
  end
end
