
import { createFileRoute } from "@tanstack/react-router";
import { useState } from "react";
import { useAuth } from "../components/evolua/AuthProvider";
import type { FormEvent } from "react";
export const Route = createFileRoute("/login")({
  component: LoginPage,
});

function LoginPage() {
  const { login } = useAuth();

  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [submitting, setSubmitting] = useState(false);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError("");
    setSubmitting(true);

    try {
      await login(username.trim(), password);
      window.location.assign("/");
    } catch (err) {
      setError(err.message || "Login failed. Please try again.");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <main className="min-vh-100 d-flex align-items-center justify-content-center bg-light p-3">
      <div className="card border-0 shadow-sm w-100" style={{ maxWidth: 430 }}>
        <div className="card-body p-4 p-md-5">
          <div className="text-center mb-4">
            <h1 className="fw-bold mb-2">EVOLUA</h1>
            <p className="text-muted mb-0">
              Intelligent Stock Management System
            </p>
          </div>

          <h2 className="h4 fw-semibold mb-1">Welcome back</h2>
          <p className="text-muted mb-4">
            Sign in using your EVOLUA account.
          </p>

          {error && (
            <div className="alert alert-danger" role="alert">
              {error}
            </div>
          )}

          <form onSubmit={handleSubmit}>
            <div className="mb-3">
              <label htmlFor="username" className="form-label">
                Username
              </label>
              <input
                id="username"
                className="form-control"
                type="text"
                autoComplete="username"
                value={username}
                onChange={(event) => setUsername(event.target.value)}
                required
                disabled={submitting}
              />
            </div>

            <div className="mb-4">
              <label htmlFor="password" className="form-label">
                Password
              </label>
              <input
                id="password"
                className="form-control"
                type="password"
                autoComplete="current-password"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                required
                disabled={submitting}
              />
            </div>

            <button
              type="submit"
              className="btn btn-primary w-100"
              disabled={submitting || !username.trim() || !password}
            >
              {submitting ? "Signing in..." : "Sign in"}
            </button>
          </form>

          <p className="small text-muted text-center mt-4 mb-0">
            Access is provided by your EVOLUA administrator.
          </p>
        </div>
      </div>
    </main>
  );
}
