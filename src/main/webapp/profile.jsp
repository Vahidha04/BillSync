<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.UserDAO, com.sibs.dao.CustomerDAO" %>
<%@ page import="com.sibs.model.User, com.sibs.model.Customer" %>
<%
    String role        = (String)  session.getAttribute("role");
    Integer userId     = (Integer) session.getAttribute("userId");
    Integer customerId = (Integer) session.getAttribute("customerId");
    String flashMsg    = request.getParameter("msg");

    if (role == null) { response.sendRedirect("login.jsp"); return; }

    String fullName="",firstName="",lastName="",email="",phone="",
           gender="",username="",status="",createdAt="",address="",city="";

    if ("customer".equalsIgnoreCase(role) && customerId != null) {
        Customer c = new CustomerDAO().getCustomerById(customerId);
        if (c != null) {
            firstName = c.getFirstName()  != null ? c.getFirstName()  : "";
            lastName  = c.getLastName()   != null ? c.getLastName()   : "";
            email     = c.getEmail()      != null ? c.getEmail()      : "";
            phone     = c.getPhone()      != null ? c.getPhone()      : "";
            gender    = c.getGender()     != null ? c.getGender()     : "";
            status    = c.getStatus()     != null ? c.getStatus()     : "";
            address   = c.getAddress()    != null ? c.getAddress()    : "";
            city      = c.getCity()       != null ? c.getCity()       : "";
            username  = c.getUsername()   != null ? c.getUsername()   : "";
            createdAt = c.getCreatedAt()  != null ? c.getCreatedAt().toString().substring(0,10) : "";
            fullName  = firstName + " " + lastName;
        }
    } else if (userId != null) {
        User u = new UserDAO().getUserById(userId);
        if (u != null) {
            firstName = u.getFirstName()  != null ? u.getFirstName()  : "";
            lastName  = u.getLastName()   != null ? u.getLastName()   : "";
            email     = u.getEmail()      != null ? u.getEmail()      : "";
            phone     = u.getPhone()      != null ? u.getPhone()      : "";
            gender    = u.getGender()     != null ? u.getGender()     : "";
            username  = u.getUsername()   != null ? u.getUsername()   : "";
            status    = u.getStatus()     != null ? u.getStatus()     : "";
            createdAt = u.getCreatedAt()  != null ? u.getCreatedAt().toString().substring(0,10) : "";
            fullName  = firstName + " " + lastName;
        }
    }

    String backLink = "admin".equalsIgnoreCase(role)    ? "adminDashboard.jsp" :
                      "staff".equalsIgnoreCase(role)    ? "staffDashboard.jsp" :
                      "customer".equalsIgnoreCase(role) ? "customerDashboard.jsp" : "login.jsp";

    String roleEmoji = "admin".equalsIgnoreCase(role)    ? "🛡️" :
                       "staff".equalsIgnoreCase(role)    ? "👔" :
                       "customer".equalsIgnoreCase(role) ? "🛒" : "👤";

    String roleLabel = "admin".equalsIgnoreCase(role)    ? "Administrator" :
                       "staff".equalsIgnoreCase(role)    ? "Staff Member" :
                       "customer".equalsIgnoreCase(role) ? "Customer" : role.toUpperCase();
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — My Profile</title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@500;600;700&family=DM+Sans:wght@300;400;500;600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f0f4f3;
  --surface:#ffffff;
  --surface2:#f8fafa;
  --border:#dde8e6;
  --border-strong:#b2cec9;
  --teal:#0a7e74;
  --teal-dark:#085c55;
  --teal-light:#e8f5f3;
  --teal-mid:#b2dbd7;
  --gold:#f0c040;
  --gold-dark:#c9a020;
  --text:#0f2421;
  --text2:#2e4e4a;
  --muted:#5a7a77;
  --success:#1a8a45;
  --success-lt:#e6f5ec;
  --danger:#c0392b;
  --shadow-sm:0 1px 4px rgba(10,126,116,0.07);
  --shadow-md:0 4px 20px rgba(10,126,116,0.11);
  --shadow-lg:0 12px 40px rgba(10,126,116,0.15);
}

body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);
  min-height:100vh;display:flex;flex-direction:column;}

/* ── Topbar ── */
.topbar{background:var(--teal);padding:0 28px;height:60px;
  display:flex;align-items:center;justify-content:space-between;
  border-bottom:3px solid var(--gold);position:sticky;top:0;z-index:200;
  box-shadow:0 2px 16px rgba(10,40,38,0.18);}
.brand{font-family:'Playfair Display',serif;font-size:1.35rem;color:#fff;letter-spacing:-.01em;}
.brand span{color:var(--gold);}
.topbar-nav{display:flex;align-items:center;gap:8px;}
.topbar-nav a{color:rgba(255,255,255,0.85);font-size:.82rem;font-weight:500;
  text-decoration:none;padding:6px 14px;border-radius:20px;
  border:1px solid rgba(255,255,255,0.2);transition:all .2s;}
.topbar-nav a:hover{background:rgba(255,255,255,0.15);color:#fff;}

/* ── Layout ── */
.page-wrap{max-width:800px;margin:0 auto;padding:32px 18px 60px;width:100%;}

/* ── Flash ── */
.flash{padding:12px 16px;border-radius:10px;margin-bottom:20px;
  font-size:.88rem;font-weight:500;display:flex;align-items:center;gap:10px;
  animation:slideDown .3s ease;}
@keyframes slideDown{from{opacity:0;transform:translateY(-8px)}to{opacity:1;transform:translateY(0)}}
.flash-ok{background:var(--success-lt);border:1px solid #a8d5b8;color:#155a30;}
.flash-err{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010;}

/* ── Profile hero ── */
.profile-hero{
  background:linear-gradient(135deg,var(--teal) 0%,var(--teal-dark) 100%);
  border-radius:16px;padding:32px 36px;margin-bottom:20px;
  display:flex;align-items:center;gap:24px;
  box-shadow:var(--shadow-lg);position:relative;overflow:hidden;
}
.profile-hero::before{
  content:'';position:absolute;top:-60px;right:-60px;
  width:220px;height:220px;border-radius:50%;
  background:rgba(240,192,64,0.1);pointer-events:none;
}
.profile-hero::after{
  content:'';position:absolute;bottom:-40px;left:30%;
  width:160px;height:160px;border-radius:50%;
  background:rgba(255,255,255,0.04);pointer-events:none;
}
.avatar{width:80px;height:80px;border-radius:50%;flex-shrink:0;
  background:rgba(240,192,64,0.2);border:3px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;
  font-family:'Playfair Display',serif;font-size:2rem;font-weight:700;
  color:var(--gold);position:relative;z-index:1;}
.hero-text{position:relative;z-index:1;}
.hero-name{font-family:'Playfair Display',serif;font-size:1.6rem;
  font-weight:700;color:#fff;margin-bottom:4px;}
.hero-username{font-size:.82rem;color:rgba(255,255,255,0.65);margin-bottom:10px;}
.hero-badges{display:flex;gap:8px;flex-wrap:wrap;}
.role-chip{display:inline-flex;align-items:center;gap:5px;
  padding:4px 12px;border-radius:20px;font-size:.74rem;font-weight:700;
  background:rgba(240,192,64,0.15);border:1px solid rgba(240,192,64,0.4);color:var(--gold);}
.status-chip{display:inline-flex;align-items:center;gap:5px;
  padding:4px 12px;border-radius:20px;font-size:.74rem;font-weight:600;}
.status-chip.active{background:rgba(39,169,108,0.2);border:1px solid rgba(39,169,108,0.4);color:#7de8b0;}
.status-chip.inactive{background:rgba(224,80,80,0.2);border:1px solid rgba(224,80,80,0.4);color:#ff9090;}
.hero-edit-btn{margin-left:auto;position:relative;z-index:1;flex-shrink:0;
  padding:9px 20px;background:rgba(255,255,255,0.12);
  border:1.5px solid rgba(255,255,255,0.25);border-radius:10px;
  color:#fff;font-family:'DM Sans',sans-serif;font-size:.84rem;
  font-weight:600;cursor:pointer;transition:all .2s;white-space:nowrap;}
.hero-edit-btn:hover{background:rgba(255,255,255,0.22);border-color:rgba(255,255,255,0.5);}

/* ── Info card ── */
.info-card{background:var(--surface);border:1px solid var(--border);
  border-radius:14px;overflow:hidden;box-shadow:var(--shadow-md);margin-bottom:16px;}
.info-card-head{padding:14px 22px;background:var(--teal-light);
  border-bottom:1px solid var(--border);display:flex;align-items:center;gap:8px;}
.info-card-title{font-size:.8rem;font-weight:700;text-transform:uppercase;
  letter-spacing:.08em;color:var(--teal);}

.info-grid{display:grid;grid-template-columns:1fr 1fr;}
.info-item{padding:16px 22px;border-bottom:1px solid var(--border);
  border-right:1px solid var(--border);}
.info-item:nth-child(even){border-right:none;}
.info-item.full{grid-column:1/-1;border-right:none;}
.info-item:last-child{border-bottom:none;}
.info-item:nth-last-child(2):nth-child(odd){border-bottom:none;}
.info-label{font-size:.67rem;font-weight:700;text-transform:uppercase;
  letter-spacing:.08em;color:var(--muted);margin-bottom:5px;}
.info-value{font-size:.92rem;font-weight:500;color:var(--text);}
.info-value.empty{color:var(--muted);font-style:italic;font-size:.84rem;}

/* ── Action bar ── */
.action-bar{display:flex;gap:10px;flex-wrap:wrap;margin-top:4px;}
.btn{padding:9px 20px;border-radius:9px;font-size:.84rem;font-weight:600;
  cursor:pointer;border:none;text-decoration:none;
  display:inline-flex;align-items:center;gap:6px;
  font-family:'DM Sans',sans-serif;transition:all .2s;white-space:nowrap;}
.btn-teal{background:var(--teal);color:#fff;}
.btn-teal:hover{background:var(--teal-dark);}
.btn-gold{background:var(--gold);color:var(--text);}
.btn-gold:hover{background:var(--gold-dark);color:#fff;}
.btn-outline{background:transparent;border:1.5px solid var(--border);color:var(--muted);}
.btn-outline:hover{border-color:var(--teal);color:var(--teal);}
.btn-danger{background:transparent;border:1.5px solid #e8b4ad;color:var(--danger);}
.btn-danger:hover{background:var(--danger);color:#fff;}

/* ── Edit Modal ── */
.modal-overlay{display:none;position:fixed;inset:0;
  background:rgba(8,22,20,0.65);z-index:900;
  align-items:center;justify-content:center;
  backdrop-filter:blur(4px);padding:1rem;}
.modal-overlay.open{display:flex;}
.modal{background:var(--surface);border:1px solid var(--border);
  border-radius:16px;width:100%;max-width:540px;max-height:92vh;
  overflow-y:auto;box-shadow:var(--shadow-lg);
  animation:modalPop .22s ease;}
@keyframes modalPop{from{opacity:0;transform:scale(.96) translateY(8px)}to{opacity:1;transform:scale(1) translateY(0)}}
.modal-head{padding:18px 22px;background:var(--teal-light);
  border-bottom:1px solid var(--border);
  display:flex;align-items:center;justify-content:space-between;}
.modal-head-title{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--teal);}
.modal-close-btn{background:none;border:none;font-size:1.3rem;
  cursor:pointer;color:var(--muted);width:30px;height:30px;
  border-radius:50%;display:flex;align-items:center;justify-content:center;transition:all .15s;}
.modal-close-btn:hover{background:#fdf0ee;color:var(--danger);}
.modal-body{padding:22px;}
.form-grid{display:grid;grid-template-columns:1fr 1fr;gap:14px;}
.fg{display:flex;flex-direction:column;gap:5px;}
.fg.full{grid-column:1/-1;}
.fl{font-size:.7rem;font-weight:700;text-transform:uppercase;
  letter-spacing:.07em;color:var(--muted);}
.fi,.fs{width:100%;padding:9px 13px;
  background:var(--surface2);border:1.5px solid var(--border);
  border-radius:8px;color:var(--text);
  font-family:'DM Sans',sans-serif;font-size:.88rem;outline:none;transition:border-color .2s;}
.fi:focus,.fs:focus{border-color:var(--teal);box-shadow:0 0 0 3px rgba(10,126,116,0.1);}
.modal-actions{display:flex;gap:10px;margin-top:18px;justify-content:flex-end;}

/* ── Member since decoration ── */
.since-badge{display:inline-flex;align-items:center;gap:5px;
  background:var(--teal-light);border:1px solid var(--teal-mid);
  border-radius:6px;padding:3px 9px;font-size:.8rem;font-weight:600;color:var(--teal);}

@media(max-width:600px){
  .info-grid{grid-template-columns:1fr;}
  .info-item{border-right:none;}
  .info-item.full{grid-column:1;}
  .form-grid{grid-template-columns:1fr;}
  .fg.full{grid-column:1;}
  .profile-hero{flex-direction:column;text-align:center;padding:24px 20px;}
  .hero-edit-btn{margin-left:0;}
  .hero-badges{justify-content:center;}
}
</style>
</head>
<body>

<!-- Topbar -->
<div class="topbar">
  <div class="brand">Bill<span>Sync</span></div>
  <nav class="topbar-nav">
    <a href="<%= backLink %>">← Dashboard</a>
    <a href="LogoutServlet">🚪 Sign Out</a>
  </nav>
</div>

<div class="page-wrap">

  <!-- Flash -->
  <% if ("updated".equals(flashMsg)) { %>
  <div class="flash flash-ok">✅ Profile updated successfully.</div>
  <% } else if ("error".equals(flashMsg)) { %>
  <div class="flash flash-err">⚠️ Something went wrong. Please try again.</div>
  <% } %>

  <!-- Hero -->
  <div class="profile-hero">
    <div class="avatar">
      <%= fullName.isEmpty() ? "?" : fullName.substring(0,1).toUpperCase() %>
    </div>
    <div class="hero-text">
      <div class="hero-name"><%= fullName.isEmpty() ? "My Profile" : fullName %></div>
      <div class="hero-username"><%= username.isEmpty() ? "" : "@" + username %></div>
      <div class="hero-badges">
        <span class="role-chip"><%= roleEmoji %> <%= roleLabel %></span>
        <span class="status-chip <%= "active".equalsIgnoreCase(status) ? "active" : "inactive" %>">
          <%= "active".equalsIgnoreCase(status) ? "● Active" : "● Inactive" %>
        </span>
      </div>
    </div>
    <button class="hero-edit-btn" onclick="openEditModal()">✏️ Edit Profile</button>
  </div>

  <!-- Personal Info Card -->
  <div class="info-card">
    <div class="info-card-head">
      <span>👤</span>
      <div class="info-card-title">Personal Information</div>
    </div>
    <div class="info-grid">

      <div class="info-item">
        <div class="info-label">First Name</div>
        <div class="info-value <%= firstName.isEmpty()?"empty":"" %>">
          <%= firstName.isEmpty() ? "Not provided" : firstName %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Last Name</div>
        <div class="info-value <%= lastName.isEmpty()?"empty":"" %>">
          <%= lastName.isEmpty() ? "Not provided" : lastName %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Email Address</div>
        <div class="info-value <%= email.isEmpty()?"empty":"" %>">
          <%= email.isEmpty() ? "Not provided" : email %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Phone Number</div>
        <div class="info-value <%= phone.isEmpty()?"empty":"" %>">
          <%= phone.isEmpty() ? "Not provided" : phone %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Gender</div>
        <div class="info-value <%= gender.isEmpty()?"empty":"" %>">
          <%= gender.isEmpty() ? "Not provided" : gender %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Username</div>
        <div class="info-value <%= username.isEmpty()?"empty":"" %>">
          <%= username.isEmpty() ? "Not provided" : "@" + username %>
        </div>
      </div>

      <% if ("customer".equalsIgnoreCase(role)) { %>
      <div class="info-item full">
        <div class="info-label">Address</div>
        <div class="info-value <%= address.isEmpty()?"empty":"" %>">
          <%= address.isEmpty() ? "Not provided" : address %>
        </div>
      </div>
      <div class="info-item">
        <div class="info-label">City</div>
        <div class="info-value <%= city.isEmpty()?"empty":"" %>">
          <%= city.isEmpty() ? "Not provided" : city %>
        </div>
      </div>
      <% } %>

      <div class="info-item">
        <div class="info-label">Member Since</div>
        <div class="info-value">
          <% if (!createdAt.isEmpty()) { %>
          <span class="since-badge">📅 <%= createdAt %></span>
          <% } else { %>
          <span class="info-value empty">N/A</span>
          <% } %>
        </div>
      </div>

      <div class="info-item">
        <div class="info-label">Role</div>
        <div class="info-value"><%= roleEmoji %> <%= roleLabel %></div>
      </div>

    </div>
  </div>

  <!-- Action bar -->
  <div class="action-bar">
    <a href="<%= backLink %>" class="btn btn-teal">← Back to Dashboard</a>
    
    <a href="LogoutServlet" class="btn btn-danger">🚪 Sign Out</a>
  </div>

</div><!-- /page-wrap -->


<!-- ── EDIT MODAL ── -->
<div class="modal-overlay" id="editModal">
  <div class="modal">
    <div class="modal-head">
      <div class="modal-head-title">✏️ Edit Profile</div>
      <button class="modal-close-btn" onclick="closeEditModal()">×</button>
    </div>
    <div class="modal-body">
      <form action="editProfile" method="post">
        <div class="form-grid">

          <div class="fg">
            <label class="fl">First Name <span style="color:#c0392b">*</span></label>
            <input class="fi" type="text" name="firstName"
                   value="<%= firstName %>" required placeholder="Enter first name">
          </div>

          <div class="fg">
            <label class="fl">Last Name</label>
            <input class="fi" type="text" name="lastName"
                   value="<%= lastName %>" placeholder="Enter last name">
          </div>

          <div class="fg">
            <label class="fl">Email Address</label>
            <input class="fi" type="email" name="email"
                   value="<%= email %>" placeholder="your@email.com">
          </div>

          <div class="fg">
            <label class="fl">Phone Number</label>
            <input class="fi" type="tel" name="phone"
                   value="<%= phone %>" placeholder="10-digit number">
          </div>

          <div class="fg">
            <label class="fl">Gender</label>
            <select class="fs" name="gender">
              <option value="">— Select gender —</option>
              <option value="Male"   <%= "Male".equals(gender)   ? "selected" : "" %>>Male</option>
              <option value="Female" <%= "Female".equals(gender) ? "selected" : "" %>>Female</option>
              <option value="Other"  <%= "Other".equals(gender)  ? "selected" : "" %>>Other</option>
            </select>
          </div>

          <% if ("customer".equalsIgnoreCase(role)) { %>
          <div class="fg">
            <label class="fl">City</label>
            <input class="fi" type="text" name="city"
                   value="<%= city %>" placeholder="Your city">
          </div>
          <div class="fg full">
            <label class="fl">Address</label>
            <input class="fi" type="text" name="address"
                   value="<%= address %>" placeholder="Full address">
          </div>
          <% } %>

        </div>

        <div style="background:var(--teal-light);border:1px solid var(--teal-mid);
             border-radius:8px;padding:10px 14px;margin-top:14px;
             font-size:.78rem;color:var(--muted);">
          💡 Username and password changes require contacting your administrator.
        </div>

        <div class="modal-actions">
          <button type="button" class="btn btn-outline"
                  onclick="closeEditModal()">Cancel</button>
          <button type="submit" class="btn btn-teal">💾 Save Changes</button>
        </div>
      </form>
    </div>
  </div>
</div>

<script>
function openEditModal()  { document.getElementById('editModal').classList.add('open'); }
function closeEditModal() { document.getElementById('editModal').classList.remove('open'); }
document.getElementById('editModal').addEventListener('click', function(e) {
  if (e.target === this) closeEditModal();
});
<% if ("error".equals(flashMsg)) { %>
window.addEventListener('DOMContentLoaded', openEditModal);
<% } %>
</script>
</body>
</html>
