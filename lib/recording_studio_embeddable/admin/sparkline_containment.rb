# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # The compact Views chart is an Apex SVG with a fixed pixel width. That
    # width is wider than the hub card, so the line draws through the padding.
    # Scale the SVG into the slot with a viewBox instead.
    module SparklineContainment
      MARKER = "widgets.embeds.views_over_time"
      SNIPPET_ID = "embeddable-sparkline-containment"

      SNIPPET = <<~HTML.freeze
        <style id="#{SNIPPET_ID}">
          turbo-frame[src*="#{MARKER}"] .h-14.overflow-hidden {
            min-width: 0;
            max-width: 42%;
            width: 42%;
            flex: 0 1 42%;
            overflow: hidden;
          }
          turbo-frame[src*="#{MARKER}"] .apexcharts-canvas,
          turbo-frame[src*="#{MARKER}"] .apexcharts-svg {
            width: 100%;
            max-width: 100%;
            overflow: hidden;
          }
        </style>
        <script>
          (function () {
            var marker = #{MARKER.to_json};
            function slotFor(svg) {
              return svg.closest(".h-14");
            }
            function contain(svg) {
              var frame = svg.closest("turbo-frame");
              if (!frame || (frame.getAttribute("src") || "").indexOf(marker) === -1) return;
              if (svg.getAttribute("width") === "100%" && svg.getAttribute("viewBox")) return;
              var width = parseFloat(svg.getAttribute("data-embeddable-intrinsic-width") || svg.getAttribute("width"));
              var height = parseFloat(svg.getAttribute("data-embeddable-intrinsic-height") || svg.getAttribute("height"));
              if (!(width > 0) || !(height > 0)) return;
              svg.setAttribute("data-embeddable-intrinsic-width", width);
              svg.setAttribute("data-embeddable-intrinsic-height", height);
              svg.setAttribute("viewBox", "0 0 " + width + " " + height);
              svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
              svg.setAttribute("width", "100%");
              svg.setAttribute("height", "100%");
              svg.style.overflow = "hidden";
              var canvas = svg.closest(".apexcharts-canvas");
              if (canvas) {
                canvas.style.width = "100%";
                canvas.style.maxWidth = "100%";
                canvas.style.overflow = "hidden";
              }
              var slot = slotFor(svg);
              if (slot) {
                slot.style.minWidth = "0";
                slot.style.maxWidth = "42%";
                slot.style.width = "42%";
                slot.style.flex = "0 1 42%";
                slot.style.overflow = "hidden";
              }
            }
            function scan(root) {
              if (!root.querySelectorAll) return;
              root.querySelectorAll("svg.apexcharts-svg").forEach(contain);
            }
            function start() {
              scan(document);
              new MutationObserver(function (records) {
                records.forEach(function (record) {
                  record.addedNodes.forEach(function (node) {
                    if (node.nodeType !== 1) return;
                    if (node.matches && node.matches("svg.apexcharts-svg")) contain(node);
                    else scan(node);
                  });
                  if (record.target && record.target.matches && record.target.matches("svg.apexcharts-svg")) {
                    contain(record.target);
                  }
                });
              }).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["width"] });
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
