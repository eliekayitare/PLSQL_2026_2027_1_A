
import { useEffect } from "react";
import { useNavigate, useRouterState } from "@tanstack/react-router";

import { useAuth } from "./AuthProvider";
import { InventoryProvider } from "./InventoryProvider";
import { AppShell } from "./AppShell";

export function AuthBoundary({ children }) {
  const { user, loading } = useAuth();
  const pathname = useRouterState({
    select: (state) => state.location.pathname,
  });
  const navigate = useNavigate();

  const isLoginPage = pathname === "/login";

  useEffect(() => {
    if (loading) return;

    if (!user && !isLoginPage) {
      navigate({ to: "/login", replace: true });
    } else if (user && isLoginPage) {
      navigate({ to: "/", replace: true });
    }
  }, [loading, user, isLoginPage, navigate]);

  if (loading) {
    return (
      <div className="min-vh-100 d-flex align-items-center justify-content-center">
        <p className="text-muted">Checking your EVOLUA session...</p>
      </div>
    );
  }

  if (isLoginPage) {
    return user ? null : children;
  }

  if (!user) {
    return null;
  }

  return (
    <InventoryProvider>
      <AppShell>{children}</AppShell>
    </InventoryProvider>
  );
}
