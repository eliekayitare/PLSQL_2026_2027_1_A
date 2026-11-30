import { useState } from "react";
import { Link, useLocation, useNavigate } from "@tanstack/react-router";
import { navigation } from "./navigation";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
export function AppShell({ children }) {
  const { pathname } = useLocation();
  const navigate = useNavigate();
  const { role, setRole, products, notice, setNotice } = useInventory();
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const [search, setSearch] = useState("");
  const [accountOpen, setAccountOpen] = useState(false);
  const [helpOpen, setHelpOpen] = useState(false);
  const currentPage = navigation.find((item) => item.path === pathname);
  const alertCount = products.filter((p) => p.quantity <= p.reorder).length;
  const searchResults = search.trim()
    ? products
        .filter((p) => `${p.name} ${p.sku}`.toLowerCase().includes(search.toLowerCase()))
        .slice(0, 5)
    : [];
  return (
    <div className="evolua-app">
      {sidebarOpen && <div className="sidebar-backdrop" onClick={() => setSidebarOpen(false)} />}
      <aside className={`app-sidebar ${sidebarOpen ? "is-open" : ""}`}>
        <Link to="/" className="brand">
          <span className="brand-symbol">
            <Icon name="box-seam" />
          </span>
          <span>
            EVOLUA<span className="brand-caption">STOCK MANAGEMENT</span>
          </span>
        </Link>
        <div className="workspace-switch">
          <span className="workspace-logo">E</span>
          <span>
            <strong>EVOLUA Workspace</strong>
            <small>Inventory workspace</small>
          </span>
          <Icon name="chevron-expand" />
        </div>
        <nav aria-label="Main navigation" className="sidebar-nav">
          {["OVERVIEW", "INVENTORY", "INTELLIGENCE", "ADMINISTRATION"].map((group) => (
            <div className="nav-group" key={group}>
              <div className="nav-group-label">{group}</div>
              {navigation
                .filter((item) => item.group === group && (!item.admin || role === "Administrator"))
                .map((item) => (
                  <Link
                    key={item.path}
                    to={item.path}
                    onClick={() => setSidebarOpen(false)}
                    className={`nav-item ${pathname === item.path ? "active" : ""}`}
                  >
                    <Icon name={item.icon} />
                    <span>{item.label}</span>
                    {item.path === "/alerts" && <span className="nav-count">{alertCount}</span>}
                    {item.path === "/chatbot" && <span className="ai-badge">AI</span>}
                  </Link>
                ))}
            </div>
          ))}
        </nav>
        <div className="sidebar-bottom">
          <Button variant="plain" className="help-link" onClick={() => setHelpOpen(true)}>
            <Icon name="question-circle" /> Help & resources <Icon name="arrow-up-right" />
          </Button>
          <div className="demo-status">
            <span className="status-dot" />
            <div>
              <strong>Demo workspace</strong>
              <small>No live database connected</small>
            </div>
            <Icon name="shield-check" />
          </div>
        </div>
      </aside>
      <div className="app-body">
        <header className="app-header">
          <div className="d-flex align-items-center gap-3">
            <Button
              variant="icon"
              className="mobile-menu"
              aria-label="Open navigation"
              onClick={() => setSidebarOpen(true)}
            >
              <Icon name="list" />
            </Button>
            <span className="breadcrumb-home">Workspace</span>
            <Icon name="chevron-right" />
            <span className="breadcrumb-current">{currentPage?.label || "EVOLUA"}</span>
          </div>
          <div className="header-tools">
            <div className="global-search">
              <Icon name="search" />
              <input
                aria-label="Search products"
                placeholder="Search anything..."
                value={search}
                onChange={(event) => setSearch(event.target.value)}
              />
              <span className="search-symbol">
                <Icon name="search" />
              </span>
              {search.trim() && (
                <div className="search-results">
                  {searchResults.length ? (
                    searchResults.map((p) => (
                      <Button
                        variant="plain"
                        key={p.id}
                        onClick={() => {
                          setSearch("");
                          navigate({ to: "/products" });
                        }}
                      >
                        <strong>{p.name}</strong>
                        <small>{p.sku}</small>
                      </Button>
                    ))
                  ) : (
                    <div className="p-3">No products found</div>
                  )}
                </div>
              )}
            </div>
            <Link
              to="/alerts"
              className="notification-button"
              aria-label={`${alertCount} stock alerts`}
            >
              <Icon name="bell" />
              <span />
            </Link>
            <span className="header-divider" />
            <div className="account-menu">
              <Button
                variant="plain"
                className="account-button"
                onClick={() => setAccountOpen(!accountOpen)}
                aria-expanded={accountOpen}
              >
                <span className="avatar">AM</span>
                <span className="account-copy">
                  <strong>Alex Morgan</strong>
                  <small>{role}</small>
                </span>
                <Icon name="chevron-down" />
              </Button>
              {accountOpen && (
                <div className="account-popover">
                  <strong>Preview a demo role</strong>
                  <small>Interface only · no sign-in</small>
                  <select
                    className="form-select mt-2"
                    aria-label="Demo role"
                    value={role}
                    onChange={(e) => {
                      setRole(e.target.value);
                      setAccountOpen(false);
                      navigate({ to: "/" });
                    }}
                  >
                    <option>Administrator</option>
                    <option>Inventory Manager</option>
                    <option>Stock Clerk</option>
                  </select>
                </div>
              )}
            </div>
          </div>
        </header>
        <main className="app-main">
          {notice && (
            <div className="app-notice" role="status">
              <Icon name="check-circle" />
              {notice}
              <Button
                variant="icon"
                aria-label="Dismiss notification"
                onClick={() => setNotice("")}
              >
                <Icon name="x" />
              </Button>
            </div>
          )}
          {children}
          <footer className="app-footer">
            <span>© 2026 EVOLUA. All rights reserved.</span>
            <span>
              <span className="status-dot" /> Demo data <span className="footer-separator">·</span>{" "}
              Last updated: Nov 23, 2026
            </span>
          </footer>
        </main>
      </div>
      {helpOpen && (
        <div className="modal-backdrop-custom">
          <section
            className="app-modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="help-title"
          >
            <div className="modal-heading">
              <h2 id="help-title">Help & resources</h2>
              <Button variant="icon" onClick={() => setHelpOpen(false)} aria-label="Close help">
                <Icon name="x-lg" />
              </Button>
            </div>
            <p>EVOLUA university demo workspace</p>
            <p>
              All records are demonstration data. Changes last until the page is refreshed. The
              future FastAPI and Oracle connection is not configured.
            </p>
            <p>For inventory support, contact your workspace administrator.</p>
            <Button onClick={() => setHelpOpen(false)}>Got it</Button>
          </section>
        </div>
      )}
    </div>
  );
}
