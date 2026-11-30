const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const morgan = require("morgan");

const authRoutes = require("./routes/auth.routes");
const analyticsRoutes = require("./routes/analytics.routes");
const forecastRoutes = require("./routes/forecast.routes");

const app = express();

app.use(helmet());

app.use(cors({
    origin: process.env.FRONTEND_URL || true
}));

app.use(express.json({ limit: "1mb" }));
app.use(morgan("dev"));

app.get("/", (req, res) => {
    res.json({
        message: "Welcome to EVOLUA API",
        status: "Running"
    });
});

app.use(helmet());
app.use(cors({ origin: process.env.FRONTEND_URL || true }));

// Parse incoming request bodies BEFORE routes
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

app.use(morgan("dev"));

// Routes
app.use("/api/auth", authRoutes);
app.use("/api/analytics", analyticsRoutes);
app.use("/api/forecast", forecastRoutes);

// Handle unknown routes.
app.use((req, res) => {
    res.status(404).json({
        success: false,
        message: "API endpoint not found."
    });
});

// Central error handler.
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