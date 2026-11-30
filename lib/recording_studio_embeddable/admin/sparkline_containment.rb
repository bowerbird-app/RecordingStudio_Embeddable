# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # The compact Views chart sits in a fixed-width slot, so Apex draws a
    # pixel width that does not match the card. Give that slot the card's
    # content width and ask Apex to redraw at the slot's size.
    module SparklineContainment
      MARKER = "widgets.embeds.views_over_time"
      SNIPPET_ID = "embeddable-sparkline-containment"

      SNIPPET = <<~HTML.freeze
        <style id="#{SNIPPET_ID}">
          turbo-frame[src*="#{MARKER}"] .flex.items-center {
            display: block;
          }
          turbo-frame[src*="#{MARKER}"] .h-14.overflow-hidden {
            width: 100%;
            max-width: 100%;
            min-width: 0;
            height: 4.5rem;
            overflow: hidden;
          }
          turbo-frame[src*="#{MARKER}"] .apexcharts-canvas,
          turbo-frame[src*="#{MARKER}"] .apexcharts-svg {
            max-width: 100%;
            overflow: hidden;
          }
        </style>
        <script>
          (function () {
            var marker = #{MARKER.to_json};
            function chartFor(slot) {
              var host = slot.querySelector("[data-controller~='flat-pack--chart']");
              if (!host || !window.Stimulus || !window.Stimulus.getControllerForElementAndIdentifier) return null;
              var controller = window.Stimulus.getControllerForElementAndIdentifier(host, "flat-pack--chart");
              return controller && controller.chart;
            }
            function sizeChart(slot) {
              var width = Math.round(slot.clientWidth);
              var height = Math.round(slot.clientHeight);
              if (width < 40 || height < 20) return;
              var chart = chartFor(slot);
              if (!chart || typeof chart.updateOptions !== "function") return;
              var key = width + "x" + height;
              if (slot.getAttribute("data-embeddable-chart-size") === key) return;
              slot.setAttribute("data-embeddable-chart-size", key);
              chart.updateOptions({ chart: { width: width, height: height } }, false, false);
            }
            function watch(frame) {
              var slot = frame.querySelector(".h-14");
              if (!slot) return;
              sizeChart(slot);
              if (frame.getAttribute("data-embeddable-chart-watch")) return;
              frame.setAttribute("data-embeddable-chart-watch", "1");
              if (window.ResizeObserver) new ResizeObserver(function () { sizeChart(slot); }).observe(slot);
            }
            function scan() {
              document.querySelectorAll("turbo-frame").forEach(function (frame) {
                if ((frame.getAttribute("src") || "").indexOf(marker) === -1) return;
                watch(frame);
              });
            }
            function start() {
              scan();
              new MutationObserver(scan).observe(document.documentElement, { childList: true, subtree: true });
            }
            if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start);
            else start();
          })();
        </script>
      HTML

      module_function

      def install!
        return if defined?(@installed) && @installed

        @installed = true
        ActionController::Base.after_action do
          SparklineContainment.inject(response)
        end
      end

      def inject(response)
        return unless response.respond_to?(:media_type) && response.media_type.to_s.include?("html")
        return unless response.respond_to?(:body)

        body = response.body
        return unless body.is_a?(String)
        return unless body.include?(MARKER) && body.include?("</body>") && !body.include?(SNIPPET_ID)

        response.body = body.sub("</body>", "#{SNIPPET}</body>")
      end
    end
  end
end
