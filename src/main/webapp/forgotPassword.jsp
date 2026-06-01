<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>SIBS — Forgot Password</title>
<style>
:root {
  --sw: 320px;
  --primary: #0a7e74;
  --primary-dk: #085c55;
  --accent: #f0c040;
  --bg: #f4f6f5;
  --border: #dde8e6;
  --text: #1a2e2c;
  --muted: #6b8f8b;
}
body {
  font-family: 'DM Sans', sans-serif;
  display: flex; height: 100vh; margin: 0;
  background: var(--bg); color: var(--text);
}
.sidebar {
  width: var(--sw); min-height: 100vh;
  background: var(--primary);
  display: flex; flex-direction: column;
  justify-content: center; align-items: center;
  position: fixed; top: 0; right: 0; z-index: 100;
  box-shadow: -2px 0 16px rgba(10,126,116,0.15);
}
.sb-brand { display: flex; align-items: center; gap: .65rem; }
.sb-icon {
  width: 48px; height: 48px; border-radius: 12px;
  background: var(--accent);
  display: flex; align-items: center; justify-content: center;
  font-size: 1.4rem;
}
.sb-name { font-family: 'Playfair Display', serif; font-size: 2.2rem; font-weight: 600; color: #fff; }
.sb-name span { color: var(--accent); }
.main {
  flex: 1; display: flex;
  justify-content: center; align-items: center;
  padding-right: var(--sw);
}
.card {
  background: #fff; padding: 40px;
  border-radius: 16px; border: 1px solid var(--border);
  box-shadow: 0 4px 24px rgba(10,126,116,0.12);
  width: 380px; text-align: center;
}
.card h1 { font-family: 'Playfair Display', serif; font-size: 22px; margin-bottom: 8px; }
.card p.sub { color: var(--muted); font-size: 13px; margin-bottom: 24px; line-height: 1.5; }
.alert { padding: 10px 14px; border-radius: 8px; margin-bottom: 16px; font-size: 13px; text-align: left; }
.alert.error   { background: #f8d7da; border: 1px solid #f1aeb5; color: #721c24; }
.alert.success { background: #d4edda; border: 1px solid #b8dfc5; color: #155724; }
.form-group { margin-bottom: 15px; text-align: left; }
.form-group label {
  display: block; font-size: 11px; font-weight: 600;
  text-transform: uppercase; letter-spacing: .07em;
  margin-bottom: 5px; color: var(--muted);
}
.form-group input {
  width: 100%; padding: 10px 12px; box-sizing: border-box;
  border: 1.5px solid var(--border); border-radius: 8px;
  font-size: 14px; background: #f4f6f5; color: var(--text);
  outline: none; transition: border-color .2s, box-shadow .2s;
  font-family: 'DM Sans', sans-serif;
}
.form-group input:focus {
  border-color: var(--primary);
  box-shadow: 0 0 0 3px rgba(10,126,116,0.1);
  background: #fff;
}
.btn {
  width: 100%; padding: 12px;
  background: var(--primary); color: #fff;
  border: none; border-radius: 8px;
  font-size: 15px; cursor: pointer; margin-top: 6px;
  font-weight: 700; font-family: 'DM Sans', sans-serif;
  transition: background .2s;
}
.btn:hover { background: var(--primary-dk); }
.back-link { display: block; margin-top: 18px; font-size: 13px; color: var(--primary); text-decoration: none; }
.back-link:hover { text-decoration: underline; }
.sent-box { text-align: center; }
.sent-box .icon { font-size: 3rem; margin-bottom: 12px; }
.sent-box h2 { font-family: 'Playfair Display', serif; color: var(--primary); margin-bottom: 8px; }
.sent-box p { color: var(--muted); font-size: 13px; line-height: 1.6; }
</style>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;600;700&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
</head>
<body>

<div class="main">
  <div class="card">

    <%
      String sent  = request.getParameter("sent");
      String error = request.getParameter("error");
      String sentEmail = request.getParameter("email");
    %>

    <% if ("true".equals(sent)) { %>
      <!-- SUCCESS STATE -->
      <div class="sent-box">
        <div class="icon">📬</div>
        <h2>Check Your Inbox</h2>
        <p>
          We've sent a password reset link to<br>
          <strong><%= sentEmail != null ? sentEmail : "your email" %></strong>.<br><br>
          The link expires in <strong>30 minutes</strong>.<br>
          Check your spam folder if you don't see it.
        </p>
        <a href="login.jsp" class="back-link">← Back to Login</a>
      </div>

    <% } else { %>
      <!-- FORM STATE -->
      <h1>Forgot Password?</h1>
      <p class="sub">Enter your username and registered email.<br>We'll send you a reset link.</p>

      <% if ("nomatch".equals(error)) { %>
        <div class="alert error">⚠️ No account found with that username and email combination.</div>
      <% } else if ("server".equals(error)) { %>
        <div class="alert error">❌ Something went wrong. Please try again.</div>
      <% } %>

      <form action="${pageContext.request.contextPath}/ForgotPasswordServlet" method="post">
        <div class="form-group">
          <label>Username</label>
          <input type="text" name="username" required placeholder="your_username">
        </div>
        <div class="form-group">
          <label>Registered Email</label>
          <input type="email" name="email" required placeholder="you@example.com">
        </div>
        <button type="submit" class="btn">Send Reset Link</button>
      </form>

      <a href="login.jsp" class="back-link">← Back to Login</a>
    <% } %>

  </div>
</div>

<div class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
</div>

</body>
</html>