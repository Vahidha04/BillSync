<%@ page language="java" contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.UserDAO" %>


  <%
    UserDAO userDAO = new UserDAO();
    boolean adminExists = userDAO.isAdminExists();

    // ✅ ADD THESE
    String role = (String) session.getAttribute("role");
    boolean isAdmin = role != null && role.equalsIgnoreCase("admin");

    String errorMsg = (String) request.getAttribute("error");
    String successMsg = (String) request.getAttribute("success");
%>

   
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>BillSync — Register User</title>
   
  <style>
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
:root {
    --bg: #f4f6f5; --surface: #ffffff; --card: #ffffff;
    --border: #dde8e6; --amber: #f0c040; --gold: #f0c040;
    --cream: #1a2e2c; --muted: #6b8f8b; --text: #1a2e2c;
    --green: #27a96c; --red: #e05050;
    --primary: #0a7e74; --primary-dk: #085c55; --primary-lt: #e8f5f3;
}
body {
    font-family: 'DM Sans', sans-serif;
    background: var(--bg); color: var(--text); min-height: 100vh;
}

.topbar {
    background: var(--primary); border-bottom: 3px solid var(--amber);
    padding: 1rem 2rem; display: flex; align-items: center; justify-content: space-between;
    box-shadow: 0 2px 8px rgba(10,126,116,0.2);
}
.topbar-brand { font-family: 'Playfair Display', serif; font-size: 1.2rem; color: #ffffff; }
.topbar-brand span { color: var(--amber); }
.topbar-nav { display: flex; gap: .5rem; align-items: center; }
.nav-back {
    display: flex; align-items: center; gap: .4rem;
    color: rgba(255,255,255,0.8); text-decoration: none; font-size: .85rem;
    padding: .4rem .9rem; border: 1px solid rgba(255,255,255,0.3); border-radius: 8px; transition: all .2s;
}
.nav-back:hover { background: rgba(255,255,255,0.12); color: #fff; }
.role-chip {
    padding: .3rem .8rem; border-radius: 20px;
    font-size: .72rem; font-weight: 600; letter-spacing: .05em;
}
.chip-admin { background: #fff3cd; color: #8a6000; border: 1px solid var(--amber); }
.chip-staff { background: #d4edda; color: #155724; border: 1px solid #b8dfc5; }

.page {
    position: relative; z-index: 1;
    display: flex; align-items: center; justify-content: center;
    padding: 2rem; min-height: calc(100vh - 64px);
}

.form-card {
    width: 100%; max-width: 560px; margin: 0 auto;
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 20px; padding: 2.5rem;
    box-shadow: 0 4px 24px rgba(10,126,116,0.12);
    animation: slideUp .5s cubic-bezier(.22,1,.36,1) both;
}
@keyframes slideUp {
    from { opacity: 0; transform: translateY(24px); }
    to   { opacity: 1; transform: translateY(0); }
}
.form-card-title { font-family: 'Playfair Display', serif; font-size: 1.6rem; color: var(--text); margin-bottom: .3rem; }
.form-card-sub { color: var(--muted); font-size: .86rem; margin-bottom: 2rem; }

.alert { padding: .8rem 1rem; border-radius: 10px; margin-bottom: 1.5rem; font-size: .86rem; display: flex; align-items: center; gap: .6rem; }
.alert-error   { background: #f8d7da; border: 1px solid #f1aeb5; color: #721c24; }
.alert-success { background: #d4edda; border: 1px solid #b8dfc5; color: #155724; }

.form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 1.2rem; }
.form-grid .full { grid-column: 1 / -1; }

.form-group { display: flex; flex-direction: column; gap: .45rem; }
.form-label { font-size: .75rem; font-weight: 600; text-transform: uppercase; letter-spacing: .07em; color: var(--muted); }
.required-star { color: var(--primary); }

.input-wrap { position: relative; }
.form-input, .form-select {
    width: 100%; padding: .8rem 1rem .8rem 2.8rem;
    background: var(--bg); border: 1.5px solid var(--border);
    border-radius: 9px; color: var(--text);
    font-family: 'DM Sans', sans-serif; font-size: .9rem;
    outline: none; transition: border-color .25s, box-shadow .25s;
}
.form-select { padding-left: 1rem; }
.form-input::placeholder { color: var(--muted); opacity: .6; }
.form-input:focus, .form-select:focus {
    border-color: var(--primary);
    box-shadow: 0 0 0 3px rgba(10,126,116,0.1);
    background: #fff;
}
.f-icon {
    position: absolute; left: 12px; top: 50%; transform: translateY(-50%);
    font-size: .9rem; color: var(--muted); pointer-events: none; transition: color .2s;
}
.input-wrap:focus-within .f-icon { color: var(--primary); }
.toggle-pw {
    position: absolute; right: 12px; top: 50%; transform: translateY(-50%);
    background: none; border: none; color: var(--muted); cursor: pointer; font-size: .9rem; transition: color .2s;
}
.toggle-pw:hover { color: var(--primary); }

.divider { grid-column: 1 / -1; border: none; border-top: 1px solid var(--border); margin: .5rem 0; }

.submit-row { display: flex; gap: .75rem; margin-top: 1.8rem; }
.btn-primary {
    flex: 2; padding: .9rem; background: var(--primary);
    border: none; border-radius: 10px;
    font-family: 'DM Sans', sans-serif; font-size: .95rem; font-weight: 600;
    color: #fff; cursor: pointer; transition: background .2s;
}
.btn-primary:hover { background: var(--primary-dk); }
.btn-secondary {
    flex: 1; padding: .9rem; background: transparent;
    border: 1.5px solid var(--border); border-radius: 10px;
    color: var(--muted); font-family: 'DM Sans', sans-serif; font-size: .9rem; cursor: pointer; transition: all .2s;
}
.btn-secondary:hover { border-color: var(--primary); color: var(--primary); }

@media (max-width: 768px) {
    .form-grid { grid-template-columns: 1fr; }
    .page { padding: 1.5rem 1rem; }
}
</style>
</head>
<body>
<div class="bg-canvas"></div>
<div class="bg-grid"></div>

<!-- Top bar -->
<div class="topbar">
    <div class="topbar-brand">Bill<span>Sync</span></div>
    <div class="topbar-nav">
        <a href="homepage_admin.jsp" class="nav-back">← Dashboard</a>
  <% if (adminExists && isAdmin) { %>
    <span class="role-chip chip-admin">ADMIN</span>
<% } %>
    </div>
</div>



    <!-- Form card -->
    <div class="form-card">
        <div class="form-card-title">Create Account</div>
        <div class="form-card-sub">
            Fill in the details to register a new system user
        </div>

        <!-- Messages -->
        <% if (errorMsg != null && !errorMsg.isEmpty()) { %>
        <div class="alert alert-error">⚠️ <%= errorMsg %></div>
        <% } %>
        <% if (successMsg != null && !successMsg.isEmpty()) { %>
        <div class="alert alert-success">✅ <%= successMsg %></div>
        <% } %>

        <form action="${pageContext.request.contextPath}/adminRegister" method="post" id="regForm">
            <div class="form-grid">

                <!-- First & Last Name -->
                <div class="form-group">
                    <label class="form-label">First Name <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="firstName" placeholder="First name" required>
                        <span class="f-icon">👤</span>
                    </div>
                </div>
                <div class="form-group">
                    <label class="form-label">Last Name <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="lastName" placeholder="Last name" required>
                        <span class="f-icon">👤</span>
                    </div>
                </div>

                <!-- Username -->
                <div class="form-group full">
                    <label class="form-label">Username <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="username" placeholder="Unique login username" required minlength="4">
                        <span class="f-icon">@</span>
                    </div>
                </div>

                <!-- Email -->
                <div class="form-group full">
                    <label class="form-label">Email Address</label>
                    <div class="input-wrap">
                        <input class="form-input" type="email" name="email" placeholder="user@example.com">
                        <span class="f-icon">✉️</span>
                    </div>
                </div>

                <!-- Password & Confirm -->
                <div class="form-group">
                    <label class="form-label">Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="pw1" name="password" placeholder="Min 8 characters" required minlength="8">
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('pw1',this)">👁️</button>
                    </div>
                </div>
                <div class="form-group">
                    <label class="form-label">Confirm Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="pw2" name="confirmPassword" placeholder="Re-enter password" required>
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('pw2',this)">👁️</button>
                    </div>
                </div>

                <hr class="divider">

                <!-- Gender -->
                <div class="form-group">
                    <label class="form-label">Gender <span class="required-star">*</span></label>
                    <select class="form-select" name="gender" required>
                        <option value="">Select gender</option>
                        <option value="Male">Male</option>
                        <option value="Female">Female</option>
                        <option value="Other">Other</option>
                    </select>
                </div>

                <!-- Phone -->
                <div class="form-group">
                    <label class="form-label">Phone</label>
                    <div class="input-wrap">
                        <input class="form-input" type="tel" name="phone" placeholder="10-digit mobile">
                        <span class="f-icon">📱</span>
                    </div>
                </div>

                <!-- Role Selector -->
                <% if (!adminExists) { %>
    <%-- First-time setup: force admin, no choice needed --%>
    <input type="hidden" name="role" value="admin">
    <div class="form-group full">
        <div class="alert" style="background:#d4872a18;border:1px solid #d4872a44;color:var(--amber);">
            🛡️ Registering the first <strong>Admin</strong> account automatically.
        </div>
    </div>
<% } else { %>
    <div class="form-group full">
        <label class="form-label">Assign Role <span class="required-star">*</span></label>
        <select name="role" class="form-select" required>
            <option value="staff">Staff</option>
        <%--   <option value="viewer">Customer</option> --%> 
             <option value="admin">Admin</option>
        </select>
    </div>
<% } %>

                <!-- Status -->
                <div class="form-group full">
                    <label class="form-label">Account Status</label>
                    <select class="form-select" name="status">
                        <option value="active">Active</option>
                        <option value="inactive">Inactive</option>
                    </select>
                </div>

            </div><!-- /form-grid -->

            <div class="submit-row">
                <button type="submit" class="btn-primary">✅ Register User</button>
                <button type="button" class="btn-secondary" onclick="document.getElementById('regForm').reset()">🔄 Reset</button>
            </div>
        </form>
    </div>
</div>

<script>
    function togglePw(id, btn) {
        const el = document.getElementById(id);
        const show = el.type === 'password';
        el.type = show ? 'text' : 'password';
        btn.textContent = show ? '🙈' : '👁️';
    }

    document.getElementById('regForm').addEventListener('submit', function(e) {
        const pw1 = document.getElementById('pw1').value;
        const pw2 = document.getElementById('pw2').value;
        if (pw1 !== pw2) {
            e.preventDefault();
            alert('Passwords do not match. Please try again.');
        }
    });
</script>
</body>
</html>