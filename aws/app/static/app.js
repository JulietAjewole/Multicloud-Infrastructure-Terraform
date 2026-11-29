const statusLabel = document.querySelector("#database-status");
const statusDetail = document.querySelector("#database-detail");
const statusIndicator = document.querySelector("#database-indicator");

async function refreshHealth() {
  statusLabel.textContent = "Checking";
  statusDetail.textContent = "Contacting the application database.";
  statusIndicator.dataset.state = "checking";

  try {
    const response = await fetch("/health", { cache: "no-store" });
    const health = await response.json();
    const connected = response.ok && health.database === "connected";

    statusLabel.textContent = connected ? "Connected" : "Unavailable";
    statusDetail.textContent = connected
      ? "The application can reach PostgreSQL."
      : "Database connectivity needs attention.";
    statusIndicator.dataset.state = connected ? "healthy" : "unhealthy";
  } catch {
    statusLabel.textContent = "Unavailable";
    statusDetail.textContent = "The health service could not be reached.";
    statusIndicator.dataset.state = "unhealthy";
  }
}

refreshHealth();
window.setInterval(refreshHealth, 30000);
