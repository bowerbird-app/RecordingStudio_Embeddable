# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Styling
    class ResolveTheme
      Result = Struct.new(
        :tokens,
        :sources,
        :mode,
        :choosable,
        :locked,
        :label,
        :url,
        :inherited,
        keyword_init: true
      )

      def self.call(...)
        new(...).call
      end

      def initialize(recording:, embed: nil, definitions: Definitions.call(recording: recording))
        @recording = recording
        @embed = embed
        @definitions = normalize_definitions(definitions)
      end

      def call
        values = {}
        sources = {}
        source = StyleSource.for(recording: recording, appearance: appearance_hash)
        inherited_theme = inherited_from_host(source)

        apply_layer!(values, sources, recordable_theme, "recordable")
        if source.custom?
          apply_layer!(values, sources, appearance_hash, "embed")
        else
          apply_layer!(values, sources, inherited_theme[:tokens], "inherited")
        end

        Result.new(
          tokens: values.symbolize_keys,
          sources: sources.symbolize_keys,
          mode: source.effective,
          choosable: source.choosable?,
          locked: source.locked?,
          label: inherited_theme[:label],
          url: inherited_theme[:url],
          inherited: inherited_theme[:tokens].slice(*definitions.keys).symbolize_keys
        )
      end

      private

      attr_reader :recording, :embed, :definitions

      def recordable_theme
        @recordable_theme ||= normalize(RecordableDefaults.call(recording: recording)[:defaults])
      end

      def appearance_hash
        return {} unless embed.respond_to?(:appearance)

        normalize(embed.appearance)
      end

      def inherited_from_host(source)
        return { tokens: {}, label: nil, url: nil } if source.declared == :custom

        InheritedTheme.call(recording: recording, embed: embed)
      end

      def apply_layer!(values, sources, layer, source)
        layer.each do |key, value|
          next unless definitions.key?(key.to_s)
          next if value.nil?

          values[key] = value
          sources[key] = source
        end
      end

      def normalize_definitions(definitions)
        return {} unless definitions.respond_to?(:to_h)

        definitions.to_h.transform_keys(&:to_s)
      end

      def normalize(theme)
        return {} unless theme.respond_to?(:to_h)

        theme.to_h.transform_keys(&:to_s)
      end
    end
  end
end
