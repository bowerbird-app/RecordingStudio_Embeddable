# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class Section < RecordingStudioAdmin::Section
      key "embeds"
      icon :chart_bar
      title "Embeds"
      subtitle "Who is embedding your pages, and where."
      blast_radius :site

      link :embeds_list,
           text: "Embeds",
           url: ->(context) { Queries.ranged_screen_url(context, "embeds_list") },
           style: :secondary
      link :embeds_sites,
           text: "Sites",
           url: ->(context) { Queries.ranged_screen_url(context, "embeds_sites") },
           style: :secondary
      # Detail screens stay off the hub. They enable only while their param is present.
      link :embeds_embed,
           text: "This embed",
           url: lambda { |context|
             Queries.ranged_screen_url(context, "embeds_embed", embed_id: Queries.param(context, :embed_id))
           },
           style: :secondary,
           visible_if: ->(context) { Queries.param(context, :embed_id).present? }
      link :embeds_site,
           text: "This site",
           url: ->(context) { Queries.ranged_screen_url(context, "embeds_site", host: Queries.param(context, :host)) },
           style: :secondary,
           visible_if: ->(context) { Queries.param(context, :host).present? }

      widget "widgets.embeds.totals", view_variant: :compact
      widget "widgets.embeds.views_over_time", view_variant: :compact
      widget "widgets.embeds.top_sites", view_variant: :compact
      widget "widgets.embeds.top_countries", view_variant: :compact
      widget "widgets.embeds.problems", view_variant: :compact
    end
  end
end
