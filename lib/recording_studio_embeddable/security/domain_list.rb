# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Security
    module DomainList
      module_function

      def normalize_lines(text)
        text.to_s.split(/\r?\n/).map { |line| normalize_entry(line) }.reject(&:blank?).uniq
      end

      def normalize_entries(values)
        Array(values).map { |entry| normalize_entry(entry) }.reject(&:blank?).uniq
      end

      def normalize_entry(value)
        input = value.to_s.strip
        return "" if input.blank?

        host = begin
          parsed = URI.parse(input)
          parsed.host.presence || parsed.path.to_s
        rescue URI::InvalidURIError
          input
        end

        host.to_s.downcase.sub(%r{/.*\z}, "").strip
      rescue URI::InvalidURIError
        input
      end
    end
  end
end
