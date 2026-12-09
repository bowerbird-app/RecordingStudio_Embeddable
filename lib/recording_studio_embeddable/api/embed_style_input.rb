# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EmbedStyleInput
      CUSTOM_STYLE_ERROR = "font, colours, and width apply only when the style is custom."
      STYLE_SOURCE_ERROR = "style_source is only available when the type offers a choice."
      STYLING_DISABLED_ERROR = "Custom styling is disabled for this embed."
      STYLE_FIELDS = %i[style_source font colours width].freeze

      Result = Struct.new(:errors, :appearance, :sizing, :write_appearance, :write_sizing, keyword_init: true)

      def self.call(recording:, params:, embed:)
        new(recording: recording, params: params, embed: embed).call
      end

      def self.requested?(params)
        STYLE_FIELDS.any? { |key| params.key?(key) && !params[key].nil? }
      end

      def self.editable?(recording)
        global = RecordingStudioEmbeddable.configuration.allow_custom_styling
        per_recordable = Styling::RecordableDefaults.call(recording: recording)[:allow_custom_styling]
        ActiveModel::Type::Boolean.new.cast(global) && ActiveModel::Type::Boolean.new.cast(per_recordable)
      end

      def initialize(recording:, params:, embed:)
        @recording = recording
        @params = params
        @embed = embed
        @errors = []
        @write_appearance = false
        @write_sizing = false
      end

      def call
        return disabled_result unless self.class.editable?(recording)

        read_style
        Result.new(
          errors: errors,
          appearance: @appearance,
          sizing: @sizing,
          write_appearance: @write_appearance && errors.empty?,
          write_sizing: @write_sizing && errors.empty?
        )
      end

      private

      attr_reader :recording, :params, :embed, :errors

      def disabled_result
        Result.new(errors: [STYLING_DISABLED_ERROR], write_appearance: false, write_sizing: false)
      end

      def read_style
        choice = read_style_source
        return if choice == :invalid

        mode = choice.is_a?(String) ? choice.to_sym : current_style.effective
        if style_values_requested? && mode != :custom
          errors << CUSTOM_STYLE_ERROR
          return
        end

        incoming = {}
        incoming[Styling::StyleSource::KEY] = choice if choice.is_a?(String)
        apply_custom_values(incoming) if mode == :custom
        return if errors.any? || incoming.empty?

        merged = Styling::ValidateOverrides.merge(current_appearance, incoming)
        return if merged == stringify(current_appearance)

        @appearance = merged
        @write_appearance = true
      end

      def read_style_source
        return unless provided?(:style_source)

        value = params[:style_source].to_s.strip.downcase
        return if value.blank?

        unless current_style.choosable?
          errors << STYLE_SOURCE_ERROR
          return :invalid
        end

        return value if Styling::StyleSource::CHOICES.include?(value)

        errors << "style_source must be inherit or custom."
        :invalid
      end

      def style_values_requested?
        provided?(:font) || provided?(:colours) || provided?(:width)
      end

      def provided?(key)
        params.key?(key) && !params[key].nil?
      end

      def apply_custom_values(incoming)
        cleaned = EmbedAppearanceInput.call(recording: recording, params: params, errors: errors)
        incoming.merge!(cleaned)
        width = EmbedWidthInput.call(params: params, sizing: current_sizing)
        if width.is_a?(String)
          errors << width
        elsif width
          @sizing = width
          @write_sizing = true
        end
      end

      def current_style
        @current_style ||= Styling::StyleSource.for(recording: recording, appearance: current_appearance)
      end

      def current_appearance
        value = embed.appearance if embed.respond_to?(:appearance)
        value.respond_to?(:to_h) ? value.to_h : {}
      end

      def current_sizing
        value = embed.sizing if embed.respond_to?(:sizing)
        value.respond_to?(:to_h) ? value.to_h : {}
      end

      def stringify(value)
        value.to_h.stringify_keys
      end
    end
  end
end
