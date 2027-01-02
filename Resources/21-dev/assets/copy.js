// Progressive enhancement for CodeBlock copy controls (spec 011).
// Deferred by BasePage. Reveals each panel's control only when the Clipboard
// API exists and the panel's <code> has non-empty text; copies textContent
// verbatim so the payload is byte-identical to the visible sample.
// Served under a content-hashed filename (spec 017): references are
// rewritten at build time, so edit this file freely — no manual renaming.
(function () {
  "use strict";

  var clipboard = navigator.clipboard;
  if (!clipboard || typeof clipboard.writeText !== "function") return;

  var bound = typeof WeakSet === "function" ? new WeakSet() : null;

  function announce(status, message) {
    if (!status) return;
    status.textContent = "";
    setTimeout(function () { status.textContent = message; }, 0);
  }

  Array.prototype.forEach.call(
    document.querySelectorAll("[data-copy-button]"),
    function (button) {
      if (bound ? bound.has(button) : button.dataset.copyBound) return;
      if (bound) bound.add(button); else button.dataset.copyBound = "1";

      var panel = button.closest("[data-code-block]");
      var code = panel && panel.querySelector("code");
      if (!code || !code.textContent || !code.textContent.trim()) return;

      // Reveal the strip wrapper and the button (both carry `hidden`).
      // Inactive tab panels hide via CSS class on an ancestor, so their
      // controls stay unexposed even though this runs for every panel.
      var hidden = panel.querySelectorAll("[hidden]");
      for (var i = 0; i < hidden.length; i++) hidden[i].removeAttribute("hidden");

      var status = panel.querySelector('[role="status"]');
      button.addEventListener("click", function () {
        clipboard.writeText(code.textContent).then(
          function () { announce(status, "Copied"); },
          function () { announce(status, "Copy failed — select the code and copy it manually."); }
        );
      });
    }
  );
})();
