<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, com.sibs.dao.DBConnection" %>
<%
    String token = request.getParameter("token");
    boolean tokenValid = false;

    if (token != null && !token.isEmpty()) {
        try (Connection conn = DBConnection.getConnection()) {
            String sql = "SELECT id FROM password_reset_tokens " +
                         "WHERE token = ? AND used = 0 AND expires_at > NOW()";
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                ps.setString(1, token);
                ResultSet rs = ps.executeQuery();
                tokenValid = rs.next();
            }
        } catch (Exception e) { e.printStackTrace(); }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>SIBS — Reset Password</title>
<style>
:root {
  --sw: 320px; --primary: #0a7e74; --primary-dk: #085c55;
  --accent: #f0c040; --bg: #f4f6f5; --border: #dde8e6;
  --text: #1a2e2c; --muted: #6b8f8b;
}
body { font-family:'DM Sans',sans-serif; display:flex; height:100vh; margin:0; background:var(--bg); }
.sidebar {
  width:var(--sw); min-height:100vh; background:var(--primary);
  display:flex; flex-direction:column; justify-content:center; align-items:center;
  position:fixed; top:0; right:0; z-index:100;
  box-shadow:-2px 0 16px rgba(10,126,116,0.15);
}
.sb-brand { display:flex; align-items:center; gap:.65rem; }
.sb-icon { width:48px; height:48px; border-radius:12px; background:var(--accent); display:flex; align-items:center; justify-content:center; font-size:1.4rem; }
.sb-name { font-family:'Playfair Display',serif; font-size:2.2rem; font-weight:600; color:#fff; }
.sb-name span { color:var(--accent); }
.main { flex:1; display:flex; justify-content:center; align-items:center; padding-right:var(--sw); }
.card { background:#fff; padding:40px; border-radius:16px; border:1px solid var(--border); box-shadow:0 4px 24px rgba(10,126,116,0.12); width:380px; text-align:center; }
.card h1 { font-family:'Playfair Display',serif; font-size:22px; margin-bottom:8px; }
.card p.sub { color:var(--muted); font-size:13px; margin-bottom:24px; }
.alert { padding:10px 14px; border-radius:8px; margin-bottom:16px; font-size:13px; text-align:left; }
.alert.error { background:#f8d7da; border:1px solid #f1aeb5; color:#721c24; }
.form-group { margin-bottom:15px; text-align:left; }
.form-group label { display:block; font-size:11px; font-weight:600; text-transform:uppercase; letter-spacing:.07em; margin-bottom:5px; color:var(--muted); }

/* Password wrapper for eye icon */
.pw-wrapper {
  position: relative;
  display: flex;
  align-items: center;
}
.pw-wrapper input {
  width: 100%;
  padding: 10px 40px 10px 12px; /* right padding for the eye */
  box-sizing: border-box;
  border: 1.5px solid var(--border);
  border-radius: 8px;
  font-size: 14px;
  background: #f4f6f5;
  color: var(--text);
  outline: none;
  transition: border-color .2s;
  font-family: 'DM Sans', sans-serif;
}
.pw-wrapper input:focus {
  border-color: var(--primary);
  box-shadow: 0 0 0 3px rgba(10,126,116,0.1);
  background: #fff;
}
.eye-btn {
  position: absolute;
  right: 10px;
  background: none;
  border: none;
  cursor: pointer;
  padding: 0;
  display: flex;
  align-items: center;
  color: var(--muted);
  transition: color .2s;
  line-height: 1;
}
.eye-btn:hover { color: var(--primary); }
.eye-btn svg { width: 18px; height: 18px; }

.strength-bar { height:4px; border-radius:4px; margin-top:6px; transition:width .3s, background .3s; background:#e0e0e0; }
.btn { width:100%; padding:12px; background:var(--primary); color:#fff; border:none; border-radius:8px; font-size:15px; cursor:pointer; margin-top:6px; font-weight:700; font-family:'DM Sans',sans-serif; transition:background .2s; }
.btn:hover { background:var(--primary-dk); }
.back-link { display:block; margin-top:18px; font-size:13px; color:var(--primary); text-decoration:none; }
.back-link:hover { text-decoration:underline; }
.invalid-box { text-align:center; }
.invalid-box .icon { font-size:3rem; margin-bottom:12px; }
.invalid-box h2 { font-family:'Playfair Display',serif; color:#c0392b; margin-bottom:8px; }
.invalid-box p { color:var(--muted); font-size:13px; line-height:1.6; }
</style>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;600;700&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
</head>
<body>

<div class="main">
  <div class="card">

    <% if (!tokenValid) { %>
      <div class="invalid-box">
        <div class="icon">⏰</div>
        <h2>Link Expired</h2>
        <p>This password reset link is invalid or has expired.<br>Links are valid for 30 minutes only.</p>
        <a href="forgotPassword.jsp" class="back-link">← Request a new link</a>
      </div>

    <% } else {
        String error = request.getParameter("error");
    %>
      <h1>Set New Password</h1>
      <p class="sub">Choose a strong password (min. 8 characters).</p>

      <% if ("mismatch".equals(error)) { %>
        <div class="alert error">⚠️ Passwords do not match. Try again.</div>
      <% } else if ("short".equals(error)) { %>
        <div class="alert error">⚠️ Password must be at least 8 characters.</div>
      <% } else if ("expired".equals(error)) { %>
        <div class="alert error">⏰ This link has expired. Please request a new one.</div>
      <% } else if ("server".equals(error)) { %>
        <div class="alert error">❌ Something went wrong. Please try again.</div>
      <% } %>

      <form action="${pageContext.request.contextPath}/ResetPasswordServlet" method="post"
            onsubmit="return validateForm()">
        <input type="hidden" name="token" value="<%= token %>">

        <div class="form-group">
          <label>New Password</label>
          <div class="pw-wrapper">
            <input type="password" id="newPassword" name="newPassword"
                   required minlength="8" placeholder="Min. 8 characters"
                   oninput="updateStrength(this.value)">
            <button type="button" class="eye-btn" onclick="toggleVisibility('newPassword', this)" aria-label="Show password">
              <!-- Eye open icon -->
              <svg id="newPassword-icon" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"
                   stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                <path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/>
                <circle cx="12" cy="12" r="3"/>
              </svg>
            </button>
          </div>
          <div class="strength-bar" id="strengthBar"></div>
        </div>

        <div class="form-group">
          <label>Confirm Password</label>
          <div class="pw-wrapper">
            <input type="password" id="confirmPassword" name="confirmPassword"
                   required placeholder="Re-enter password">
            <button type="button" class="eye-btn" onclick="toggleVisibility('confirmPassword', this)" aria-label="Show confirm password">
              <!-- Eye open icon -->
              <svg id="confirmPassword-icon" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"
                   stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                <path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/>
                <circle cx="12" cy="12" r="3"/>
              </svg>
            </button>
          </div>
        </div>

        <button type="submit" class="btn">Reset Password</button>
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

<script>
/* Eye toggle — switches between password/text and swaps the icon */
function toggleVisibility(fieldId, btn) {
  const input = document.getElementById(fieldId);
  const icon  = document.getElementById(fieldId + '-icon');
  const showing = input.type === 'text';

  input.type = showing ? 'password' : 'text';
  btn.setAttribute('aria-label', showing ? 'Show password' : 'Hide password');

  // Eye-open SVG paths
  const eyeOpen = `
    <path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/>
    <circle cx="12" cy="12" r="3"/>`;

  // Eye-closed SVG paths (line through eye)
  const eyeClosed = `
    <path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94"/>
    <path d="M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19"/>
    <line x1="1" y1="1" x2="23" y2="23"/>`;

  icon.innerHTML = showing ? eyeOpen : eyeClosed;
}

function updateStrength(val) {
  const bar = document.getElementById('strengthBar');
  let score = 0;
  if (val.length >= 8) score++;
  if (/[A-Z]/.test(val)) score++;
  if (/[0-9]/.test(val)) score++;
  if (/[^A-Za-z0-9]/.test(val)) score++;
  const colors = ['#e74c3c','#e67e22','#f0c040','#0a7e74'];
  const widths  = ['25%','50%','75%','100%'];
  bar.style.width      = val.length ? widths[score-1] || '10%' : '0';
  bar.style.background = val.length ? colors[score-1] || '#e0e0e0' : '#e0e0e0';
}

function validateForm() {
  const p1 = document.getElementById('newPassword').value;
  const p2 = document.getElementById('confirmPassword').value;
  if (p1 !== p2) { alert('Passwords do not match!'); return false; }
  if (p1.length < 8) { alert('Password must be at least 8 characters.'); return false; }
  return true;
}
</script>
</body>
</html>
