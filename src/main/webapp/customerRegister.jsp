<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%
    HttpSession existingSession = request.getSession(false);
    if (existingSession != null && existingSession.getAttribute("role") != null) {
        String r = (String) existingSession.getAttribute("role");
        if ("customer".equalsIgnoreCase(r)) {
            response.sendRedirect("customerDashboard.jsp"); return;
        }
    }
    String errorMsg   = (String) request.getAttribute("error");
    String successMsg = (String) request.getAttribute("success");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Customer Registration</title>

<style>
*,::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
    --bg:#f4f6f5;--primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
    --accent:#f0c040;--accent-dk:#c9a020;
    --text:#1a2e2c;--muted:#6b8f8b;--border:#dde8e6;
}

html{height:100%;overflow-y:scroll}
body{
    font-family:'DM Sans',sans-serif;
    background:var(--bg);color:var(--text);
    min-height:100%;display:flex;
}

/* ── LEFT PANEL ── */
.left-panel{
    width:55%;background:#fff;
    display:flex;align-items:flex-start;justify-content:center;
    padding:3rem;min-height:100vh;
    border-right:1px solid var(--border);
}
.left-inner{width:100%;max-width:420px;padding-bottom:3rem}

.left-logo{
    font-family:'Playfair Display',serif;
    font-size:1.3rem;font-weight:700;
    color:var(--text);margin-bottom:1.5rem;
    display:flex;align-items:center;gap:.5rem;
}
.left-logo span{color:var(--accent-dk)}
.logo-icon{
    width:34px;height:34px;border-radius:9px;
    background:var(--accent);
    display:flex;align-items:center;justify-content:center;font-size:.9rem;
}
.left-title{
    font-family:'Playfair Display',serif;
    font-size:1.7rem;font-weight:700;color:var(--text);margin-bottom:.3rem;
}
.left-sub{color:var(--muted);font-size:.86rem;margin-bottom:1.8rem;line-height:1.6}

.alert{
    padding:.75rem 1rem;border-radius:9px;
    margin-bottom:1.2rem;font-size:.83rem;
    display:flex;align-items:center;gap:.5rem;
}
.alert-error  {background:#f8d7da;border:1px solid #f1aeb5;color:#721c24}
.alert-success{background:#d4edda;border:1px solid #b8dfc5;color:#155724}

/* ── FORM GRID ── */
.form-grid{display:grid;grid-template-columns:1fr 1fr;gap:1.1rem}
.full{grid-column:1/-1}

.form-group{display:flex;flex-direction:column;gap:.4rem}
.form-label{
    font-size:.72rem;font-weight:600;
    text-transform:uppercase;letter-spacing:.07em;color:var(--muted);
}
.req{color:var(--primary)}

.form-input,.form-select{
    width:100%;
    padding:.78rem 1rem;
    border:1.5px solid var(--border);
    border-radius:9px;box-sizing:border-box;
    font-family:'DM Sans',sans-serif;
    font-size:.9rem;
    color:var(--text);
    background:#fafafa;
    outline:none;
    transition:border-color .2s,box-shadow .2s;
    appearance:none;
}
.form-input:focus,.form-select:focus{
    border-color:var(--primary);
    box-shadow:0 0 0 3px rgba(10,126,116,0.1);
    background:#fff;
}
.form-input::placeholder{color:var(--muted)}

.pw-wrap{position:relative}
.pw-wrap .form-input{padding-right:2.8rem}
.toggle-pw{
    position:absolute;right:10px;top:50%;
    transform:translateY(-50%);
    background:none;border:none;
    color:var(--muted);cursor:pointer;font-size:1rem;
    padding:4px;line-height:1;z-index:2;
}
.toggle-pw:hover{color:var(--primary)}

.divider{
    grid-column:1/-1;
    border:none;border-top:1px solid var(--border);margin:.2rem 0;
}

.btn-wrap{grid-column:1/-1;margin-top:.5rem}
.btn-register{
    width:100%;padding:1rem;
    background:var(--primary);
    border:none;border-radius:10px;
    font-family:'DM Sans',sans-serif;
    font-size:1rem;font-weight:700;color:#fff;
    cursor:pointer;
    transition:background .2s;display:block;
}
.btn-register:hover{background:var(--primary-dk)}

.login-link{
    grid-column:1/-1;text-align:center;
    font-size:.82rem;color:var(--muted);margin-top:.9rem;
}
.login-link a{color:var(--primary);text-decoration:none;font-weight:600}
.login-link a:hover{text-decoration:underline}

/* ── RIGHT PANEL ── */
.right-panel{
    width:45%;
    background:linear-gradient(145deg,var(--primary),var(--primary-dk));
    display:flex;flex-direction:column;
    align-items:center;justify-content:center;
    padding:3rem 2.5rem;
    position:sticky;top:0;height:100vh;
    overflow:hidden;z-index:1;
}
.right-panel::before{
    content:'';position:absolute;
    top:-80px;right:-80px;width:320px;height:320px;border-radius:50%;
    background:radial-gradient(circle,rgba(240,192,64,0.15),transparent 70%);pointer-events:none;
}
.right-logo{
    font-family:'Playfair Display',serif;
    font-size:1.8rem;font-weight:700;
    color:#fff;margin-bottom:.4rem;
    position:relative;z-index:1;
}
.right-logo span{color:var(--accent)}
.right-tagline{
    color:rgba(255,255,255,0.65);font-size:.78rem;
    letter-spacing:.1em;text-transform:uppercase;
    margin-bottom:2.5rem;position:relative;z-index:1;
}
.feature-list{
    list-style:none;width:100%;max-width:300px;
    display:flex;flex-direction:column;gap:1rem;
    position:relative;z-index:1;margin-bottom:2.5rem;
}
.feature-list li{
    display:flex;align-items:flex-start;gap:.75rem;
    font-size:.85rem;color:rgba(255,255,255,.85);line-height:1.5;
}
.feat-icon{
    width:32px;height:32px;border-radius:8px;
    display:flex;align-items:center;justify-content:center;
    font-size:.9rem;flex-shrink:0;
}
.feat-text strong{display:block;color:#fff;font-size:.87rem;margin-bottom:.1rem}
.feat-text span{color:rgba(255,255,255,.6);font-size:.78rem}
.right-divider{
    width:60px;height:2px;
    background:linear-gradient(90deg,var(--accent),transparent);
    border-radius:2px;margin-bottom:2rem;position:relative;z-index:1;
}

@media(max-width:768px){
    body{flex-direction:column}
    .left-panel{width:100%;padding:2rem 1.5rem;min-height:auto}
    .right-panel{width:100%;position:relative;height:auto;padding:2.5rem 1.5rem}
    .form-grid{grid-template-columns:1fr}
    .full,.btn-wrap,.login-link,.divider{grid-column:1}
}
</style>
</head>
<body>
<div class="bg-canvas"></div>
<div class="bg-grid"></div>

<!-- LEFT: Form -->
<div class="left-panel">
    <div class="left-inner">

        <div class="left-logo">
            <div class="logo-icon">🧾</div>
            Bill<span>Sync</span>
        </div>

        <div class="left-title">Create Account</div>
        

        <% if (errorMsg != null && !errorMsg.isEmpty()) { %>
        <div class="alert alert-error">⚠️ <%= errorMsg %></div>
        <% } %>
        <% if (successMsg != null && !successMsg.isEmpty()) { %>
        <div class="alert alert-success">✅ <%= successMsg %></div>
        <% } %>

  <form action="${pageContext.request.contextPath}/CustomerRegisterServlet" method="post" id="regForm">
            <div class="form-grid">

                <!-- First Name -->
                <div class="form-group">
                    <label class="form-label" for="firstName">First Name <span class="req">*</span></label>
                    <input type="text" id="firstName" name="firstName"
                           class="form-input" placeholder="John"
                           required>
                </div>

                <!-- Last Name -->
                <div class="form-group">
                    <label class="form-label" for="lastName">Last Name <span class="req">*</span></label>
                    <input type="text" id="lastName" name="lastName"
                           class="form-input" placeholder="Doe"
                           required>
                </div>

                <!-- Email -->
                <div class="form-group full">
                    <label class="form-label" for="email">Email Address <span class="req">*</span></label>
                    <input type="email" id="email" name="email"
                           class="form-input" placeholder="john@example.com"
                           required>
                </div>

                <!-- Phone -->
                <div class="form-group full">
                    <label class="form-label" for="phone">Phone Number <span class="req">*</span></label>
                    <input type="tel" id="phone" name="phone"
                           class="form-input" placeholder="e.g. 09123456789"
                           required>
                </div>

                <!-- Address -->
                <div class="form-group full">
                    <label class="form-label" for="address">Address</label>
                    <input type="text" id="address" name="address"
                           class="form-input" placeholder="123 Main Street, City">
                </div>

                <hr class="divider">

                <!-- Username -->
                <div class="form-group full">
                    <label class="form-label" for="username">Username <span class="req">*</span></label>
                    <input type="text" id="username" name="username"
                           class="form-input" placeholder="Min 4 characters"
                           required minlength="4"
                           autocomplete="username">
                </div>
<div class="form-group full">
    <label class="form-label">Gender <span class="req">*</span></label>
    <select id="gender" name="gender" class="form-select" required>
        <option value="">-- Select Gender --</option>
        <option value="male">Male</option>
        <option value="female">Female</option>
        <option value="other">Other</option>
    </select>
</div><!-- City -->
<div class="form-group full">
    <label class="form-label" for="city">City <span class="req">*</span></label>
    <input type="text" id="city" name="city"
           class="form-input" placeholder="Enter your city"
           required>
</div>

                <!-- Password -->
                <div class="form-group">
                    <label class="form-label" for="pw1">Password <span class="req">*</span></label>
                    <div class="pw-wrap">
                        <input type="password" id="pw1" name="password"
                               class="form-input" placeholder="Min 6 characters"
                               required minlength="6"
                               autocomplete="new-password">
                        <button type="button" class="toggle-pw"
                                onclick="togglePw('pw1',this)" tabindex="-1">👁️</button>
                    </div>
                </div>

                <!-- Confirm Password -->
                <div class="form-group">
                    <label class="form-label" for="pw2">Confirm Password <span class="req">*</span></label>
                    <div class="pw-wrap">
                        <input type="password" id="pw2" name="confirmPassword"
                               class="form-input" placeholder="Re-enter password"
                               required
                               autocomplete="new-password">
                        <button type="button" class="toggle-pw"
                                onclick="togglePw('pw2',this)" tabindex="-1">👁️</button>
                    </div>
                </div>

                <!-- Submit Button -->
                <div class="btn-wrap full">
                    <button type="submit" class="btn-register">🚀 Create Account</button>
                </div>

                

            </div>
        </form>

    </div>
</div>

<!-- RIGHT: Branding -->
<div class="right-panel">
    <div class="grid-overlay"></div>
    <div class="right-logo">Bill<span>Sync</span></div>
    <div class="right-tagline">🥦 Fresh Food Delivery Platform</div>
    <ul class="feature-list">
        <li>
            <div class="feat-icon" style="background:#d4872a20">🛒</div>
            <div class="feat-text">
                <strong>Easy Ordering</strong>
                <span>Add items to your cart and place orders quickly with a simple checkout process.</span>
            </div>
        </li>
        <li>
            <div class="feat-icon" style="background:#50c87820">📦</div>
            <div class="feat-text">
                <strong>Inventory Tracking</strong>
                <span>Track your orders in real-time from confirmation to delivery</span>
            </div>
        </li>
        <li>
            <div class="feat-icon" style="background:#a878d820">🔒</div>
            <div class="feat-text">
                <strong>Secure Payments</strong>
                <span>Safe and secure payment options to ensure a smooth shopping experience.</span>
            </div>
        </li>
        <li>
            <div class="feat-icon" style="background:#e8439320">⚡</div>
            <div class="feat-text">
                <strong>Fast Delivery</strong>
                <span>Get your fresh food delivered quickly to your doorstep</span>
            </div>
        </li>
    </ul>
    <div class="right-divider"></div>
    
</div>

<script>
// Toggle password visibility
function togglePw(id, btn) {
    const inp = document.getElementById(id);
    if (inp.type === 'password') {
        inp.type = 'text'; btn.textContent = '🙈';
    } else {
        inp.type = 'password'; btn.textContent = '👁️';
    }
}

// Only check passwords match — everything else handled by browser
document.getElementById('regForm').addEventListener('submit', function(e) {
    const pw1 = document.getElementById('pw1').value;
    const pw2 = document.getElementById('pw2').value;
    if (pw1 !== pw2) {
        e.preventDefault();
        document.getElementById('pw2').setCustomValidity('Passwords do not match.');
        document.getElementById('pw2').reportValidity();
    } else {
        document.getElementById('pw2').setCustomValidity('');
    }
});

// Clear custom validity when user retypes confirm password
document.getElementById('pw2').addEventListener('input', function() {
    this.setCustomValidity('');
});
</script>

</body>
</html>