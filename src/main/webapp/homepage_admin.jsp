<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.UserDAO" %>
<%
    HttpSession sessionObj = request.getSession(false);
    if (sessionObj != null) {
        String role = (String) sessionObj.getAttribute("role");
        if ("admin".equalsIgnoreCase(role)) {
            response.sendRedirect("adminDashboard.jsp");
            return;
        }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Portal</title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@600;700&family=DM+Sans:wght@300;400;500;600&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;
  --bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;
  --text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;
  --danger:#e05050;--success:#27a96c;
}
body{
  font-family:'DM Sans',sans-serif;background:var(--bg);
  color:var(--text);min-height:100vh;display:flex;align-items:stretch;
}

/* ── SPLIT LAYOUT ── */
.portal-left{
  flex:1;display:flex;align-items:center;justify-content:center;
  padding:3rem 2rem;background:var(--bg);
}
.portal-right{
  width:42%;background:var(--primary);
  display:flex;flex-direction:column;align-items:center;justify-content:center;
  padding:3rem 2.5rem;position:relative;overflow:hidden;min-height:100vh;
}
.portal-right::before{
  content:'';position:absolute;top:-80px;right:-80px;
  width:300px;height:300px;border-radius:50%;
  background:radial-gradient(circle,rgba(240,192,64,0.15),transparent 70%);
}

/* ── CARDS ── */
.portal-card{
  width:100%;max-width:420px;
  background:var(--surface);border:1px solid var(--border);
  border-radius:16px;padding:2.5rem;
  box-shadow:0 4px 24px rgba(10,126,116,0.12);
}
.brand-logo{display:flex;align-items:center;gap:10px;margin-bottom:2rem;}
.brand-icon{
  width:42px;height:42px;background:var(--accent);border-radius:10px;
  display:flex;align-items:center;justify-content:center;font-size:1.1rem;
}
.brand-text{
  font-family:'Playfair Display',serif;
  font-size:1.5rem;font-weight:700;color:var(--primary);
}
.brand-text .sync{color:var(--accent-dk);}

/* ── SECTION TITLE ── */
.section-label{
  font-size:.68rem;font-weight:700;text-transform:uppercase;
  letter-spacing:.12em;color:var(--muted);
  margin-bottom:.75rem;display:flex;align-items:center;gap:8px;
}
.section-label::after{content:'';flex:1;height:1px;background:var(--border);}

/* ── BUTTONS ── */
.portal-btn{
  display:flex;align-items:center;gap:10px;
  width:100%;padding:.85rem 1.2rem;border-radius:10px;
  font-family:'DM Sans',sans-serif;font-size:.9rem;font-weight:600;
  text-decoration:none;cursor:pointer;border:none;
  transition:all .2s;margin-bottom:.65rem;
}
.portal-btn:last-child{margin-bottom:0;}
.portal-btn .btn-icon{font-size:1rem;flex-shrink:0;}
.portal-btn .btn-text{flex:1;}
.portal-btn .btn-arrow{font-size:.8rem;color:inherit;opacity:.6;}

.btn-primary{background:var(--primary);color:#fff;}
.btn-primary:hover{background:var(--primary-dk);transform:translateY(-1px);box-shadow:0 4px 16px rgba(10,126,116,0.25);}

.btn-secondary{background:transparent;border:1.5px solid var(--border);color:var(--text2);}
.btn-secondary:hover{border-color:var(--primary);color:var(--primary);background:var(--primary-lt);}

.btn-delivery-login{background:linear-gradient(135deg,#1e7a40,#165c30);color:#d4f0de;border:1px solid rgba(60,200,100,0.3);}
.btn-delivery-login:hover{background:linear-gradient(135deg,#228a48,#1a6e38);transform:translateY(-1px);box-shadow:0 4px 16px rgba(30,150,70,0.35);}

.btn-delivery-reg{background:transparent;border:1.5px solid rgba(60,200,100,0.35);color:#1e7a40;}
.btn-delivery-reg:hover{background:rgba(30,122,64,0.06);border-color:#1e7a40;transform:translateY(-1px);}

/* ── DIVIDER ── */
.divider{height:1px;background:var(--border);margin:1.25rem 0;}

.portal-footer{text-align:center;margin-top:1.5rem;font-size:.75rem;color:var(--muted);}

/* ── RIGHT PANEL ── */
.right-logo{
  font-family:'Playfair Display',serif;font-size:2.2rem;font-weight:700;
  color:#fff;margin-bottom:.5rem;position:relative;z-index:1;
}
.right-logo .sync{color:var(--accent);}
.right-tagline{
  color:rgba(255,255,255,0.6);font-size:.78rem;
  letter-spacing:.1em;text-transform:uppercase;
  margin-bottom:2.5rem;position:relative;z-index:1;
}
.right-features{
  list-style:none;width:100%;max-width:280px;
  display:flex;flex-direction:column;gap:1.1rem;
  position:relative;z-index:1;
}
.right-features li{
  display:flex;align-items:flex-start;gap:.75rem;
  font-size:.84rem;color:rgba(255,255,255,.85);line-height:1.5;
}
.feat-icon{
  width:34px;height:34px;border-radius:9px;
  display:flex;align-items:center;justify-content:center;
  font-size:.9rem;flex-shrink:0;
}
.feat-text strong{display:block;color:#fff;font-size:.87rem;margin-bottom:.1rem;}
.feat-text span{color:rgba(255,255,255,.6);font-size:.77rem;}
.divider-bar{
  width:50px;height:2px;
  background:linear-gradient(90deg,var(--accent),transparent);
  border-radius:2px;margin:1.5rem 0;position:relative;z-index:1;
}

@media(max-width:768px){
  body{flex-direction:column;}
  .portal-right{width:100%;min-height:auto;padding:2.5rem 1.5rem;}
}
</style>
</head>
<body>

<!-- LEFT: Portal Panel -->
<div class="portal-left">
  <div class="portal-card">

    <div class="brand-logo">
      <div class="brand-icon">🧾</div>
      <div class="brand-text">Bill<span class="sync">Sync</span></div>
    </div>

    <!-- ── Admin Section ── -->
    <div class="section-label">🛡️ Admin Portal</div>

    <a href="login.jsp" class="portal-btn btn-primary">
      <span class="btn-icon">🔐</span>
      <span class="btn-text">Admin Login</span>
      <span class="btn-arrow">→</span>
    </a>
    <a href="adminRegister.jsp" class="portal-btn btn-secondary">
      <span class="btn-icon">✏️</span>
      <span class="btn-text">Admin Register</span>
      <span class="btn-arrow">→</span>
    </a>

    <div class="divider"></div>

    <!-- ── Delivery Staff Section ── -->
    <div class="section-label">🚚 Delivery Staff Portal</div>

<a href="delivery?action=login" class="portal-btn btn-delivery-login">
      <span class="btn-icon">🚚</span>
      <span class="btn-text">Delivery Staff Login</span>
      <span class="btn-arrow">→</span>
    </a>
    <a href="deliveryStaffRegister.jsp" class="portal-btn btn-delivery-reg">
      <span class="btn-icon">📝</span>
      <span class="btn-text">Apply as Delivery Partner</span>
      <span class="btn-arrow">→</span>
    </a>

    <div class="portal-footer">© 2026 BillSync System</div>
  </div>
</div>

<!-- RIGHT: Branding Panel -->
<div class="portal-right">
  <div class="right-logo">Bill<span class="sync">Sync</span></div>
  <div class="right-tagline">Unified Operations Center</div>
  <ul class="right-features">
    <li>
      <div class="feat-icon" style="background:rgba(240,192,64,0.2)">🛡️</div>
      <div class="feat-text">
        <strong>Full System Access</strong>
        <span>Manage all users, staff, and customers</span>
      </div>
    </li>
    <li>
      <div class="feat-icon" style="background:rgba(255,255,255,0.1)">📦</div>
      <div class="feat-text">
        <strong>Product Control</strong>
        <span>Add, edit, and track inventory</span>
      </div>
    </li>
    <li>
      <div class="feat-icon" style="background:rgba(255,255,255,0.1)">🚚</div>
      <div class="feat-text">
        <strong>Delivery Management</strong>
        <span>Track partners, KYC approvals &amp; assignments</span>
      </div>
    </li>
    <li>
      <div class="feat-icon" style="background:rgba(255,255,255,0.1)">📈</div>
      <div class="feat-text">
        <strong>Sales Reports</strong>
        <span>View revenue analytics and billing stats</span>
      </div>
    </li>
  </ul>
  <div class="divider-bar"></div>
</div>

</body>
</html>
