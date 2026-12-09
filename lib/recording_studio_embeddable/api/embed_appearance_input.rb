# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EmbedAppearanceInput
      def self.call(recording:, params:, errors:)
        new(recording: recording, params: params, errors: errors).call
      end

      def initialize(recording:, params:, errors:)
        @recording = recording
        @params = params
        @errors = errors
      end

      def call
        values = {}
        read_font(values)
        read_colours(values)
        return {} if values.empty?

        validation = Styling::ValidateOverrides.call(
          values: values,
          definitions: Styling::Definitions.for_validation(recording: recording)
        )
        validation.errors.each do |key, message|
          label = key == "font_family" ? "font" : key
          errors << "#{label} #{message}"
        end
        validation.valid? ? validation.cleaned : {}
      end

      private

      attr_reader :recording, :params, :errors

      def read_font(values)
        return unless provided?(:font)

        if definitions[:font_family]
          values["font_family"] = params[:font]
        else
          errors << "font is not an editable style option"
        end
      end

      def read_colours(values)
        return unless provided?(:colours)

        unless params[:colours].is_a?(Hash)
          errors << "colours must be a hash"
          return
        end

        params[:colours].each do |key, value|
          name = key.to_s
          definition = definitions[name.to_sym]
          if definition.nil?
            errors << "#{name} is not an editable style option"
          elsif definition[:type] != :color
            errors << "#{name} is not a colour"
          else
            values[name] = value
          end
        end
      end

      def provided?(key)
        params.key?(key) && !params[key].nil?
      end

      def definitions
        @definitions ||= Styling::Definitions.call(recording: recording)
      end
    end
  end
end
