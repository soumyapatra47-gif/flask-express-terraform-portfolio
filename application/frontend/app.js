const express = require("express");
const path = require("node:path");

function createApp(api = process.env.FLASK_API_URL || "http://127.0.0.1:5000") {
  const app = express();
  app.disable("x-powered-by");
  app.use(express.json({ limit: "16kb" }));
  app.use(express.static(path.join(__dirname, "public")));
  app.get("/api/health", (_req, res) => res.json({ status: "healthy", service: "express-frontend" }));

  async function proxy(req, res, endpoint) {
    try {
      const options = { method: req.method, signal: AbortSignal.timeout(4500) };
      if (["POST", "PUT"].includes(req.method)) {
        options.headers = {"Content-Type": "application/json"};
        options.body = JSON.stringify(req.body ?? null);
      }
      const response = await fetch(api.replace(/\/$/, "") + endpoint, options);
      if (response.status === 204) return res.sendStatus(204);
      const data = await response.json();
      return res.status(response.status).json(data);
    } catch (error) {
      console.error("Flask connection:", error.message);
      return res.status(503).json({ error: "Flask backend unavailable" });
    }
  }
  app.get("/api/backend-health", (req, res) => proxy(req, res, "/api/health"));
  app.all("/api/tasks", (req, res) => {
    if (!["GET", "POST"].includes(req.method)) return res.sendStatus(405);
    return proxy(req, res, "/api/tasks");
  });
  app.all("/api/tasks/:id", (req, res) => {
    if (!["GET", "PUT", "DELETE"].includes(req.method)) return res.sendStatus(405);
    return proxy(req, res, "/api/tasks/" + encodeURIComponent(req.params.id));
  });
  app.use((err, _req, res, _next) => res.status(err.status === 413 ? 413 : 400).json({error:"Invalid request"}));
  return app;
}
if (require.main === module) {
  createApp().listen(Number(process.env.PORT || 3000), "0.0.0.0", () => console.log("Express listening"));
}
module.exports = { createApp };
