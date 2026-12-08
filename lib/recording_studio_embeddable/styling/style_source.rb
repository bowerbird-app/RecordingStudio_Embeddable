# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Styling
    # How an embed gets its colours.
    #
    # The recordable declares one of three modes. The embed stores a choice
    # only when that declaration is :choice. Saved colour keys stay in
    # appearance either way, so switching back to custom restores them.
    class StyleSource
      KEY = "style_source"
      DECLARATIONS = %i[custom choice inherit].freeze
      CHOICES = %w[custom inherit].freeze

      def self.for(recording:, appearance: nil)
        new(recording: recording, appearance: appearance)
      end

      def initialize(recording:, appearance: nil)
        @declared = normalize_declaration(declaration_for(recording))
        @stored = normalize_choice(read_choice(appearance))
      end

      attr_reader :declared, :stored

      def effective
        case declared
        when :inherit then :inherit
        when :choice then stored == "inherit" ? :inherit : :custom
        else :custom
        end
      end

      def choosable?
        declared == :choice
      end

      def locked?
        declared == :inherit
      end

      def custom?
        effective == :custom
      end

      private

      def declaration_for(recording)
        RecordingStudioEmbeddable::Renderer.options_for(recording)[:embed_style_source]
      end

      def normalize_declaration(value)
        symbol = value.to_s.strip.downcase.to_sym
        DECLARATIONS.include?(symbol) ? symbol : :custom
      end

      def read_choice(appearance)
        return nil unless appearance.respond_to?(:to_h)

        hash = appearance.to_h
        hash[KEY] || hash[KEY.to_sym]
      end

      def normalize_choice(value)
        choice = value.to_s.strip.downcase
        CHOICES.include?(choice) ? choice : nil
      end
    end
  end
end
