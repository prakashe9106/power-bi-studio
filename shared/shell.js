// Shared sidebar/navigation shell for Power BI Studio module pages.
// Plain script (no build step) so it works over file:// as well as serve.ps1.

var PBI_MODULE_GROUPS = [
  {
    label: "Build",
    modules: [
      { key: "ai-workspace", name: "AI Workspace", file: "index.html", icon: "✨" },
      { key: "dataset-analyzer", name: "Dataset Analyzer", file: "dataset-analyzer.html", icon: "🗂️" },
      { key: "model-designer", name: "Model Designer", file: "model-designer.html", icon: "🔗" },
      { key: "dax-studio", name: "DAX Studio", file: "dax-studio.html", icon: "ƒx" },
      { key: "deneb-studio", name: "Deneb Studio", file: "deneb-studio.html", icon: "📈" },
      { key: "visual-builder", name: "Visual Builder", file: "visual-builder.html", icon: "🧩" },
      { key: "theme-studio", name: "Theme Studio", file: "theme-studio.html", icon: "🎨" },
      { key: "svg-icon-studio", name: "SVG & Icon Studio", file: "svg-icon-studio.html", icon: "🖼️" },
      { key: "dashboard-designer", name: "Dashboard Designer", file: "dashboard-designer.html", icon: "🧱" }
    ]
  },
  {
    label: "Document & Optimize",
    modules: [
      { key: "documentation-generator", name: "Documentation Generator", file: "documentation-generator.html", icon: "📄" },
      { key: "performance-analyzer", name: "Performance Analyzer", file: "performance-analyzer.html", icon: "⚡" },
      { key: "ai-report-builder", name: "AI Report Builder", file: "ai-report-builder.html", icon: "🤖" },
      { key: "ai-assistant", name: "AI Assistant", file: "ai-assistant.html", icon: "💬" }
    ]
  },
  {
    label: "Share & Manage",
    modules: [
      { key: "template-marketplace", name: "Template Marketplace", file: "template-marketplace.html", icon: "🏪" },
      { key: "team-workspace", name: "Team Workspace", file: "team-workspace.html", icon: "👥" },
      { key: "deployment-center", name: "Deployment Center", file: "deployment-center.html", icon: "🚀" },
      { key: "learning-center", name: "Learning Center", file: "learning-center.html", icon: "🎓" }
    ]
  }
];

var PBI_SIDEBAR_COLLAPSE_KEY = "pbi_studio_sidebar_collapsed";

function initShell(activeKey) {
  var sidebar = document.getElementById("shell-sidebar");
  if (!sidebar) return;

  var groupsHtml = PBI_MODULE_GROUPS.map(function (group) {
    var linksHtml = group.modules.map(function (m) {
      var cls = m.key === activeKey ? "active" : "";
      return '<a class="' + cls + '" href="' + m.file + '" title="' + m.name + '">' +
        '<span class="nav-icon">' + m.icon + '</span>' +
        '<span class="nav-label">' + m.name + '</span>' +
        '</a>';
    }).join("");
    return '<div class="shell-nav-group-label">' + group.label + '</div>' + linksHtml;
  }).join("");

  sidebar.innerHTML =
    '<div class="shell-brand">' +
      '<span class="dot"></span>' +
      '<span class="brand-label">Power BI Studio</span>' +
      '<button type="button" class="shell-collapse-btn" id="shell-collapse-btn" title="Collapse sidebar">&laquo;</button>' +
    '</div>' +
    '<nav class="shell-nav">' + groupsHtml + '</nav>';

  var collapseBtn = document.getElementById("shell-collapse-btn");
  var collapsed = localStorage.getItem(PBI_SIDEBAR_COLLAPSE_KEY) === "1";

  function applyState() {
    sidebar.classList.toggle("collapsed", collapsed);
    collapseBtn.innerHTML = collapsed ? "&raquo;" : "&laquo;";
    collapseBtn.title = collapsed ? "Expand sidebar" : "Collapse sidebar";
  }
  applyState();

  collapseBtn.addEventListener("click", function () {
    collapsed = !collapsed;
    localStorage.setItem(PBI_SIDEBAR_COLLAPSE_KEY, collapsed ? "1" : "0");
    applyState();
  });
}
