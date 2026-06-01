<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%
    HttpSession existingSession = request.getSession(false);
    if (existingSession != null) {
        String r = (String) existingSession.getAttribute("role");
        if (r != null) {
            if ("admin".equalsIgnoreCase(r)) {
                response.sendRedirect("adminDashboard.jsp"); return;
            } else if ("staff".equalsIgnoreCase(r)) {
                response.sendRedirect("staffDashboard.jsp"); return;
            } else if ("customer".equalsIgnoreCase(r)) {
                response.sendRedirect("customerDashboard.jsp"); return;
            } else if ("viewer".equalsIgnoreCase(r)) {
                response.sendRedirect("userDashboard.jsp"); return;
            }
        }
    }
    String errorMsg = (String) request.getAttribute("error");
    String registered = request.getParameter("registered");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>SIBS — Login</title>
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
  border-left: 1px solid var(--border);
  display: flex; flex-direction: column;
  justify-content: center; align-items: center;
  position: fixed; top: 0; right: 0; bottom: 0; z-index: 100;
  box-shadow: -2px 0 16px rgba(10,126,116,0.15);
}
.sb-brand {
  padding: 1.4rem 1.2rem;
  display: flex; align-items: center; gap: .65rem;
}
.sb-icon {
  width: 48px; height: 48px; border-radius: 12px;
  background: var(--accent);
  display: flex; align-items: center; justify-content: center;
  font-size: 1.4rem;
}
.sb-name {
  font-family: 'Playfair Display', serif;
  font-size: 2.2rem; font-weight: 600; color: #ffffff;
}
.sb-name span { color: var(--accent); }

.login-container {
  flex: 1; display: flex;
  justify-content: center; align-items: center;
  padding-right: var(--sw);
}

.login-card {
  background: #ffffff; padding: 40px;
  border-radius: 16px; border: 1px solid var(--border);
  box-shadow: 0 4px 24px rgba(10,126,116,0.12);
  width: 360px; text-align: center;
}
.login-card h1 {
  margin-bottom: 10px; font-size: 24px;
  font-family: 'Playfair Display', serif; color: var(--text);
}
.login-card p { margin-bottom: 20px; color: var(--muted); font-size: 14px; }

.alert { padding: 10px; border-radius: 8px; margin-bottom: 15px; font-size: 13px; }
.alert.error   { background: #f8d7da; border: 1px solid #f1aeb5; color: #721c24; }
.alert.success { background: #d4edda; border: 1px solid #b8dfc5; color: #155724; }
.alert.warning { background: #fff3cd; border: 1px solid #f0c040; color: #8a6000; }

.form-group { margin-bottom: 15px; text-align: left; }
.form-group label {
  display: block; font-size: 11px; font-weight: 600;
  text-transform: uppercase; letter-spacing: .07em;
  margin-bottom: 5px; color: var(--muted);
}
.form-group input {
  width: 100%; padding: 10px 12px;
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
  font-size: 15px; cursor: pointer; margin-top: 10px;
  font-weight: 700; font-family: 'DM Sans', sans-serif;
  transition: background .2s;
}
.btn:hover { background: var(--primary-dk); }
</style>
</head>
<body>

<div class="login-container">
  <div class="login-card">
    
    <p>Sign in to access your dashboard</p>

    <%
        String error   = request.getParameter("error");
        String success = request.getParameter("success");
        if("invalid".equals(error)){
    %><div class="alert error">Invalid username or password.</div><%
        } else if("inactive".equals(error)){
    %><div class="alert warning">Your account is inactive. Contact admin.</div><%
        } else if("loggedout".equals(error)){
    %><div class="alert success">You have been logged out successfully.</div><%
        } else if("registered".equals(success)){
    %><div class="alert success">Registration successful! Please sign in.</div><%
        } else if ("passwordreset".equals(success)) { %>
        <div class="alert success">✅ Password reset successfully! Please sign in with your new password.</div>
        <%
        } else if("unauthorized".equals(error)){
    %><div class="alert warning">Please sign in to access that page.</div><%
        }
    %>

    <% if ("true".equals(registered)) { %>
      <div class="alert success">
        ✅ Account created successfully! Please log in.
      </div>
    <% } %>

    <form action="${pageContext.request.contextPath}/LoginServlet" method="post">
      <div class="form-group">
        <label>Username</label>
        <input type="text" name="username" required>
      </div>
      <div class="form-group">
        <label>Password</label>
        <input type="password" name="password" required>
      </div>
      <button type="submit" class="btn">Login</button>
      <div style="text-align:center; margin-top:12px;">
  <a href="forgotPassword.jsp"
     style="font-size:13px; color:var(--primary); text-decoration:none;">
    Forgot password?
  </a>
</div>
      <a href="homepage.jsp"style="margin-top:15px; display:block; text-align:center;">
  🏠 Home
</a> <a href="homepage_admin.jsp"style="margin-top:15px; display:block; text-align:center;">
  🏠 Home_admin
</a>
    </form>

   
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
