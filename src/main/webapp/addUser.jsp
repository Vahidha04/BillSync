<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%
    if (session.getAttribute("userId") == null) {
        response.sendRedirect("login.jsp"); return;
    }
    String role = (String) session.getAttribute("role");
    if (!"admin".equalsIgnoreCase(role)) {
        response.sendRedirect("adminDashboard.jsp"); return;
    }
    String errorMsg   = (String) request.getAttribute("error");
    String successMsg = (String) request.getAttribute("success");
%>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>BillSync — Add User</title>
    <style>
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
:root {
    --bg: #f4f6f5; --surface: #ffffff;
    --border: #dde8e6; --amber: #f0c040;
    --muted: #6b8f8b; --text: #1a2e2c;
    --green: #27a96c; --red: #e05050;
    --primary: #0a7e74; --primary-dk: #085c55; --primary-lt: #e8f5f3;
}
body { font-family: 'DM Sans', sans-serif; background: var(--bg); color: var(--text); min-height: 100vh; }
.topbar {
    background: var(--primary); border-bottom: 3px solid var(--amber);
    padding: 1rem 2rem; display: flex; align-items: center; justify-content: space-between;
}
.topbar-brand { font-family: 'Playfair Display', serif; font-size: 1.2rem; color: #ffffff; }
.topbar-brand span { color: var(--amber); }
.nav-back { color: rgba(255,255,255,0.8); text-decoration: none; font-size: .85rem;
    padding: .4rem .9rem; border: 1px solid rgba(255,255,255,0.3); border-radius: 8px; }
.nav-back:hover { background: rgba(255,255,255,0.12); color: #fff; }
.page { display: flex; justify-content: center; padding: 3rem 2rem; }
.form-card {
    width: 100%; max-width: 620px; background: var(--surface);
    border: 1px solid var(--border); border-radius: 20px; padding: 2.5rem;
    box-shadow: 0 4px 24px rgba(10,126,116,0.12);
}
.form-card-title { font-family: 'Playfair Display', serif; font-size: 1.6rem; color: var(--text); margin-bottom: .3rem; }
.form-card-sub { color: var(--muted); font-size: .86rem; margin-bottom: 2rem; }
.alert { padding: .8rem 1rem; border-radius: 10px; margin-bottom: 1.5rem; font-size: .86rem; }
.alert-error   { background: #f8d7da; border: 1px solid #f1aeb5; color: #721c24; }
.alert-success { background: #d4edda; border: 1px solid #b8dfc5; color: #155724; }
.type-tabs { display: flex; gap: .75rem; margin-bottom: 2rem; flex-wrap: wrap; }
.type-tab {
    flex: 1; min-width: 120px; padding: .9rem; border-radius: 10px; text-align: center;
    border: 1.5px solid var(--border); cursor: pointer; transition: all .2s;
    background: transparent; color: var(--muted); font-size: .87rem; font-weight: 600;
}
.type-tab.active { border-color: var(--primary); background: var(--primary-lt); color: var(--primary); }
.form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 1.2rem; }
.form-grid .full { grid-column: 1 / -1; }
.form-group { display: flex; flex-direction: column; gap: .45rem; }
.form-label { font-size: .75rem; font-weight: 600; text-transform: uppercase; letter-spacing: .07em; color: var(--muted); }
.required-star { color: var(--primary); }
.input-wrap { position: relative; }
.form-input, .form-select {
    width: 100%; padding: .8rem 1rem .8rem 2.8rem;
    background: var(--bg); border: 1.5px solid var(--border);
    border-radius: 9px; color: var(--text); font-size: .9rem; outline: none;
    transition: border-color .25s, box-shadow .25s;
}
.form-select { padding-left: 1rem; }
.form-input::placeholder { color: var(--muted); opacity: .6; }
.form-input:focus, .form-select:focus {
    border-color: var(--primary); box-shadow: 0 0 0 3px rgba(10,126,116,0.1); background: #fff;
}
.f-icon {
    position: absolute; left: 12px; top: 50%; transform: translateY(-50%);
    font-size: .9rem; color: var(--muted); pointer-events: none; transition: color .2s;
}
.input-wrap:focus-within .f-icon { color: var(--primary); }
.toggle-pw { position: absolute; right: 12px; top: 50%; transform: translateY(-50%);
    background: none; border: none; color: var(--muted); cursor: pointer; }
.divider { grid-column: 1/-1; border: none; border-top: 1px solid var(--border); margin: .5rem 0; }
.section-label { grid-column: 1/-1; font-size: .8rem; font-weight: 700; text-transform: uppercase;
    letter-spacing: .08em; color: var(--primary); margin-bottom: -.5rem; }
.submit-row { display: flex; gap: .75rem; margin-top: 1.8rem; }
.btn-primary {
    flex: 2; padding: .9rem; background: var(--primary); border: none;
    border-radius: 10px; font-size: .95rem; font-weight: 600; color: #fff; cursor: pointer;
}
.btn-primary:hover { background: var(--primary-dk); }
.btn-secondary {
    flex: 1; padding: .9rem; background: transparent;
    border: 1.5px solid var(--border); border-radius: 10px; color: var(--muted); cursor: pointer;
}
.btn-secondary:hover { border-color: var(--primary); color: var(--primary); }
.email-note { font-size: .78rem; color: var(--muted); margin-top: .3rem; }
/* All type-specific groups hidden by default */
.staff-only, .delivery-only, .customer-only { display: none; }
    </style>
</head>
<body>
<div class="topbar">
    <div class="topbar-brand">Bill<span>Sync</span></div>
    <a href="adminDashboard.jsp" class="nav-back">← Dashboard</a>
</div>

<div class="page">
    <div class="form-card">
        <div class="form-card-title">Add New User</div>
        <div class="form-card-sub">Register a staff member, delivery partner, or customer</div>

        <% if (errorMsg   != null && !errorMsg.isEmpty())   { %><div class="alert alert-error">⚠️ <%= errorMsg %></div><% } %>
        <% if (successMsg != null && !successMsg.isEmpty()) { %><div class="alert alert-success">✅ <%= successMsg %></div><% } %>

        <!-- Type Tabs -->
        <div class="type-tabs">
            <button type="button" class="type-tab active"  onclick="switchType('staff')">🧑‍💼 Staff</button>
            <button type="button" class="type-tab"         onclick="switchType('delivery_staff')">🚚 Delivery</button>
            <button type="button" class="type-tab"         onclick="switchType('customer')">👤 Customer</button>
        </div>

        <form action="${pageContext.request.contextPath}/addUser" method="post" id="addForm">
            <input type="hidden" name="userType" id="userType" value="staff">

            <div class="form-grid">

                <!-- ── COMMON FIELDS ── -->
                <div class="form-group">
                    <label class="form-label">First Name <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="firstName" placeholder="First name" required>
                        <span class="f-icon">👤</span>
                    </div>
                </div>
                <div class="form-group">
                    <label class="form-label">Last Name</label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="lastName" placeholder="Last name">
                        <span class="f-icon">👤</span>
                    </div>
                </div>
                <div class="form-group full">
                    <label class="form-label">Email</label>
                    <div class="input-wrap">
                        <input class="form-input" type="email" name="email" id="emailInput" placeholder="user@example.com">
                        <span class="f-icon">✉️</span>
                    </div>
                    <span class="email-note" id="emailNote">📧 Credentials will be emailed to this address after registration.</span>
                </div>
                <div class="form-group">
                    <label class="form-label">Phone</label>
                    <div class="input-wrap">
                        <input class="form-input" type="tel" name="phone" placeholder="10-digit number">
                        <span class="f-icon">📱</span>
                    </div>
                </div>
                <div class="form-group">
                    <label class="form-label">Gender <span class="required-star">*</span></label>
                    <select class="form-select" name="gender" required>
                        <option value="">Select</option>
                        <option>Male</option><option>Female</option><option>Other</option>
                    </select>
                </div>

                <hr class="divider">

                <!-- ── STAFF ONLY ── -->
                <div class="form-group full staff-only">
                    <label class="form-label">Username <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="username" id="staffUsername" placeholder="Unique login username">
                        <span class="f-icon">@</span>
                    </div>
                </div>
                <div class="form-group staff-only">
                    <label class="form-label">Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="pw1" name="password" placeholder="Min 8 characters">
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('pw1',this)">👁️</button>
                    </div>
                </div>
                <div class="form-group staff-only">
                    <label class="form-label">Confirm Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="pw2" name="confirmPassword" placeholder="Re-enter">
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('pw2',this)">👁️</button>
                    </div>
                </div>
                <div class="form-group full staff-only">
                    <label class="form-label">Role <span class="required-star">*</span></label>
                    <select class="form-select" name="role" id="roleSelect">
                        <option value="staff">Staff</option>
                        <option value="viewer">Viewer</option>
                    </select>
                </div>
                <div class="form-group full staff-only">
                    <label class="form-label">Status</label>
                    <select class="form-select" name="status">
                        <option value="active">Active</option>
                        <option value="inactive">Inactive</option>
                    </select>
                </div>

                <!-- ── DELIVERY STAFF ONLY ── -->
                <div class="form-group full delivery-only">
                    <label class="form-label">Username <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="username" id="delivUsername" placeholder="Unique delivery login">
                        <span class="f-icon">@</span>
                    </div>
                </div>
                <div class="form-group delivery-only">
                    <label class="form-label">Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="dpw1" name="password" placeholder="Min 8 characters">
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('dpw1',this)">👁️</button>
                    </div>
                </div>
                <div class="form-group delivery-only">
                    <label class="form-label">Confirm Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" id="dpw2" name="confirmPassword" placeholder="Re-enter">
                        <span class="f-icon">🔒</span>
                        <button type="button" class="toggle-pw" onclick="togglePw('dpw2',this)">👁️</button>
                    </div>
                </div>
                <div class="form-group full delivery-only">
                    <label class="form-label">Vehicle Number</label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="vehicleNumber" placeholder="e.g. TS09AB1234">
                        <span class="f-icon">🚗</span>
                    </div>
                </div>
                <div class="form-group full delivery-only">
                    <label class="form-label">Status</label>
                    <select class="form-select" name="status">
                        <option value="active">Active</option>
                        <option value="inactive">Inactive</option>
                    </select>
                </div>

                <!-- ── CUSTOMER ONLY ── -->
                <div class="form-group full customer-only">
                    <label class="form-label">Username <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="customerUsername" placeholder="Unique customer login">
                        <span class="f-icon">@</span>
                    </div>
                </div>
                <div class="form-group full customer-only">
                    <label class="form-label">Password <span class="required-star">*</span></label>
                    <div class="input-wrap">
                        <input class="form-input" type="password" name="customerPassword" placeholder="Min 8 characters">
                        <span class="f-icon">🔒</span>
                    </div>
                </div>
                <div class="form-group full customer-only">
                    <label class="form-label">Address</label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="address" placeholder="Street address">
                        <span class="f-icon">🏠</span>
                    </div>
                </div>
                <div class="form-group customer-only">
                    <label class="form-label">City</label>
                    <div class="input-wrap">
                        <input class="form-input" type="text" name="city" placeholder="City">
                        <span class="f-icon">🌆</span>
                    </div>
                </div>

            </div><!-- /form-grid -->

            <div class="submit-row">
                <button type="submit" class="btn-primary">✅ Save User</button>
                <button type="button" class="btn-secondary" onclick="document.getElementById('addForm').reset(); switchType(document.getElementById('userType').value);">🔄 Reset</button>
            </div>
        </form>
    </div>
</div>

<script>
    switchType('staff');

    function switchType(type) {
        document.getElementById('userType').value = type;

        // Update tab active state
        var tabs = document.querySelectorAll('.type-tab');
        var types = ['staff', 'delivery_staff', 'customer'];
        tabs.forEach(function(t, i) {
            t.classList.toggle('active', types[i] === type);
        });

        // Show/hide field groups
        document.querySelectorAll('.staff-only').forEach(function(el) {
            el.style.display = type === 'staff' ? 'flex' : 'none';
        });
        document.querySelectorAll('.delivery-only').forEach(function(el) {
            el.style.display = type === 'delivery_staff' ? 'flex' : 'none';
        });
        document.querySelectorAll('.customer-only').forEach(function(el) {
            el.style.display = type === 'customer' ? 'flex' : 'none';
        });

        // Update email note
        var emailNote = document.getElementById('emailNote');
        if (type === 'customer') {
            emailNote.style.display = 'none';
        } else {
            emailNote.style.display = 'block';
            emailNote.textContent = type === 'delivery_staff'
                ? '📧 Delivery portal link + credentials will be emailed.'
                : '📧 Staff portal link + credentials will be emailed.';
        }

        // required flags
        var staffUsernameEl = document.getElementById('staffUsername');
        var pw1El           = document.getElementById('pw1');
        var pw2El           = document.getElementById('pw2');
        var delivUsernameEl = document.getElementById('delivUsername');
        var dpw1El          = document.getElementById('dpw1');
        var dpw2El          = document.getElementById('dpw2');

        if (staffUsernameEl) staffUsernameEl.required = (type === 'staff');
        if (pw1El)           pw1El.required            = (type === 'staff');
        if (pw2El)           pw2El.required            = (type === 'staff');
        if (delivUsernameEl) delivUsernameEl.required   = (type === 'delivery_staff');
        if (dpw1El)          dpw1El.required            = (type === 'delivery_staff');
        if (dpw2El)          dpw2El.required            = (type === 'delivery_staff');
    }

    function togglePw(id, btn) {
        var el = document.getElementById(id);
        el.type = el.type === 'password' ? 'text' : 'password';
        btn.textContent = el.type === 'password' ? '👁️' : '🙈';
    }

    document.getElementById('addForm').addEventListener('submit', function(e) {
        var type = document.getElementById('userType').value;
        if (type === 'staff') {
            var pw1 = document.getElementById('pw1').value;
            var pw2 = document.getElementById('pw2').value;
            if (pw1 !== pw2) { e.preventDefault(); alert('Passwords do not match!'); }
        } else if (type === 'delivery_staff') {
            var dpw1 = document.getElementById('dpw1').value;
            var dpw2 = document.getElementById('dpw2').value;
            if (dpw1 !== dpw2) { e.preventDefault(); alert('Passwords do not match!'); }
        }
    });
</script>
</body>
</html>
