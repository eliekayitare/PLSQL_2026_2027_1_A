
const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const morgan = require("morgan");

const authRoutes = require("./routes/auth.routes");
const analyticsRoutes = require("./routes/analytics.routes");
const forecastRoutes = require("./routes/forecast.routes");
const inventoryRoutes = require("./routes/inventory.routes");
const movementRoutes = require("./routes/movement.routes");
const chatbotRoutes = require("./routes/chatbot.routes");
const usersRoutes = require("./routes/users.routes");
const auditRoutes = require("./routes/audit.routes");
const settingsRoutes = require("./routes/settings.routes");
const salesRoutes = require("./routes/sales.routes");

const app = express();

// Security and request middleware
app.use(helmet());

app.use(
    cors({
        origin: process.env.FRONTEND_URL || true
    })
);

app.use(express.json({ limit: "1mb" }));
app.use(express.urlencoded({ extended: true }));
app.use(morgan("dev"));

// API health check
app.get("/", (req, res) => {
    res.json({
        message: "Welcome to EVOLUA API",
        status: "Running"
    });
});

// Registered API routes
app.use("/api/auth", authRoutes);
app.use("/api/analytics", analyticsRoutes);
app.use("/api/forecast", forecastRoutes);
app.use("/api/inventory", movementRoutes);
app.use("/api/inventory", inventoryRoutes);
app.use("/api/chatbot", chatbotRoutes);
app.use("/api/users", usersRoutes);
app.use("/api/audit-logs", auditRoutes);
app.use("/api/settings", settingsRoutes);
app.use("/api/sales", salesRoutes);

// Handle unknown routes
app.use((req, res) => {
    res.status(404).json({
        success: false,
        message: "API endpoint not found."
    });
});

// Central error handler
app.use((error, req, res, next) => {
    console.error("API Error:", error.message);

    res.status(error.statusCode || 500).json({
        success: false,
        message: error.statusCode
            ? error.message
            : "An internal server error occurred."
    });
});

module.exports = app;
