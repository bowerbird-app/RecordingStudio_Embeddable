# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EmbedWidthInput
      def self.call(params:, sizing:)
        new(params: params, sizing: sizing).call
      end

      def initialize(params:, sizing:)
        @params = params
        @sizing = sizing
      end

      def call
        return unless params.key?(:width) && !params[:width].nil?

        stored, error = Styling::WidthMode.stored_width(params[:width])
        return "width #{error}" if error

        merged = stringify(sizing).merge("width" => stored, "height" => "auto")
        return if merged == stringify(sizing)

        merged
      end

      private

      attr_reader :params, :sizing

      def stringify(value)
        value.to_h.stringify_keys
      end
    end
  end
end
