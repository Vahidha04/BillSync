<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%
    // ── Redirect logged-in users ──────────────────────────────────────
    if (session.getAttribute("userId") != null) {
        response.sendRedirect("homepage_admin.jsp"); return;
    }

    String flashErr = request.getParameter("error");
    String flashMsg = request.getParameter("msg");

    String rejectionReason = null;
    String appStatus       = null;
    int    rejectionCount  = 0;
    String pFirstName = "", pLastName = "", pEmail  = "", pPhone = "",
           pUsername  = "", pGender   = "", pVehicle = "";

    // ── Resolve username: URL param → session fallback ────────────────
    String prefillUsername = request.getParameter("username");
    if (prefillUsername == null || prefillUsername.isEmpty()) {
        Object sessUn = session.getAttribute("dsRegUsername");
        if (sessUn != null) prefillUsername = sessUn.toString();
    }

    if (prefillUsername != null && !prefillUsername.isEmpty()) {
        session.setAttribute("dsRegUsername", prefillUsername);

        try (Connection conn = com.sibs.dao.DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT first_name, last_name, email, phone, username, gender, " +
                 "vehicle_number, rejection_reason, status, rejection_count " +
                 "FROM users WHERE username=? AND role='delivery_staff' LIMIT 1")) {
            ps.setString(1, prefillUsername);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                pFirstName      = rs.getString("first_name");
                pLastName       = rs.getString("last_name");
                pEmail          = rs.getString("email");
                pPhone          = rs.getString("phone");
                pUsername       = rs.getString("username");
                pGender         = rs.getString("gender");
                pVehicle        = rs.getString("vehicle_number") != null ? rs.getString("vehicle_number") : "";
                rejectionReason = rs.getString("rejection_reason");
                appStatus       = rs.getString("status");
                rejectionCount  = rs.getInt("rejection_count");
            }
        } catch (Exception ignored) {}
    }

    // null  = fresh applicant
    // INACTIVE = rejected 1-2 times, can resubmit
    // PENDING  = awaiting review, locked
    // ACTIVE / ONLINE = approved, locked
    // BLOCKED  = 3 strikes, permanently locked
    boolean canSubmit = appStatus == null || "INACTIVE".equals(appStatus);
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>BillSync — Delivery Staff Registration</title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@600;700&family=DM+Sans:wght@300;400;500;600&display=swap" rel="stylesheet">
<style>
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
:root {
  --bg: #f4f6f5; --surface: #ffffff; --border: #dde8e6;
  --primary: #0a7e74; --primary-dk: #085c55; --primary-lt: #e8f5f3;
  --accent: #f0c040;
  --text: #1a2e2c; --muted: #6b8f8b;
  --green: #27a96c; --red: #e05050;
  --blocked: #7b0000; --blocked-lt: #fdf0ee; --blocked-bd: #c0392b;
  --radius: 14px; --shadow: 0 4px 24px rgba(10,126,116,0.10);
}
body { font-family: 'DM Sans', sans-serif; background: var(--bg); color: var(--text); min-height: 100vh; }

/* ── Topbar ── */
.topbar {
  background: var(--primary); padding: 14px 32px;
  display: flex; align-items: center; gap: 10px;
  box-shadow: 0 2px 12px rgba(10,126,116,0.2);
  position: sticky; top: 0; z-index: 50;
}
.brand { font-family: 'Playfair Display', serif; font-size: 1.5rem; color: #fff; }
.brand span { color: var(--accent); }
.brand-sub { font-size: .78rem; color: rgba(255,255,255,0.6); margin-left: 4px; }

/* ── Page wrapper ── */
.page { max-width: 820px; margin: 0 auto; padding: 36px 20px 80px; }

/* ── Flash ── */
.flash { padding: .7rem 1rem; border-radius: 10px; margin-bottom: 18px; font-size: .84rem; display: flex; align-items: center; gap: .55rem; }
.flash-ok  { background: #d4edda; border: 1px solid #b8dfc5; color: #155724; }
.flash-err { background: #f8d7da; border: 1px solid #f1aeb5; color: #721c24; }

/* ── Status banners ── */
.status-banner {
  border-radius: var(--radius); padding: 18px 22px;
  margin-bottom: 24px; display: flex; gap: 14px; align-items: flex-start;
}
.sb-icon { font-size: 1.6rem; flex-shrink: 0; }
.sb-body h4 { font-family: 'Playfair Display', serif; font-size: 1rem; margin-bottom: 5px; }
.sb-body p  { font-size: .85rem; line-height: 1.6; }
.sb-reason  { border-radius: 8px; padding: 10px 14px; margin-top: 10px; font-size: .83rem; font-style: italic; }

/* Rejected */
.banner-rejected { background: #fdf0ee; border: 1.5px solid #e8b4ad; }
.banner-rejected .sb-body h4 { color: #8b2010; }
.banner-rejected .sb-body p  { color: #a03020; }
.banner-rejected .sb-reason  { background: #fff0ee; border: 1px solid #e8c4bc; color: #7a2010; }

/* Pending */
.banner-pending { background: #fff8e6; border: 1.5px solid #e8d4a0; }
.banner-pending .sb-body h4 { color: #7a5400; }
.banner-pending .sb-body p  { color: #8a6000; }

/* Approved */
.banner-approved { background: #e6f5ec; border: 1.5px solid #a8d5b8; }
.banner-approved .sb-body h4 { color: #155724; }
.banner-approved .sb-body p  { color: #155724; }

/* Blocked */
.banner-blocked { background: var(--blocked-lt); border: 2px solid var(--blocked-bd); }
.banner-blocked .sb-body h4 { color: var(--blocked); }
.banner-blocked .sb-body p  { color: #8b0000; }
.banner-blocked .sb-reason  { background: #fff0ee; border: 1px solid #e8c4bc; color: var(--blocked); }

/* ── Strike counter ── */
.strike-bar {
  display: flex; align-items: center; gap: 8px;
  margin-top: 12px; padding-top: 12px; border-top: 1px solid rgba(0,0,0,0.08);
}
.strike-dot {
  width: 28px; height: 28px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  font-size: .7rem; font-weight: 700; border: 2px solid;
}
.strike-dot.used    { background: #e05050; border-color: #c0392b; color: #fff; }
.strike-dot.empty   { background: #f0f0f0; border-color: #ccc; color: #aaa; }
.strike-dot.blocked { background: #7b0000; border-color: #4a0000; color: #fff; }
.strike-label { font-size: .78rem; font-weight: 600; }
.strike-label.warn  { color: #d4872a; }
.strike-label.block { color: #7b0000; }
.strike-label.safe  { color: var(--muted); }

/* ── Hero ── */
.reg-hero { margin-bottom: 28px; }
.reg-hero h1 { font-family: 'Playfair Display', serif; font-size: 2rem; font-weight: 700; line-height: 1.15; margin-bottom: 7px; }
.reg-hero h1 em { color: var(--primary); font-style: normal; }
.reg-hero p { color: var(--muted); font-size: .9rem; }

/* ── Tracker ── */
.tracker-card {
  background: var(--surface); border: 1.5px solid var(--border);
  border-radius: var(--radius); padding: 20px 28px;
  margin-bottom: 28px; box-shadow: var(--shadow);
}
.tracker-label { font-size: .68rem; font-weight: 700; text-transform: uppercase; letter-spacing: 2px; color: var(--muted); margin-bottom: 18px; }
.tracker-steps { display: flex; align-items: flex-start; position: relative; }
.tracker-line  { position: absolute; top: 15px; left: 15px; right: 15px; height: 2px; background: #dde8e6; z-index: 0; }
.tracker-line-fill { position: absolute; top: 0; left: 0; height: 100%; background: linear-gradient(90deg,var(--green),var(--primary)); transition: width 0.5s ease; border-radius: 2px; }
.t-step { flex: 1; display: flex; flex-direction: column; align-items: center; gap: 7px; position: relative; z-index: 1; }
.t-dot  { width: 30px; height: 30px; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-size: .72rem; font-weight: 700; color: #fff; background: #c8d8d6; transition: all 0.3s; border: 2px solid #fff; box-shadow: 0 0 0 2px #c8d8d6; }
.t-step.done   .t-dot { background: var(--green);   box-shadow: 0 0 0 2px var(--green); }
.t-step.active .t-dot { background: var(--primary);  box-shadow: 0 0 0 3px rgba(10,126,116,0.25); animation: tpulse 2s infinite; }
@keyframes tpulse { 0%,100%{box-shadow:0 0 0 3px rgba(10,126,116,0.25)} 50%{box-shadow:0 0 0 7px rgba(10,126,116,0.08)} }
.t-name { font-size: .66rem; font-weight: 600; color: var(--muted); text-align: center; line-height: 1.3; }
.t-step.done .t-name, .t-step.active .t-name { color: var(--text); }
.app-status-row { margin-top: 16px; padding-top: 14px; border-top: 1px solid var(--border); display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 8px; }
.app-status-pill { display: inline-flex; align-items: center; gap: 6px; padding: 5px 14px; border-radius: 50px; font-size: .75rem; font-weight: 700; }
.pill-new     { background: var(--primary-lt); color: var(--primary-dk); border: 1px solid var(--border); }
.pill-ready   { background: #d4edda; color: #155724; border: 1px solid #b8dfc5; }
.pill-blocked { background: var(--blocked-lt); color: var(--blocked); border: 1px solid var(--blocked-bd); }

/* ── Lookup bar ── */
.lookup-bar {
  background: var(--surface); border: 1.5px solid var(--border);
  border-radius: var(--radius); padding: 16px 20px;
  margin-bottom: 22px; box-shadow: var(--shadow);
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
}
.lookup-bar label { font-size: .8rem; font-weight: 600; color: var(--muted); white-space: nowrap; }
.lookup-bar input { flex: 1; min-width: 180px; border: 1.5px solid var(--border); border-radius: 9px;
  padding: 9px 13px; font-size: .88rem; font-family: 'DM Sans', sans-serif;
  outline: none; transition: border-color .2s; }
.lookup-bar input:focus { border-color: var(--primary); box-shadow: 0 0 0 3px rgba(10,126,116,0.1); }
.lookup-bar button { padding: 9px 18px; background: var(--primary); color: #fff; border: none;
  border-radius: 9px; font-family: 'DM Sans', sans-serif; font-size: .85rem; font-weight: 600;
  cursor: pointer; white-space: nowrap; transition: background .2s; }
.lookup-bar button:hover { background: var(--primary-dk); }
.lookup-hint { font-size: .72rem; color: var(--muted); margin-top: 6px; width: 100%; }

/* ── Form cards ── */
.form-card { background: var(--surface); border: 1.5px solid var(--border); border-radius: var(--radius); padding: 28px; margin-bottom: 18px; box-shadow: var(--shadow); }
.fc-head   { display: flex; align-items: center; gap: 10px; margin-bottom: 20px; padding-bottom: 14px; border-bottom: 1px solid var(--border); }
.fc-num    { width: 28px; height: 28px; border-radius: 50%; background: var(--primary); color: #fff; display: flex; align-items: center; justify-content: center; font-size: .78rem; font-weight: 700; flex-shrink: 0; }
.fc-title  { font-family: 'Playfair Display', serif; font-size: 1rem; font-weight: 600; }
.form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
@media(max-width:580px) { .form-grid { grid-template-columns: 1fr; } }
.fg      { display: flex; flex-direction: column; gap: 5px; }
.fg.full { grid-column: 1/-1; }
.fg label { font-size: .73rem; font-weight: 600; text-transform: uppercase; letter-spacing: .07em; color: var(--muted); }
.fg label .req { color: var(--red); }
.fg input, .fg select {
  border: 1.5px solid var(--border); border-radius: 9px;
  padding: 10px 13px; font-family: 'DM Sans', sans-serif;
  font-size: .88rem; color: var(--text); background: var(--bg);
  outline: none; transition: border-color .2s, box-shadow .2s;
}
.fg input:focus, .fg select:focus { border-color: var(--primary); background: #fff; box-shadow: 0 0 0 3px rgba(10,126,116,0.1); }
.fg input.err { border-color: var(--red); }
.err-msg { font-size: .7rem; color: var(--red); font-weight: 500; display: none; }
.err-msg.show { display: block; }

/* ── KYC upload zones ── */
.kyc-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
@media(max-width:620px) { .kyc-grid { grid-template-columns: 1fr 1fr; } }
@media(max-width:400px) { .kyc-grid { grid-template-columns: 1fr; } }
.kyc-group-label { grid-column: 1 / -1; font-size: .72rem; font-weight: 700; text-transform: uppercase;
  letter-spacing: .08em; color: var(--muted); margin-top: 8px; padding-bottom: 6px; border-bottom: 1px dashed var(--border); }
.kyc-group-label:first-child { margin-top: 0; }
.kyc-zone { border: 2px dashed var(--border); border-radius: 12px; padding: 18px 12px; text-align: center; cursor: pointer; transition: all .2s; position: relative; background: var(--bg); }
.kyc-zone:hover   { border-color: var(--primary); background: var(--primary-lt); }
.kyc-zone.uploaded{ border-color: var(--green); background: #e6f5ec; border-style: solid; }
.kyc-zone input[type=file] { position: absolute; inset: 0; opacity: 0; cursor: pointer; width: 100%; height: 100%; }
.kyc-ico   { font-size: 1.6rem; margin-bottom: 6px; }
.kyc-ztitle{ font-size: .78rem; font-weight: 700; color: var(--text); margin-bottom: 3px; }
.kyc-zsub  { font-size: .66rem; color: var(--muted); }
.kyc-zfile { font-size: .68rem; color: var(--green); font-weight: 600; margin-top: 6px; word-break: break-all; }
.kyc-note  { font-size: .73rem; color: var(--muted); margin-top: 14px; }
.kyc-zone-profile { grid-column: 1 / -1; display: flex; align-items: center; gap: 18px; text-align: left; padding: 16px 20px; }
.kyc-zone-profile .kyc-ico  { font-size: 2.2rem; flex-shrink: 0; margin: 0; }
.kyc-zone-profile .kyc-text { flex: 1; }
.kyc-zone-profile .kyc-ztitle { font-size: .84rem; }
.kyc-zone-profile .kyc-zfile  { font-size: .73rem; }

/* ── Submit button ── */
.btn-submit { width: 100%; padding: 15px; background: var(--primary); color: #fff; border: none; border-radius: 11px;
  font-family: 'Playfair Display',serif; font-size: 1.05rem; font-weight: 600; cursor: pointer;
  transition: all .2s; margin-top: 6px; }
.btn-submit:hover:not(:disabled) { background: var(--primary-dk); transform: translateY(-1px); box-shadow: 0 6px 20px rgba(10,126,116,0.25); }
.btn-submit:disabled { cursor: not-allowed; transform: none; box-shadow: none; opacity: .7; }
.btn-submit.blocked-btn { background: var(--blocked); opacity: 1; }

.login-link { text-align: center; margin-top: 20px; font-size: .84rem; color: var(--muted); }
.login-link a { color: var(--primary); font-weight: 600; text-decoration: none; }

/* ── Disabled form overlay ── */
.form-disabled-overlay {
  position: relative;
}
.form-disabled-overlay::after {
  content: '';
  position: absolute;
  inset: 0;
  background: rgba(255,255,255,0.55);
  border-radius: var(--radius);
  pointer-events: none;
  z-index: 1;
}
</style>
</head>
<body>

<div class="topbar">
  <div class="brand">Bill<span>Sync</span></div>
  <span class="brand-sub">— Delivery Staff Portal</span>
</div>

<div class="page">

  <!-- Flash messages -->
  <% if (flashErr != null) { %><div class="flash flash-err">⚠️ <%= flashErr %></div><% } %>
  <% if (flashMsg != null) { %><div class="flash flash-ok">✅ <%= flashMsg %></div><% } %>

  <!-- ═══════════════════════════════════════════════════════════════ -->
  <!-- STATUS BANNERS                                                  -->
  <!-- ═══════════════════════════════════════════════════════════════ -->

  <!-- ── BLOCKED ── -->
  <% if ("BLOCKED".equals(appStatus)) { %>
  <div class="status-banner banner-blocked">
    <div class="sb-icon">🚫</div>
    <div class="sb-body">
      <h4>Account Permanently Blocked</h4>
      <p>Your account (<strong><%= pUsername %></strong>) has been blocked after
        <strong>3 failed application attempts</strong>. You can no longer submit or resubmit.
        Please contact BillSync support if you believe this is an error.</p>
      <% if (rejectionReason != null && !rejectionReason.isEmpty()) { %>
      <div class="sb-reason">📋 Final reason: <%= rejectionReason %></div>
      <% } %>
      <div class="strike-bar">
        <div class="strike-dot blocked">✕</div>
        <div class="strike-dot blocked">✕</div>
        <div class="strike-dot blocked">✕</div>
        <span class="strike-label block">3 / 3 — Permanently blocked</span>
      </div>
    </div>
  </div>
  <% } %>

  <!-- ── REJECTED (INACTIVE, can resubmit) ── -->
  <% if ("INACTIVE".equals(appStatus)) { %>
  <div class="status-banner banner-rejected">
    <div class="sb-icon">🚫</div>
    <div class="sb-body">
      <h4>Your application was rejected</h4>
      <p>Please review the reason below, correct your details, and resubmit.
        Your information has been pre-filled below.</p>
      <% if (rejectionReason != null && !rejectionReason.isEmpty()) { %>
      <div class="sb-reason">📋 Admin note: <%= rejectionReason %></div>
      <% } %>
      <%
        int remaining = 3 - rejectionCount;
      %>
      <div class="strike-bar">
        <% for (int i = 1; i <= 3; i++) { %>
          <div class="strike-dot <%= i <= rejectionCount ? "used" : "empty" %>">
            <%= i <= rejectionCount ? "✕" : i %>
          </div>
        <% } %>
        <% if (remaining == 1) { %>
          <span class="strike-label warn">⚠️ Final attempt — one more rejection will permanently block your account</span>
        <% } else { %>
          <span class="strike-label safe"><%= rejectionCount %> / 3 rejections · <%= remaining %> attempt(s) remaining</span>
        <% } %>
      </div>
    </div>
  </div>
  <% } %>

  <!-- ── PENDING ── -->
  <% if ("PENDING".equals(appStatus)) { %>
  <div class="status-banner banner-pending">
    <div class="sb-icon">⏳</div>
    <div class="sb-body">
      <h4>Application Under Review</h4>
      <p>Your application has been submitted and is awaiting admin review.
        You'll be notified by email once a decision is made.<br>
        <strong>Please do not resubmit</strong> unless you receive a rejection notice.</p>
    </div>
  </div>
  <% } %>

  <!-- ── APPROVED ── -->
  <% if ("ACTIVE".equals(appStatus) || "ONLINE".equals(appStatus)) { %>
  <div class="status-banner banner-approved">
    <div class="sb-icon">🎉</div>
    <div class="sb-body">
      <h4>Application Approved!</h4>
      <p>Your account is active.
        <a href="deliverylogin.jsp" style="color:#0a7e74;font-weight:700">Login here →</a></p>
    </div>
  </div>
  <% } %>

  <!-- ── Hero ── -->
  <div class="reg-hero">
    <h1>Deliver with <em>BillSync</em></h1>
    <p>Complete your profile below. Applications are reviewed within 24–48 hours.</p>
  </div>

  <!-- ── Username lookup bar ── -->
  <div class="lookup-bar">
    <label>🔍 Returning applicant?</label>
    <input type="text" id="lookupUsername"
           placeholder="Enter your username to restore your application"
           value="<%= pUsername %>">
    <button type="button" onclick="lookupUser()">Restore</button>
    <div class="lookup-hint">If you've applied before or received a rejection, type your username above to restore your details and see your status.</div>
  </div>

  <!-- ── Progress tracker ── -->
  <div class="tracker-card">
    <div class="tracker-label">📍 Application Progress</div>
    <div class="tracker-steps">
      <div class="tracker-line">
        <div class="tracker-line-fill" id="trackerFill" style="width:0%"></div>
      </div>
      <div class="t-step active" id="ts1"><div class="t-dot">1</div><div class="t-name">Personal<br>Details</div></div>
      <div class="t-step"        id="ts2"><div class="t-dot">2</div><div class="t-name">Account<br>Setup</div></div>
      <div class="t-step"        id="ts3"><div class="t-dot">3</div><div class="t-name">KYC<br>Docs</div></div>
      <div class="t-step"        id="ts4"><div class="t-dot">4</div><div class="t-name">Submitted</div></div>
      <div class="t-step"        id="ts5"><div class="t-dot">✓</div><div class="t-name">Admin<br>Review</div></div>
    </div>
    <div class="app-status-row">
      <div id="appStatusPill" class="app-status-pill pill-new">✏️ Fill in your details to begin</div>
      <div style="font-size:.72rem;color:var(--muted)" id="trackerHint">Complete all 3 sections to submit</div>
    </div>
  </div>

  <!-- ═══════════════════════════════════════════════════════════════ -->
  <!-- REGISTRATION FORM                                               -->
  <!-- ═══════════════════════════════════════════════════════════════ -->
  <form action="DeliveryStaffRegisterServlet" method="post"
        enctype="multipart/form-data" id="regForm" novalidate>

    <!-- Section 1: Personal information -->
    <div class="form-card <%= !canSubmit ? "form-disabled-overlay" : "" %>">
      <div class="fc-head">
        <div class="fc-num">1</div>
        <div class="fc-title">Personal Information</div>
      </div>
      <div class="form-grid">
        <div class="fg">
          <label>First Name <span class="req">*</span></label>
          <input type="text" name="firstName" id="firstName"
                 placeholder="Ravi" value="<%= pFirstName %>">
          <span class="err-msg" id="err-firstName">First name is required</span>
        </div>
        <div class="fg">
          <label>Last Name <span class="req">*</span></label>
          <input type="text" name="lastName" id="lastName"
                 placeholder="Kumar" value="<%= pLastName %>">
          <span class="err-msg" id="err-lastName">Last name is required</span>
        </div>
        <div class="fg">
          <label>Phone Number <span class="req">*</span></label>
          <input type="tel" name="phone" id="phone"
                 placeholder="+91 98765 43210" value="<%= pPhone %>">
          <span class="err-msg" id="err-phone">Enter a valid phone number</span>
        </div>
        <div class="fg">
          <label>Gender <span class="req">*</span></label>
          <select name="gender" id="gender">
            <option value="">— Select —</option>
            <option value="Male"   <%= "Male".equals(pGender)   ? "selected":"" %>>Male</option>
            <option value="Female" <%= "Female".equals(pGender) ? "selected":"" %>>Female</option>
            <option value="Other"  <%= "Other".equals(pGender)  ? "selected":"" %>>Other</option>
          </select>
          <span class="err-msg" id="err-gender">Please select your gender</span>
        </div>
        <div class="fg full">
          <label>Email Address <span class="req">*</span></label>
          <input type="email" name="email" id="email"
                 placeholder="you@example.com" value="<%= pEmail %>">
          <span class="err-msg" id="err-email">Enter a valid email</span>
        </div>
        <div class="fg full">
          <label>Vehicle Number
            <span style="font-weight:400;text-transform:none;font-size:.7rem;">(optional)</span>
          </label>
          <input type="text" name="vehicleNumber" id="vehicleNumber"
                 placeholder="KA01AB1234" value="<%= pVehicle %>">
        </div>
      </div>
    </div>

    <!-- Section 2: Account credentials -->
    <div class="form-card <%= !canSubmit ? "form-disabled-overlay" : "" %>">
      <div class="fc-head">
        <div class="fc-num">2</div>
        <div class="fc-title">Account Credentials</div>
      </div>
      <div class="form-grid">
        <div class="fg">
          <label>Username <span class="req">*</span></label>
          <input type="text" name="username" id="username"
                 placeholder="ravi_kumar99" value="<%= pUsername %>">
          <span class="err-msg" id="err-username">Username must be at least 4 characters</span>
        </div>
        <div class="fg">
          <label>Password <span class="req">*</span></label>
          <input type="password" name="password" id="password"
                 placeholder="Min 8 characters">
          <span class="err-msg" id="err-password">Password must be at least 8 characters</span>
        </div>
      </div>
    </div>

    <!-- Section 3: KYC documents -->
    <div class="form-card <%= !canSubmit ? "form-disabled-overlay" : "" %>">
      <div class="fc-head">
        <div class="fc-num">3</div>
        <div class="fc-title">KYC Documents &amp; Profile Photo</div>
      </div>
      <div class="kyc-grid">

        <div class="kyc-group-label">🪪 Aadhar Card</div>
        <div class="kyc-zone" id="zone-aadharFront">
          <input type="file" name="aadharFront" id="file-aadharFront"
                 accept=".pdf,.jpg,.jpeg,.png"
                 onchange="handleFile('aadharFront',this)">
          <div class="kyc-ico">🪪</div>
          <div class="kyc-ztitle">Aadhar — Front</div>
          <div class="kyc-zsub">PDF / JPG / PNG · Max 5 MB</div>
          <div class="kyc-zfile" id="fn-aadharFront"></div>
        </div>
        <div class="kyc-zone" id="zone-aadharBack">
          <input type="file" name="aadharBack" id="file-aadharBack"
                 accept=".pdf,.jpg,.jpeg,.png"
                 onchange="handleFile('aadharBack',this)">
          <div class="kyc-ico">🪪</div>
          <div class="kyc-ztitle">Aadhar — Back</div>
          <div class="kyc-zsub">PDF / JPG / PNG · Max 5 MB</div>
          <div class="kyc-zfile" id="fn-aadharBack"></div>
        </div>

        <div style="display:contents"></div>

        <div class="kyc-group-label">💳 PAN Card</div>
        <div class="kyc-zone" id="zone-panFront">
          <input type="file" name="panFront" id="file-panFront"
                 accept=".pdf,.jpg,.jpeg,.png"
                 onchange="handleFile('panFront',this)">
          <div class="kyc-ico">💳</div>
          <div class="kyc-ztitle">PAN — Front</div>
          <div class="kyc-zsub">PDF / JPG / PNG · Max 5 MB</div>
          <div class="kyc-zfile" id="fn-panFront"></div>
        </div>
        <div class="kyc-zone" id="zone-panBack">
          <input type="file" name="panBack" id="file-panBack"
                 accept=".pdf,.jpg,.jpeg,.png"
                 onchange="handleFile('panBack',this)">
          <div class="kyc-ico">💳</div>
          <div class="kyc-ztitle">PAN — Back</div>
          <div class="kyc-zsub">PDF / JPG / PNG · Max 5 MB</div>
          <div class="kyc-zfile" id="fn-panBack"></div>
        </div>

        <div class="kyc-group-label">🚗 Driving Licence</div>
        <div class="kyc-zone" id="zone-dlDoc">
          <input type="file" name="dlDoc" id="file-dlDoc"
                 accept=".pdf,.jpg,.jpeg,.png"
                 onchange="handleFile('dlDoc',this)">
          <div class="kyc-ico">🚗</div>
          <div class="kyc-ztitle">Driving Licence</div>
          <div class="kyc-zsub">PDF / JPG / PNG · Max 5 MB</div>
          <div class="kyc-zfile" id="fn-dlDoc"></div>
        </div>

        <div class="kyc-group-label">📸 Profile Photo</div>
        <div class="kyc-zone kyc-zone-profile" id="zone-profilePhoto">
          <input type="file" name="profilePhoto" id="file-profilePhoto"
                 accept=".jpg,.jpeg,.png"
                 onchange="handleFile('profilePhoto',this)">
          <div class="kyc-ico">📸</div>
          <div class="kyc-text">
            <div class="kyc-ztitle">Profile Photo</div>
            <div class="kyc-zsub">Clear face photo · JPG / PNG · Max 5 MB</div>
            <div class="kyc-zfile" id="fn-profilePhoto"></div>
          </div>
        </div>

      </div>
      <div class="kyc-note">⚠️ All documents are mandatory. Files are stored securely and used only for identity verification.</div>
    </div>

    <!-- Submit button -->
    <button type="button" class="btn-submit" id="submitBtn"
            onclick="submitForm()">Submit Application →</button>

  </form>

  <div class="login-link">Already approved? <a href="login.jsp">Sign in here</a></div>
</div>

<script>
const REQUIRED_KYC = ['aadharFront','aadharBack','panFront','panBack','dlDoc','profilePhoto'];
const appStatus  = '<%= appStatus  != null ? appStatus  : "" %>';
const canSubmit  = <%= canSubmit %>;
const rejCount   = <%= rejectionCount %>;

// ── Lock form on load when status prevents submission ─────────────
window.addEventListener('DOMContentLoaded', function() {
  const btn = document.getElementById('submitBtn');

  if (!canSubmit) {
    btn.disabled = true;

    if (appStatus === 'BLOCKED') {
      btn.textContent = '🚫 Account Blocked — Contact Support';
      btn.classList.add('blocked-btn');
    } else if (appStatus === 'PENDING') {
      btn.textContent = '⏳ Awaiting Admin Review — Cannot Resubmit';
    } else {
      btn.textContent = '✅ Already Approved — Login to Continue';
    }

    document.querySelectorAll('#regForm input, #regForm select, #regForm textarea')
      .forEach(function(el) { el.setAttribute('disabled', true); });
  }

  // Update tracker immediately if data is pre-filled
  updateTracker();
});

// ── Username lookup ───────────────────────────────────────────────
function lookupUser() {
  var un = document.getElementById('lookupUsername').value.trim();
  if (!un) { alert('Please enter your username.'); return; }
  window.location.href = 'deliveryStaffRegister.jsp?username=' + encodeURIComponent(un);
}
document.getElementById('lookupUsername').addEventListener('keydown', function(e) {
  if (e.key === 'Enter') lookupUser();
});

// ── Progress tracker ──────────────────────────────────────────────
function updateTracker() {
  if (!canSubmit) {
    // Show blocked/pending/approved state in pill
    const pill = document.getElementById('appStatusPill');
    const hint = document.getElementById('trackerHint');
    if (appStatus === 'BLOCKED') {
      pill.className = 'app-status-pill pill-blocked';
      pill.textContent = '🚫 Account permanently blocked';
      hint.textContent = 'Contact support for assistance';
    } else if (appStatus === 'PENDING') {
      pill.className = 'app-status-pill pill-new';
      pill.textContent = '⏳ Under admin review';
      hint.textContent = 'You will be notified by email';
    } else {
      pill.className = 'app-status-pill pill-ready';
      pill.textContent = '✅ Approved — login to continue';
      hint.textContent = '';
    }
    return;
  }

  const fn  = document.getElementById('firstName').value.trim();
  const ln  = document.getElementById('lastName').value.trim();
  const ph  = document.getElementById('phone').value.trim();
  const gen = document.getElementById('gender').value;
  const em  = document.getElementById('email').value.trim();
  const un  = document.getElementById('username').value.trim();
  const pw  = document.getElementById('password').value;
  const kycDone = REQUIRED_KYC.every(k => !!document.getElementById('fn-' + k).textContent.trim());

  const s1 = fn && ln && ph && gen && /\S+@\S+\.\S+/.test(em);
  const s2 = un.length >= 4 && pw.length >= 8;
  const s3 = kycDone;

  const steps = [1,2,3,4,5].map(i => document.getElementById('ts' + i));
  steps.forEach(s => s.classList.remove('done', 'active'));

  let fillPct = 0, activeIdx = 0;
  if      (!s1) { activeIdx = 0; fillPct = 0; }
  else if (!s2) { steps[0].classList.add('done'); activeIdx = 1; fillPct = 25; }
  else if (!s3) { steps[0].classList.add('done'); steps[1].classList.add('done'); activeIdx = 2; fillPct = 50; }
  else          { steps[0].classList.add('done'); steps[1].classList.add('done'); steps[2].classList.add('done'); activeIdx = 3; fillPct = 75; }
  steps[activeIdx].classList.add('active');
  document.getElementById('trackerFill').style.width = fillPct + '%';

  const pill = document.getElementById('appStatusPill');
  const hint = document.getElementById('trackerHint');
  const msgs = [
    ['✏️ Fill in personal details',     'Step 1 of 3 — Personal Info',        'pill-new'],
    ['🔐 Set your account credentials', 'Step 2 of 3 — Account Setup',         'pill-new'],
    ['📄 Upload all KYC documents',     'Step 3 of 3 — KYC Docs & Photo',      'pill-new'],
    ['✅ Ready to submit!',              'Click Submit to send for admin review','pill-ready'],
  ];
  const [p, h, cls] = msgs[Math.min(activeIdx, 3)];
  pill.className = 'app-status-pill ' + cls;
  pill.textContent = p;
  hint.textContent = h;
}

['firstName','lastName','phone','gender','email','username','password']
  .forEach(id => {
    const el = document.getElementById(id);
    if (el) el.addEventListener('input', updateTracker);
  });

// ── KYC file handler ──────────────────────────────────────────────
function handleFile(key, input) {
  if (!input.files.length) return;
  document.getElementById('fn-' + key).textContent = '✓ ' + input.files[0].name;
  document.getElementById('zone-' + key).classList.add('uploaded');
  updateTracker();
}

// ── Client-side validation ────────────────────────────────────────
function showErr(id, show) {
  const el = document.getElementById(id);
  if (el) el.classList.toggle('err', show);
  const em = document.getElementById('err-' + id);
  if (em) em.classList.toggle('show', show);
}

function validate() {
  let ok = true;
  const checks = [
    ['firstName', v => v.length > 0],
    ['lastName',  v => v.length > 0],
    ['phone',     v => /^[0-9+\s\-(). ]{7,15}$/.test(v)],
    ['gender',    v => v.length > 0],
    ['email',     v => /\S+@\S+\.\S+/.test(v)],
    ['username',  v => v.length >= 4],
    ['password',  v => v.length >= 8],
  ];
  checks.forEach(([id, fn]) => {
    const val = document.getElementById(id).value.trim();
    const err = !fn(val);
    showErr(id, err);
    if (err) ok = false;
  });

  const missing = REQUIRED_KYC.filter(k =>
    !document.getElementById('fn-' + k).textContent.trim());
  if (missing.length > 0) {
    const labels = {
      aadharFront:'Aadhar Front', aadharBack:'Aadhar Back',
      panFront:'PAN Front',       panBack:'PAN Back',
      dlDoc:'Driving Licence',    profilePhoto:'Profile Photo'
    };
    alert('Please upload:\n• ' + missing.map(k => labels[k]).join('\n• '));
    ok = false;
  }
  return ok;
}

function submitForm() {
  if (!canSubmit) return;
  if (validate()) document.getElementById('regForm').submit();
}
</script>
</body>
</html>
