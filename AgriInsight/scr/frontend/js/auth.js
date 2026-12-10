/* Login and sign-up pages */
(function () {
  // show or hide a password
  $$(".reveal").forEach(btn => btn.addEventListener("click", () => {
    const input = btn.parentElement.querySelector("input");
    const show = input.type === "password";
    input.type = show ? "text" : "password";
    btn.innerHTML = show ? '<i class="bx bx-eye-slash"></i>' : '<i class="bx bx-eye"></i>';
    btn.setAttribute("aria-label", show ? "Hide password" : "Show password");
  }));

  // tell people when the server is in demo mode
  fetch(API_BASE + "/health").then(r => r.json()).then(h => {
    if (h && h.demo && $("#demoNote")) $("#demoNote").hidden = false;
  }).catch(() => {});

  const params = new URLSearchParams(location.search);
  const goToApp = () => {
    const next = params.get("next");
    location.replace("index.html" + (next && next.startsWith("#") ? next : ""));
  };

  // ---------- login ----------
  const loginForm = $("#loginForm");
  if (loginForm) {
    if (Auth.get()) goToApp();
    const info = $("#info");
    if (params.get("expired")) { info.hidden = false; info.innerHTML = '<i class="bx bx-alarm"></i>Your session expired. Log in again.'; }
    if (params.get("registered")) {
      info.hidden = false;
      info.innerHTML = '<i class="bx bx-check-circle"></i>Account created. You can log in now.';
      $("#username").value = params.get("registered");
      $("#password").focus();
    }
    if (params.get("bye")) { info.hidden = false; info.innerHTML = '<i class="bx bx-check-circle"></i>You are logged out.'; }

    loginForm.addEventListener("submit", async (e) => {
      e.preventDefault();
      const err = $("#err");
      const username = $("#username").value.trim();
      const password = $("#password").value;
      err.textContent = "";
      if (!username || !password) { err.textContent = "Enter your username and password."; return; }
      const btn = loginForm.querySelector("button[type=submit]");
      btn.disabled = true;
      try {
        const reply = await api("/auth/token", { method: "POST", form: { username, password }, auth: false });
        Auth.save(reply, username);
        goToApp();
      } catch (ex) {
        err.textContent = ex.status === 401 ? "Wrong username or password, or the account is not active." : ex.message;
      } finally {
        btn.disabled = false;
      }
    });
  }

  // ---------- sign-up ----------
  const regForm = $("#registerForm");
  if (regForm) {
    const pw = $("#password");
    pw.addEventListener("input", () => {
      const v = pw.value;
      let score = 0;
      if (v.length >= 8) score++;
      if (v.length >= 12) score++;
      if (/[a-z]/.test(v) && /[A-Z]/.test(v)) score++;
      if (/\d/.test(v)) score++;
      if (/[^A-Za-z0-9]/.test(v)) score++;
      const pct = [0, 25, 45, 65, 85, 100][score];
      const color = score <= 1 ? "var(--red)" : score <= 3 ? "var(--amber)" : "var(--green-500)";
      const words = ["Too short", "Weak", "Fair", "Good", "Strong", "Very strong"];
      $("#strengthBar").style.width = pct + "%";
      $("#strengthBar").style.background = color;
      $("#strengthText").textContent = v ? words[score] : "At least 8 characters. Mix letters, numbers and symbols.";
    });

    regForm.addEventListener("submit", async (e) => {
      e.preventDefault();
      const err = $("#err");
      err.textContent = "";
      const body = {
        full_name: $("#full_name").value.trim(),
        username: $("#username").value.trim().toLowerCase(),
        email: $("#email").value.trim() || null,
        password: pw.value,
      };
      if (body.full_name.length < 2) { err.textContent = "Enter your full name."; return; }
      if (!/^[a-z0-9._-]{3,60}$/.test(body.username)) {
        err.textContent = "Username: 3 to 60 letters, numbers, dots, dashes or underscores, no spaces."; return;
      }
      if (body.email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(body.email)) { err.textContent = "That email address does not look right."; return; }
      if (body.password.length < 8) { err.textContent = "The password needs at least 8 characters."; return; }
      if (body.password !== $("#password2").value) { err.textContent = "The two passwords are different."; return; }
      const btn = regForm.querySelector("button[type=submit]");
      btn.disabled = true;
      try {
        await api("/auth/register", { method: "POST", body, auth: false });
        location.replace("login.html?registered=" + encodeURIComponent(body.username));
      } catch (ex) {
        err.textContent = ex.status === 409 ? "That username or email is already registered. Try another." : ex.message;
      } finally {
        btn.disabled = false;
      }
    });
  }
})();
