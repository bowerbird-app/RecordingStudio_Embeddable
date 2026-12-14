# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Management
    class EmbedsController < RecordingStudioEmbeddable::ApplicationController
      include RecordingStudioEmbeddable::ManagementModalHelper

      before_action :load_management_target
      before_action :authorize_management!
      before_action :assign_tab_access

      layout :management_layout

      def show
        unless @recording.respond_to?(:embeddable?) && @recording.embeddable?
          head :not_found
          return
        end

        if management_prefetch_request?
          head :no_content
          return
        end

        embed = @recording.ensure_embed!(actor: management_actor)
        redirect_to recording_studio_embeddable_management_screen_path(
          embed,
          requested_management_tab,
          **preserved_management_query
        )
      rescue RecordingStudioEmbeddable::NotEmbeddableError
        head :not_found
      end

      def edit; end

      def styling
        return render_locked_tab(:styling) if @styling_tab.locked?

        build_styling_state
      end

      def settings; end

      def floating
        return head(:not_found) unless floating_screen?

        build_floating_state
      end

      def floating_preview
        return head(:not_found) unless floating_screen?

        @recording = @embed.parent_recording
        response.delete_header("X-Frame-Options")
        response.set_header("Content-Security-Policy", "frame-ancestors 'self'")
        render layout: false
      end

      def update_floating
        return head(:not_found) unless floating_screen?

        @embed.floating_enabled = ActiveModel::Type::Boolean.new.cast(params.dig(:embed, :floating_enabled))
        submitted = floating_settings_params
        checked = Floating::Schema.validate(submitted, @embed.parent_recording)
        @embed.floating = checked.valid? ? checked.settings : submitted
        if @embed.persist_changes
          redirect_to recording_studio_embeddable_management_screen_path(@embed, :floating),
                      notice: t("recording_studio.embeddable.flashes.launcher_updated",
                                label: floating_label)
        else
          build_floating_state
          render :floating, status: :unprocessable_entity
        end
      end

      def stats
        return render_locked_tab(:stats) if @stats_tab.locked?

        build_stats_chart_state
      end

      def update
        form_context = params[:form_context].to_s
        apply_embed_params
        if @embed.persist_changes
          if form_context == "settings"
            redirect_to recording_studio_embeddable_management_screen_path(@embed, :settings),
                        notice: t("recording_studio.embeddable.flashes.settings_updated",
                                  default: "Embed settings updated.")
          else
            redirect_to recording_studio_embeddable_management_screen_path(@embed, :edit),
                        notice: t("recording_studio.embeddable.flashes.settings_updated",
                                  default: "Embed settings updated.")
          end
        elsif form_context == "settings"
          render :settings, status: :unprocessable_entity
        else
          render :edit, status: :unprocessable_entity
        end
      end

      def preview
        if ActiveModel::Type::Boolean.new.cast(params[:document])
          render_embed_document
        else
          @recording = @embed.parent_recording
        end
      end

      def send_to_developer
        unless sendable_embed?
          head :not_found
          return
        end

        email = params[:email].to_s.strip
        unless RecordingStudioEmbeddable::SendToDeveloper.valid_email?(email)
          @send_to_developer_email = email
          @send_to_developer_error = t(
            "recording_studio.embeddable.management.edit.send_to_developer_invalid_email",
            default: "That doesn't look like an email."
          )
          render :edit, status: :unprocessable_entity
          return
        end

        unless RecordingStudioEmbeddable::SendToDeveloper.allow?(management_actor)
          flash.now[:alert] = t(
            "recording_studio.embeddable.flashes.send_to_developer_rate_limited",
            default: "That's enough sends for now. Try again in an hour."
          )
          render :edit, status: :too_many_requests
          return
        end

        RecordingStudioEmbeddable::DeveloperMailer.embed_code(
          to: email,
          title: send_to_developer_title,
          instructions: send_to_developer_instructions,
          embed_code: @recording.embed_code,
          sender_name: send_to_developer_sender_name
        ).deliver_later

        redirect_to recording_studio_embeddable_management_screen_path(@embed, :edit),
                    notice: t(
                      "recording_studio.embeddable.flashes.sent_to_developer",
                      email: email,
                      default: "Sent to %{email}" # rubocop:disable Style/FormatStringToken -- I18n interpolation
                    )
      end

      def update_styling
        if @styling_tab.locked?
          render_locked_tab(:styling, status: :forbidden)
          return
        end

        build_styling_state
        submitted = appearance_keeping_saved_colours(styling_appearance_params.to_h.stringify_keys)
        validation_definitions = Styling::Definitions.for_validation(recording: @recording)
        validation = Styling::ValidateOverrides.call(values: submitted, definitions: validation_definitions)
        unless validation.valid?
          @styling_errors = validation.errors
          render :styling, status: :unprocessable_entity
          return
        end

        if sizing_override_applies?
          apply_style_sizing_params
          if @styling_errors.present?
            render :styling, status: :unprocessable_entity
            return
          end
        end
        persist_embed_overrides(validation.cleaned)
      end

      private

      def render_embed_document
        Renderer.apply_template_variables(self, @embed)
        response.delete_header("X-Frame-Options")
        response.set_header("Content-Security-Policy", "frame-ancestors 'self'")
        render Renderer.resolve(@parent_recording, @embed),
               formats: [:html],
               layout: Renderer.layout_for(@parent_recording, @embed)
      end

      def management_layout
        if recording_studio_embeddable_management_modal_request?
          "recording_studio_embeddable/management_modal"
        else
          recording_studio_resolved_layout
        end
      end

      def assign_tab_access
        @stats_tab = RecordingStudioEmbeddable::TabGate.call(
          screen: :stats,
          controller: self,
          recording: @recording
        )
        @styling_tab = RecordingStudioEmbeddable::TabGate.call(
          screen: :styling,
          controller: self,
          recording: @recording
        )
      end

      def render_locked_tab(screen, status: :ok)
        template = screen == :styling ? :styling : :stats
        render template, formats: [:html], status: status
      end

      def authorize_management!
        authorizer = RecordingStudioEmbeddable.configuration.management_authorizer
        allowed = authorizer.respond_to?(:call) &&
                  authorizer.call(controller: self, recording: @recording)
        head :not_found unless allowed
      rescue StandardError
        head :not_found
      end

      def load_management_target
        if action_name == "show"
          @recording = find_management_recording(params[:recording_id])
        else
          @embed = Embed.find(params[:id])
          @recording = @embed.parent_recording
        end
        head :not_found unless @recording
      end

      def find_management_recording(id)
        return if id.blank?
        return unless defined?(RecordingStudio::Recording)

        RecordingStudio::Recording.find_by(id: id)
      rescue ArgumentError
        nil
      end

      def management_actor
        return unless respond_to?(:current_user, true)

        send(:current_user)
      end

      def requested_management_tab
        tab = params[:tab].to_s.strip
        symbol = tab.to_sym
        return symbol if tab.present? && SCREEN_ROUTES.key?(symbol) && symbol != :update

        :edit
      end

      def preserved_management_query
        query = {}
        query[:modal] = params[:modal] if params[:modal].present?
        query
      end

      def management_prefetch_request?
        %w[Sec-Purpose X-Sec-Purpose Purpose].any? do |name|
          request.headers[name].to_s.split(/[;,\s]+/).any? { |token| token.casecmp("prefetch").zero? }
        end
      end

      def apply_embed_params
        permitted = embed_params.to_h.symbolize_keys
        enabled_param = params.dig(:embed, :enabled)
        permitted[:enabled] = if enabled_param.nil?
                                false
                              else
                                ActiveModel::Type::Boolean.new.cast(enabled_param)
                              end

        if permitted.key?(:allowed_embedder_domains_text)
          permitted[:allowed_embedder_domains] =
            Security::DomainList.normalize_lines(permitted.delete(:allowed_embedder_domains_text))
        end

        if permitted.key?(:blocked_embedder_domains_text)
          permitted[:blocked_embedder_domains] =
            Security::DomainList.normalize_lines(permitted.delete(:blocked_embedder_domains_text))
        end

        scalar_embed_param_names.each do |name|
          @embed.public_send("#{name}=", permitted[name]) if permitted.key?(name)
        end
        json_embed_param_names.each do |name|
          @embed.public_send("#{name}=", permitted[name]) if permitted.key?(name)
        end
      end

      def scalar_embed_param_names
        %i[
          enabled
          embed_url_strategy
          default_embed_mode
          inherit_global_domains
          inherit_capability_domains
        ]
      end

      def json_embed_param_names
        %i[
          allowed_embed_modes
          allowed_embedder_domains
          blocked_embedder_domains
          sizing
          cache_settings
          logging_settings
        ]
      end

      def embed_params
        params.require(:embed).permit(
          :enabled,
          :allowed_embedder_domains_text,
          :blocked_embedder_domains_text,
          :embed_url_strategy,
          :default_embed_mode,
          :inherit_global_domains,
          :inherit_capability_domains,
          allowed_embed_modes: [],
          allowed_embedder_domains: [],
          blocked_embedder_domains: [],
          sizing: {},
          cache_settings: {},
          logging_settings: {}
        )
      end

      def floating_screen?
        @embed.parent_recording.respond_to?(:floating_capable?) && @embed.parent_recording.floating_capable?
      end

      def floating_label
        Floating::HostSettings.for(@embed.parent_recording).fetch("label")
      end

      def build_floating_state
        @recording = @embed.parent_recording
        @floating = @embed.floating_settings
      end

      def floating_settings_params
        raw = params.fetch(:embed, {}).fetch(:floating, {})
        permitted = if raw.respond_to?(:permit)
                      raw.permit(:position)
                    else
                      {}
                    end
        { "position" => permitted[:position].to_s.presence }.compact
      end

      def appearance_keeping_saved_colours(submitted)
        return submitted.slice(Styling::StyleSource::KEY) if submitted[Styling::StyleSource::KEY] == "inherit"

        submitted
      end

      def styling_appearance_params
        appearance = params.fetch(:embed, {}).fetch(:appearance, {})
        return appearance.to_h unless appearance.is_a?(ActionController::Parameters)

        # Styling::ValidateOverrides is the allowlist for accepted keys/values.
        appearance.permit!.to_h
      end

      def build_stats_chart_state
        @stats_range_picker = stats_range_picker
        @stats_range = stats_range
        @stats_granularity = stats_granularity
        @stats_viewer_filter = stats_viewer_filter
        @stats_range_options = {
          "7d" => t("recording_studio.embeddable.management.stats.ranges.seven_days", default: "Last 7 days"),
          "30d" => t("recording_studio.embeddable.management.stats.ranges.thirty_days", default: "Last 30 days"),
          "90d" => t("recording_studio.embeddable.management.stats.ranges.ninety_days", default: "Last 90 days")
        }
        @stats_granularity_options = {
          "day" => t("recording_studio.embeddable.management.stats.granularities.day", default: "Per day"),
          "week" => t("recording_studio.embeddable.management.stats.granularities.week", default: "Per week"),
          "month" => t("recording_studio.embeddable.management.stats.granularities.month", default: "Per month")
        }
        @stats_viewer_options = {
          "all" => t("recording_studio.embeddable.management.stats.viewers.all", default: "All views"),
          "unique" => t("recording_studio.embeddable.management.stats.viewers.unique", default: "Unique views"),
          "humans" => t("recording_studio.embeddable.management.stats.viewers.humans", default: "Humans only"),
          "bots" => t("recording_studio.embeddable.management.stats.viewers.bots", default: "Bots only")
        }

        @stats_from_date = parse_stats_date(params[:from])
        @stats_to_date = parse_stats_date(params[:to])

        @stats_custom_range = @stats_from_date.present? && @stats_to_date.present?
        if @stats_custom_range
          @stats_from_date, @stats_to_date = @stats_to_date, @stats_from_date if @stats_from_date > @stats_to_date
          @stats_from_date = @stats_to_date - 365 if (@stats_to_date - @stats_from_date).to_i > 365

          from_time = @stats_from_date.beginning_of_day
          to_time = @stats_to_date.end_of_day
        else
          from_time = stats_from_time(@stats_range)
          to_time = Time.current
        end

        relation = RecordingStudioEmbeddable::EmbeddableViewLog.where(embed: @embed)
        relation = relation.where(viewed_at: from_time..to_time)
        relation = relation.humans if @stats_viewer_filter == "humans"
        relation = relation.bots if @stats_viewer_filter == "bots"

        grouped_counts = RecordingStudioEmbeddable::EmbeddableViewLog.counts_by_period(
          relation,
          granularity: @stats_granularity,
          unique_viewers: @stats_viewer_filter == "unique"
        )
        periods = stats_periods(from_time.to_date, to_time.to_date, @stats_granularity)

        @stats_chart_categories = periods.map { |period| stats_bucket_label(period, @stats_granularity) }
        @stats_chart_points = periods.map { |period| grouped_counts.fetch(period, 0) }
        @stats_chart_total = @stats_chart_points.sum
        @stats_chart_series = [{ name: @stats_viewer_options.fetch(@stats_viewer_filter), data: @stats_chart_points }]
        @stats_geo_rows = RecordingStudioEmbeddable::EmbeddableViewLog.country_totals(relation)
        @stats_subtitle_range =
          if @stats_custom_range
            "#{@stats_from_date.strftime('%b %-d, %Y')} to #{@stats_to_date.strftime('%b %-d, %Y')}"
          else
            @stats_range_options.fetch(@stats_range).downcase
          end
      end

      def stats_range_picker
        value = params[:range].to_s
        return value if %w[7d 30d 90d custom].include?(value)

        "30d"
      end

      def stats_range
        value = stats_range_picker
        return "30d" if value == "custom"

        value
      end

      def stats_viewer_filter
        value = params[:viewer].to_s
        return value if %w[all unique humans bots].include?(value)

        "all"
      end

      def stats_granularity
        value = params[:granularity].to_s
        return value if %w[day week month].include?(value)

        "day"
      end

      def stats_periods(start_date, end_date, granularity)
        case granularity
        when "week"
          periods = []
          cursor = start_date.beginning_of_week
          while cursor <= end_date
            periods << cursor
            cursor += 7.days
          end
          periods
        when "month"
          periods = []
          cursor = start_date.beginning_of_month
          while cursor <= end_date
            periods << cursor
            cursor = cursor.next_month.beginning_of_month
          end
          periods
        else
          (start_date..end_date).to_a
        end
      end

      def stats_bucket_label(bucket, granularity)
        case granularity
        when "week"
          t(
            "recording_studio.embeddable.management.stats.week_of",
            date: bucket.strftime("%b %-d"),
            default: "Week of %{date}" # rubocop:disable Style/FormatStringToken -- I18n interpolation
          )
        when "month"
          bucket.strftime("%b %Y")
        else
          bucket.strftime("%b %-d")
        end
      end

      def stats_from_time(range)
        case range
        when "7d" then 6.days.ago.beginning_of_day
        when "90d" then 89.days.ago.beginning_of_day
        else 29.days.ago.beginning_of_day
        end
      end

      def parse_stats_date(raw_value)
        return nil if raw_value.blank?

        Date.iso8601(raw_value.to_s)
      rescue ArgumentError
        nil
      end

      def build_styling_state
        @recording = @embed.parent_recording
        @parent_recordable = @recording&.recordable if @recording.respond_to?(:recordable)
        @recordable = @parent_recordable
        assign_recordable_instance_variable

        @styling_definitions = visible_styling_definitions
        @font_swatch_options = Styling::Tokens::FONT_SWATCH_OPTIONS
        @styling_overrides = @embed.appearance.to_h.stringify_keys
        defaults = RecordingStudioEmbeddable::Styling::RecordableDefaults.call(recording: @recording)
        @recordable_style_defaults = defaults[:defaults].to_h.stringify_keys
        resolved = Styling::ResolveTheme.call(recording: @recording, embed: @embed)
        @resolved_theme = resolved.tokens.stringify_keys
        @theme_sources = resolved.sources.stringify_keys
        @style_mode = resolved.mode
        @style_choosable = resolved.choosable
        @style_locked = resolved.locked
        @style_label = resolved.label
        @style_url = resolved.url
        @inherited_theme = resolved.inherited.stringify_keys
        @styling_editable = styling_editable?
        @styling_errors = {} if @styling_errors.nil?
        sizing = @embed.sizing.to_h.with_indifferent_access
        @preview_width = Styling::WidthMode.applied_width(recording: @recording, embed: @embed)
        @editor_width = sizing[:width].presence || @preview_width
        @width_mode = Styling::WidthMode.mode_for(@editor_width)
        @custom_width_value = @width_mode == Styling::WidthMode::CUSTOM ? @editor_width.to_s : ""
        @styling_preview_css_map = styling_preview_css_map
      end

      def sizing_override_applies?
        source = Styling::StyleSource.for(recording: @embed.parent_recording, appearance: @embed.appearance)
        return false if source.locked?
        return true unless source.choosable?

        params.dig(:embed, :appearance, :style_source).to_s == "custom"
      end

      def apply_style_sizing_params
        width, error = Styling::WidthMode.stored_width(params.dig(:embed, :sizing, :width))
        if error
          @styling_errors = { "width" => error }
          return
        end

        current = @embed.sizing.to_h.stringify_keys
        @embed.sizing = current.merge("width" => width, "height" => "auto")
      end

      def styling_preview_css_map
        map = {}
        visible_styling_definitions.each do |key, definition|
          next unless definition[:type] == :color

          css_variable = definition[:css_variable].presence
          map[key.to_s] = css_variable if css_variable.present?
        end
        map["font_family"] = "font-family" if visible_styling_definitions.key?(:font_family)
        map
      end

      def visible_styling_definitions
        RecordingStudioEmbeddable::Styling::Definitions.call(recording: @recording)
      end

      def styling_editable?
        global = RecordingStudioEmbeddable.configuration.allow_custom_styling
        per_recordable = Styling::RecordableDefaults.call(recording: @recording)[:allow_custom_styling]
        ActiveModel::Type::Boolean.new.cast(global) && ActiveModel::Type::Boolean.new.cast(per_recordable)
      end

      def persist_embed_overrides(cleaned_values)
        unless @styling_editable
          redirect_to recording_studio_embeddable_management_screen_path(@embed, :styling),
                      alert: t("recording_studio.embeddable.flashes.styling_disabled",
                               default: "Custom styling is disabled for this embed.")
          return
        end

        @embed.appearance = Styling::ValidateOverrides.merge(@embed.appearance.to_h.stringify_keys, cleaned_values)

        if @embed.persist_changes
          redirect_to recording_studio_embeddable_management_screen_path(@embed, :styling),
                      notice: t("recording_studio.embeddable.flashes.styling_updated",
                                default: "Embed styling updated.")
        else
          @styling_errors = @embed.errors.to_hash
          render :styling, status: :unprocessable_entity
        end
      end

      def sendable_embed?
        @embed&.enabled? && @recording.respond_to?(:embeddable?) && @recording.embeddable?
      end

      def send_to_developer_instructions
        t("recording_studio.embeddable.management.edit.embed_code_help")
      end

      def send_to_developer_title
        recordable = @recording.try(:recordable)
        recordable.try(:title).presence ||
          recordable.try(:name).presence ||
          t("recording_studio.embeddable.common.embedded_recording", default: "Embedded recording")
      end

      def send_to_developer_sender_name
        actor = management_actor
        actor.try(:name).presence ||
          actor.try(:email).presence ||
          t("recording_studio.embeddable.mail.send_to_developer.someone", default: "Someone")
      end

      def assign_recordable_instance_variable
        return unless @parent_recordable.respond_to?(:model_name)

        instance_variable_set(:"@#{@parent_recordable.model_name.element}", @parent_recordable)
      end
    end
  end
end
