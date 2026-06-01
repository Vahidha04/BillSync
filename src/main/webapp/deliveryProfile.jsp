<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, com.sibs.dao.DBConnection" %>
<%
    HttpSession sess = request.getSession(false);
    Integer staffId   = (sess != null) ? (Integer) sess.getAttribute("deliveryStaffId") : null;
    String  staffName = (sess != null) ? (String)  sess.getAttribute("deliveryStaffName") : null;
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";

    String dbFirst="", dbLast="", dbEmail="", dbPhone="", dbGender="",
           dbVehicle="", dbUsername="", dbStatus="";
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT first_name, last_name, email, phone, gender, " +
             "vehicle_number, username, status FROM users WHERE id=?")) {
        ps.setInt(1, staffId);
        ResultSet rs = ps.executeQuery();
        if (rs.next()) {
            dbFirst   = rs.getString("first_name")     != null ? rs.getString("first_name") : "";
            dbLast    = rs.getString("last_name")      != null ? rs.getString("last_name") : "";
            dbEmail   = rs.getString("email")          != null ? rs.getString("email") : "";
            dbPhone   = rs.getString("phone")          != null ? rs.getString("phone") : "";
            dbGender  = rs.getString("gender")         != null ? rs.getString("gender") : "";
            dbVehicle = rs.getString("vehicle_number") != null ? rs.getString("vehicle_number") : "";
            dbUsername= rs.getString("username")       != null ? rs.getString("username") : "";
            dbStatus  = rs.getString("status")         != null ? rs.getString("status") : "";
        }
    } catch (Exception ignored) {}

    String flashMsg = request.getParameter("msg");
    String flashErr = request.getParameter("error");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — My Profile</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#fff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* ── Sidebar ── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100;box-shadow:2px 0 16px rgba(10,126,116,.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar-lg{width:52px;height:52px;border-radius:50%;background:rgba(240,192,64,.25);border:2px solid rgba(240,192,64,.5);
  display:flex;align-items:center;justify-content:center;font-size:1.3rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a:hover{color:#fff;background:rgba(255,255,255,.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,.1)}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,.12);border:1px solid rgba(224,80,80,.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,.22)}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem}
.tb-title span{color:var(--accent)}
.content{padding:1.75rem;flex:1;max-width:720px}

/* ── Profile hero ── */
.profile-hero{background:linear-gradient(135deg,var(--primary),var(--primary-dk));border-radius:16px;
  padding:1.6rem 2rem;margin-bottom:1.5rem;display:flex;align-items:center;
  justify-content:space-between;position:relative;overflow:hidden;gap:1rem;flex-wrap:wrap}
.profile-hero::before{content:'';position:absolute;top:-30px;right:-30px;width:160px;height:160px;
  border-radius:50%;background:rgba(240,192,64,.1)}
.ph-left{display:flex;align-items:center;gap:1.4rem;position:relative;z-index:1}
.ph-avatar{width:72px;height:72px;border-radius:50%;background:rgba(240,192,64,.25);
  border:3px solid rgba(240,192,64,.6);display:flex;align-items:center;justify-content:center;
  font-size:2rem;font-weight:700;color:var(--accent);flex-shrink:0}
.ph-name{font-family:'Playfair Display',serif;font-size:1.6rem;color:#fff;margin-bottom:.2rem}
.ph-username{font-size:.82rem;color:rgba(255,255,255,.65);margin-bottom:.5rem}
.status-pill{display:inline-flex;align-items:center;gap:.35rem;padding:.3rem .85rem;
  border-radius:20px;font-size:.74rem;font-weight:700}
.sp-active{background:rgba(39,169,108,.25);color:#5ddc9b;border:1px solid rgba(39,169,108,.4)}
.sp-pending{background:rgba(240,192,64,.2);color:var(--accent);border:1px solid rgba(240,192,64,.4)}
.sp-inactive{background:rgba(224,80,80,.2);color:#ff8a8a;border:1px solid rgba(224,80,80,.4)}

/* ── Edit toggle button in hero ── */
.btn-edit-toggle{padding:.55rem 1.2rem;border-radius:10px;font-size:.83rem;font-weight:700;
  cursor:pointer;border:2px solid rgba(255,255,255,.4);background:rgba(255,255,255,.12);
  color:#fff;font-family:'DM Sans',sans-serif;transition:all .2s;position:relative;z-index:1;
  display:flex;align-items:center;gap:.4rem}
.btn-edit-toggle:hover{background:rgba(255,255,255,.22);border-color:rgba(255,255,255,.7)}
.btn-edit-toggle.active{background:rgba(224,80,80,.25);border-color:rgba(224,80,80,.6);color:#ffaaaa}

/* ── Alerts ── */
.alert{padding:.85rem 1.1rem;border-radius:10px;font-size:.88rem;margin-bottom:1.2rem}
.alert-success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}

/* ── View mode cards ── */
.info-card{background:var(--surface);border:1.5px solid var(--border);border-radius:14px;
  padding:1.5rem;margin-bottom:1.2rem;box-shadow:0 2px 12px rgba(10,126,116,.05)}
.ic-head{display:flex;align-items:center;gap:.7rem;margin-bottom:1.2rem;
  padding-bottom:.9rem;border-bottom:1px solid var(--border)}
.ic-head-icon{font-size:1.05rem}
.ic-head-title{font-family:'Playfair Display',serif;font-size:1rem;font-weight:600;color:var(--text)}
.info-grid{display:grid;grid-template-columns:1fr 1fr;gap:.9rem}
@media(max-width:560px){.info-grid{grid-template-columns:1fr}}
.info-row{display:flex;flex-direction:column;gap:.25rem}
.info-row.full{grid-column:1/-1}
.ir-label{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.07em;color:var(--muted)}
.ir-value{font-size:.92rem;font-weight:600;color:var(--text);padding:.5rem .75rem;
  background:var(--bg);border:1.5px solid var(--border);border-radius:8px;min-height:38px;
  display:flex;align-items:center}
.ir-value.empty{color:var(--muted);font-style:italic;font-weight:400}

/* ── Edit mode form card ── */
.form-card{background:var(--surface);border:1.5px solid var(--primary);border-radius:14px;
  padding:1.6rem;margin-bottom:1.2rem;box-shadow:0 2px 20px rgba(10,126,116,.12);
  display:none}
.form-card.visible{display:block}
.fc-head{display:flex;align-items:center;gap:.75rem;margin-bottom:1.3rem;
  padding-bottom:1rem;border-bottom:1px solid var(--border)}
.fc-head-icon{font-size:1.1rem}
.fc-head-title{font-family:'Playfair Display',serif;font-size:1rem;font-weight:600}
.fc-head-badge{margin-left:auto;font-size:.7rem;background:var(--primary-lt);color:var(--primary);
  padding:.2rem .65rem;border-radius:20px;font-weight:700;border:1px solid var(--border)}

.form-grid{display:grid;grid-template-columns:1fr 1fr;gap:1rem}
@media(max-width:560px){.form-grid{grid-template-columns:1fr}}
.fg{display:flex;flex-direction:column;gap:.4rem}
.fg.full{grid-column:1/-1}
.fg label{font-size:.72rem;font-weight:600;text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}
.fg input,.fg select{
  border:1.5px solid var(--border);border-radius:9px;padding:10px 13px;
  font-family:'DM Sans',sans-serif;font-size:.88rem;color:var(--text);background:var(--bg);
  outline:none;transition:border-color .2s,box-shadow .2s}
.fg input:focus,.fg select:focus{
  border-color:var(--primary);background:#fff;box-shadow:0 0 0 3px rgba(10,126,116,.1)}
.fg input[readonly]{background:#f0f4f3;color:var(--muted);cursor:not-allowed}
.fg-note{font-size:.7rem;color:var(--muted);margin-top:.1rem}
.fg input.changed{border-color:var(--orange);background:#fffdf5}

/* ── Password section ── */
.pw-section{display:none;margin-top:1.2rem;padding-top:1.2rem;border-top:1px dashed var(--border)}
.pw-section.visible{display:block}
.pw-toggle-btn{background:none;border:none;color:var(--primary);font-size:.82rem;font-weight:600;
  cursor:pointer;font-family:'DM Sans',sans-serif;padding:.3rem 0;
  display:flex;align-items:center;gap:.35rem;text-decoration:underline}
.pw-toggle-btn:hover{color:var(--primary-dk)}
#pwErr{color:var(--red);font-size:.8rem;margin-top:.5rem;display:none;
  background:#fdf0ee;border:1px solid #e8b4ad;border-radius:7px;padding:.5rem .75rem}

/* ── Action buttons ── */
.btn-row{display:flex;gap:.75rem;margin-top:1rem;flex-wrap:wrap}
.btn-save{flex:1;min-width:140px;padding:12px;background:var(--primary);color:#fff;border:none;
  border-radius:11px;font-family:'Playfair Display',serif;font-size:.96rem;font-weight:600;
  cursor:pointer;transition:all .2s;display:flex;align-items:center;justify-content:center;gap:.4rem}
.btn-save:hover{background:var(--primary-dk);transform:translateY(-1px);
  box-shadow:0 6px 20px rgba(10,126,116,.25)}
.btn-cancel{padding:12px 1.4rem;background:#f4f6f5;border:1.5px solid var(--border);color:var(--muted);
  border-radius:11px;font-family:'DM Sans',sans-serif;font-size:.88rem;font-weight:600;
  cursor:pointer;transition:all .2s}
.btn-cancel:hover{background:var(--border);color:var(--text)}

/* ── Change indicator banner ── */
.change-banner{display:none;background:#fff8e6;border:1px solid #f0d080;border-radius:10px;
  padding:.7rem 1rem;margin-bottom:1rem;font-size:.83rem;color:#7a5c00;
  align-items:center;gap:.5rem}
.change-banner.visible{display:flex}
</style>
</head>
<body>

<!-- SIDEBAR -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🚚</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar-lg"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= dbFirst %> <%= dbLast %></div>
      <div class="sb-role">Delivery Partner</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery"><span class="ni">📊</span>Dashboard</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet"><span class="ni">💰</span>Wallet</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance"><span class="ni">🕐</span>Attendance</a>
    <a class="nav-a" href="deliverySlot.jsp"><span class="ni">📅</span>My Slots</a>
    <a class="nav-a" href="deliveryHelpdesk.jsp"><span class="ni">🎧</span>Help Desk</a>
    <a class="nav-a active" href="deliveryProfile.jsp"><span class="ni">👤</span>My Profile</a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<!-- MAIN -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — My Profile</div>
  </div>

  <div class="content">

    <!-- Profile Hero -->
    <div class="profile-hero">
      <div class="ph-left">
        <div class="ph-avatar"><%= firstLetter %></div>
        <div>
          <div class="ph-name" id="heroName"><%= dbFirst %> <%= dbLast %></div>
          <div class="ph-username">@<%= dbUsername %></div>
          <div class="status-pill
            <% if ("ACTIVE".equals(dbStatus)||"ONLINE".equals(dbStatus)||"OFFLINE".equals(dbStatus)||"BREAK".equals(dbStatus)) { %>sp-active<%
            } else if ("PENDING".equals(dbStatus)) { %>sp-pending<%
            } else { %>sp-inactive<% } %>">
            <% if ("ACTIVE".equals(dbStatus)||"ONLINE".equals(dbStatus)||"OFFLINE".equals(dbStatus)||"BREAK".equals(dbStatus)) { %>✅ Active<%
            } else if ("PENDING".equals(dbStatus)) { %>⏳ Pending Review<%
            } else { %>⚠ Inactive<% } %>
          </div>
        </div>
      </div>
      <button type="button" class="btn-edit-toggle" id="editToggleBtn" onclick="toggleEdit()">
        ✏️ Edit Profile
      </button>
    </div>

    <!-- Flash messages -->
    <% if (flashMsg != null && !flashMsg.isEmpty()) { %>
    <div class="alert alert-success">✅ <%= flashMsg %></div>
    <% } %>
    <% if (flashErr != null && !flashErr.isEmpty()) { %>
    <div class="alert alert-danger">⚠️ <%= flashErr %></div>
    <% } %>

    <!-- ── VIEW MODE ── -->
    <div id="viewMode">

      <div class="info-card">
        <div class="ic-head">
          <span class="ic-head-icon">👤</span>
          <span class="ic-head-title">Personal Information</span>
        </div>
        <div class="info-grid">
          <div class="info-row">
            <span class="ir-label">First Name</span>
            <span class="ir-value"><%= dbFirst.isEmpty() ? "" : dbFirst %></span>
          </div>
          <div class="info-row">
            <span class="ir-label">Last Name</span>
            <span class="ir-value"><%= dbLast.isEmpty() ? "" : dbLast %></span>
          </div>
          <div class="info-row">
            <span class="ir-label">Phone Number</span>
            <span class="ir-value <%= dbPhone.isEmpty() ? "empty" : "" %>">
              <%= dbPhone.isEmpty() ? "Not set" : dbPhone %>
            </span>
          </div>
          <div class="info-row">
            <span class="ir-label">Gender</span>
            <span class="ir-value <%= dbGender.isEmpty() ? "empty" : "" %>">
              <%= dbGender.isEmpty() ? "Not set" : dbGender %>
            </span>
          </div>
          <div class="info-row full">
            <span class="ir-label">Email Address</span>
            <span class="ir-value <%= dbEmail.isEmpty() ? "empty" : "" %>">
              <%= dbEmail.isEmpty() ? "Not set" : dbEmail %>
            </span>
          </div>
          <div class="info-row full">
            <span class="ir-label">Vehicle Number</span>
            <span class="ir-value <%= dbVehicle.isEmpty() ? "empty" : "" %>">
              <%= dbVehicle.isEmpty() ? "Not set" : dbVehicle %>
            </span>
          </div>
          <div class="info-row full">
            <span class="ir-label">Username</span>
            <span class="ir-value">@<%= dbUsername %></span>
          </div>
        </div>
      </div>

  

    </div>
    <!-- END VIEW MODE -->

    <!-- ── EDIT MODE ── -->
    <div id="editMode" style="display:none">

      <div class="change-banner" id="changeBanner">
        ✏️ You have unsaved changes. Click Save to apply them.
      </div>

      <form action="<%= request.getContextPath() %>/UpdateDeliveryProfileServlet" method="post" id="profileForm">
        <input type="hidden" name="staffId" value="<%= staffId %>">
        <input type="hidden" name="changePw" id="changePwFlag" value="0">

        <!-- Personal Info -->
        <div class="form-card visible">
          <div class="fc-head">
            <span class="fc-head-icon">👤</span>
            <span class="fc-head-title">Personal Information</span>
            <span class="fc-head-badge">✏️ Editing</span>
          </div>
          <div class="form-grid">
            <div class="fg">
              <label>First Name *</label>
              <input type="text" name="firstName" id="inp_firstName"
                     value="<%= dbFirst %>" required oninput="markChanged(this)">
            </div>
            <div class="fg">
              <label>Last Name *</label>
              <input type="text" name="lastName" id="inp_lastName"
                     value="<%= dbLast %>" required oninput="markChanged(this)">
            </div>
            <div class="fg">
              <label>Phone Number *</label>
              <input type="tel" name="phone" id="inp_phone"
                     value="<%= dbPhone %>" required oninput="markChanged(this)">
            </div>
            <div class="fg">
              <label>Gender</label>
              <select name="gender" id="inp_gender" onchange="markChanged(this)">
                <option value="Male"   <%= "Male".equals(dbGender)   ? "selected":"" %>>Male</option>
                <option value="Female" <%= "Female".equals(dbGender) ? "selected":"" %>>Female</option>
                <option value="Other"  <%= "Other".equals(dbGender)  ? "selected":"" %>>Other</option>
              </select>
            </div>
            <div class="fg full">
              <label>Email Address *</label>
              <input type="email" name="email" id="inp_email"
                     value="<%= dbEmail %>" required oninput="markChanged(this)">
            </div>
            <div class="fg full">
              <label>Vehicle Number <span style="font-weight:400;text-transform:none">(optional)</span></label>
              <input type="text" name="vehicleNumber" id="inp_vehicleNumber"
                     value="<%= dbVehicle %>" placeholder="KA01AB1234" oninput="markChanged(this)">
            </div>
            <div class="fg full">
              <label>Username</label>
              <input type="text" value="@<%= dbUsername %>" readonly>
              <span class="fg-note">Username cannot be changed. Contact admin if needed.</span>
            </div>
          </div>
        </div>

        

        <!-- Buttons -->
        <div class="btn-row">
          <button type="button" class="btn-save" onclick="saveProfile()">
            💾 Save Changes
          </button>
          <button type="button" class="btn-cancel" onclick="cancelEdit()">
            ✕ Cancel
          </button>
        </div>

      </form>
    </div>
    <!-- END EDIT MODE -->

  </div>
</div>

<script>
var editOpen = false;
var pwOpen   = false;
var hasChanges = false;

// Called with openPw=true from "Change Password" button in view mode
function toggleEdit(openPw) {
  editOpen = true;
  document.getElementById('viewMode').style.display = 'none';
  document.getElementById('editMode').style.display = 'block';
  var btn = document.getElementById('editToggleBtn');
  btn.textContent = '✕ Cancel Editing';
  btn.classList.add('active');
  if (openPw) {
    togglePw();
    setTimeout(function(){
      document.getElementById('pwSection').scrollIntoView({behavior:'smooth',block:'center'});
    }, 100);
  }
}

function cancelEdit() {
  if (hasChanges) {
    if (!confirm('You have unsaved changes. Discard them?')) return;
  }
  editOpen = false;
  hasChanges = false;
  document.getElementById('viewMode').style.display = 'block';
  document.getElementById('editMode').style.display = 'none';
  var btn = document.getElementById('editToggleBtn');
  btn.textContent = '✏️ Edit Profile';
  btn.classList.remove('active');
  document.getElementById('changeBanner').classList.remove('visible');
  // Reset pw section
  if (pwOpen) togglePw();
  document.getElementById('pwErr').style.display = 'none';
}

function markChanged(el) {
  hasChanges = true;
  document.getElementById('changeBanner').classList.add('visible');
  el.classList.add('changed');
}

function saveProfile() {
  var errDiv = document.getElementById('pwErr');
  errDiv.textContent = '';
  errDiv.style.display = 'none';

  
  document.getElementById('profileForm').submit();
}

// Auto-open edit mode if there was an error on redirect back
<% if (flashErr != null && !flashErr.isEmpty()) { %>
window.addEventListener('DOMContentLoaded', function(){ toggleEdit(); });
<% } %>
</script>
</body>
</html>