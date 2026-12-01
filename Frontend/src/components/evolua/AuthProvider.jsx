
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
} from "react";

import {
  clearToken,
  getCurrentUser,
  loginRequest,
  saveToken,
} from "../../services/api";

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);

  const logout = useCallback(() => {
    clearToken();
    setUser(null);
  }, []);

  useEffect(() => {
    let active = true;

    async function restoreSession() {
      if (!localStorage.getItem("evolua_access_token")) {
        if (active) setLoading(false);
        return;
      }

      try {
        const response = await getCurrentUser();

        if (active) {
          setUser(response.data);
        }
      } catch {
        clearToken();

        if (active) {
          setUser(null);
        }
      } finally {
        if (active) setLoading(false);
      }
    }

    restoreSession();

    return () => {
      active = false;
    };
  }, []);

  useEffect(() => {
    function handleUnauthorized() {
      setUser(null);
    }

    window.addEventListener("evolua:unauthorized", handleUnauthorized);

    return () => {
      window.removeEventListener(
        "evolua:unauthorized",
        handleUnauthorized
      );
    };
  }, []);

  async function login(username, password) {
    const response = await loginRequest(username, password);
    const { token, user: loggedInUser } = response.data;

    if (!token || !loggedInUser) {
      throw new Error("The server did not return a valid login session.");
    }

    saveToken(token);
    setUser(loggedInUser);

    return loggedInUser;
  }

  const value = {
    user,
    loading,
    isAuthenticated: Boolean(user),
    login,
    logout,
  };

  return (
    <AuthContext.Provider value={value}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);

  if (!context) {
    throw new Error("useAuth must be used inside AuthProvider.");
  }

  return context;
}
