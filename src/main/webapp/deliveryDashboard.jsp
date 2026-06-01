<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="com.sibs.model.DeliveryAssignment, com.sibs.dao.WalletDAO, com.sibs.dao.DBConnection, java.util.List, java.math.BigDecimal, java.math.RoundingMode, java.sql.*" %>
<%
    Integer staffId   = (Integer) session.getAttribute("deliveryStaffId");
    String  staffName = (String)  session.getAttribute("deliveryStaffName");
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    List<DeliveryAssignment> assignments = (List<DeliveryAssignment>) request.getAttribute("assignments");
    if (assignments == null) assignments = new java.util.ArrayList<>();

    String msg = request.getParameter("msg");
    String err = request.getParameter("err");
    String hrsParam = request.getParameter("hrs");

    java.util.List<DeliveryAssignment> active    = new java.util.ArrayList<>();
    java.util.List<DeliveryAssignment> completed = new java.util.ArrayList<>();
    for (DeliveryAssignment a : assignments) {
        if ("DELIVERED".equals(a.getDeliveryStatus())
                || "FAILED_ATTEMPT".equals(a.getDeliveryStatus())
                || "CANCELLED".equals(a.getDeliveryStatus()))
            completed.add(a);
        else
            active.add(a);
    }

    java.math.BigDecimal deliveryEarnings = (java.math.BigDecimal) request.getAttribute("deliveryEarnings");
    if (deliveryEarnings == null) deliveryEarnings = java.math.BigDecimal.ZERO;

    java.math.BigDecimal walletBalance = (java.math.BigDecimal) request.getAttribute("walletBalance");
    if (walletBalance == null) {
        try { walletBalance = new WalletDAO().getWalletBalance(staffId); }
        catch(Exception e) { walletBalance = java.math.BigDecimal.ZERO; }
    }
    java.math.BigDecimal todayHours = (java.math.BigDecimal) request.getAttribute("todayHours");
    if (todayHours == null) {
        try { todayHours = new WalletDAO().getTodayHours(staffId); }
        catch(Exception e) { todayHours = java.math.BigDecimal.ZERO; }
    }

    boolean walletNegative = walletBalance.compareTo(java.math.BigDecimal.ZERO) < 0;
    Boolean walletLowAttr = (Boolean) request.getAttribute("walletLow");
    if (walletLowAttr != null && walletLowAttr) walletNegative = true;

    String staffStatus = "OFFLINE";
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement("SELECT status FROM users WHERE id=?")) {
        ps.setInt(1, staffId);
        ResultSet rs = ps.executeQuery();
        if (rs.next()) {
            staffStatus = rs.getString("status");
            if (staffStatus == null) staffStatus = "OFFLINE";
        }
    } catch(Exception e) { e.printStackTrace(); }

    if (walletNegative) staffStatus = "OFFLINE";

    boolean isOnline  = "ONLINE".equals(staffStatus);
    boolean isOnBreak = "BREAK".equals(staffStatus);
    boolean isOffline = !isOnline && !isOnBreak;

    boolean hasActiveDeliveries = !active.isEmpty();

    boolean hasActiveSlot = false;
    try {
        hasActiveSlot = new com.sibs.dao.SlotDAO().hasActiveSlotBooking(staffId);
    } catch(Exception e) { e.printStackTrace(); }

    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";
    String firstName   = (staffName != null) ? staffName.split(" ")[0] : "Partner";

    String cancelNotifMsg = null;
    int cancelNotifId = 0;
    try (Connection _nc = DBConnection.getConnection();
         PreparedStatement _np = _nc.prepareStatement(
             "SELECT id, message FROM staff_notifications " +
             "WHERE staff_id = ? AND is_read = 0 " +
             "AND created_at >= NOW() - INTERVAL 2 HOUR " +
             "ORDER BY created_at DESC LIMIT 1")) {
        _np.setInt(1, staffId);
        ResultSet _nr = _np.executeQuery();
        if (_nr.next()) {
            cancelNotifId  = _nr.getInt("id");
            cancelNotifMsg = _nr.getString("message");
        }
    } catch (Exception _ex) { /* table may not exist yet */ }

    if (cancelNotifMsg != null && cancelNotifMsg.contains("wallet is negative")) {
        cancelNotifMsg = null;
    }

    // FIX 1: Import RoundingMode at top (done above). Pre-compute the negative balance string here.
    String negBalanceStr = walletNegative
        ? walletBalance.abs().setScale(2, RoundingMode.CEILING).toPlainString()
        : "0.00";
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Delivery Dashboard</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;
  --text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;--blue:#185fa5;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100;box-shadow:2px 0 16px rgba(10,126,116,0.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.online-dot{display:inline-block;width:8px;height:8px;border-radius:50%;margin-right:4px;}
.dot-online{background:#27a96c;box-shadow:0 0 5px #27a96c;}
.dot-break{background:#d4872a;box-shadow:0 0 5px #d4872a;}
.dot-offline{background:#aaa;}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a:hover{color:#fff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1)}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,0.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-right{display:flex;align-items:center;gap:.75rem}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.delivery-chip{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--primary);border-radius:20px;font-size:.72rem;font-weight:600;color:var(--primary)}
.content{padding:1.75rem;flex:1}
.welcome{background:linear-gradient(135deg,var(--primary),var(--primary-dk));border-radius:16px;
  padding:1.6rem 1.8rem;display:flex;align-items:center;justify-content:space-between;
  margin-bottom:1.4rem;position:relative;overflow:hidden}
.welcome::before{content:'';position:absolute;top:-30px;right:-30px;width:180px;height:180px;
  border-radius:50%;background:rgba(240,192,64,0.12)}
.wt h2{font-family:'Playfair Display',serif;font-size:1.5rem;color:#fff;margin-bottom:.25rem}
.wt h2 em{font-style:normal;color:var(--accent)}
.wt p{color:rgba(255,255,255,0.65);font-size:.84rem}
.we{font-size:3rem;position:relative;z-index:1}
.punch-card{background:var(--surface);border:1px solid var(--border);border-radius:14px;
  padding:1.1rem 1.4rem;margin-bottom:1.4rem}
.punch-status-row{display:flex;align-items:center;gap:1rem;flex-wrap:wrap;margin-bottom:1rem;
  padding-bottom:1rem;border-bottom:1px solid var(--border)}
.punch-indicator{display:flex;align-items:center;gap:.5rem;font-size:.9rem;font-weight:600}
.punch-indicator .dot{width:10px;height:10px;border-radius:50%}
.dot-on{background:#27a96c;box-shadow:0 0 6px #27a96c}
.dot-brk{background:#d4872a;box-shadow:0 0 6px #d4872a}
.dot-off{background:#aaa}
.punch-hours{font-size:.82rem;color:var(--muted);margin-left:auto}
.punch-actions{display:flex;align-items:center;gap:.6rem;flex-wrap:wrap}
.punch-actions form{margin:0}
.btn-punch{padding:.62rem 1.15rem;border-radius:10px;font-size:.85rem;font-weight:700;
  cursor:pointer;border:none;font-family:'DM Sans',sans-serif;transition:all .18s;
  white-space:nowrap;display:inline-flex;align-items:center;gap:.35rem}
.btn-online{background:#27a96c;color:#fff}
.btn-online:hover{background:#1e7f51}
.btn-online:disabled{background:#aaa;cursor:not-allowed;opacity:.7}
.btn-offline-btn{background:#e05050;color:#fff}
.btn-offline-btn:hover{background:#b03030}
.btn-break{background:#d4872a;color:#fff}
.btn-break:hover{background:#b06a20}
.btn-break:disabled{opacity:.5;cursor:not-allowed}
.btn-resume{background:#27a96c;color:#fff}
.btn-resume:hover{background:#1e7f51}
.punch-divider{width:1px;height:28px;background:var(--border);flex-shrink:0}
.earnings-card{background:linear-gradient(135deg,#1a7a48,#0f5733);border-radius:14px;
  padding:1.4rem 1.6rem;margin-bottom:1.4rem;cursor:pointer;
  transition:transform .2s,box-shadow .2s;text-decoration:none;display:block;
  box-shadow:0 4px 20px rgba(39,169,108,0.25)}
.earnings-card:hover{transform:translateY(-3px);box-shadow:0 8px 32px rgba(39,169,108,0.35)}
.ec-top{display:flex;align-items:center;justify-content:space-between;margin-bottom:.9rem}
.ec-label{font-size:.75rem;text-transform:uppercase;letter-spacing:.08em;color:rgba(255,255,255,0.6);font-weight:700}
.ec-badge{font-size:.72rem;background:rgba(255,255,255,0.15);color:#fff;padding:.25rem .7rem;border-radius:20px}
.ec-amount{font-family:'Playfair Display',serif;font-size:2.4rem;font-weight:700;color:#fff;margin-bottom:.3rem}
.ec-sub{font-size:.8rem;color:rgba(255,255,255,0.6)}
.ec-arrow{font-size:.82rem;color:rgba(255,255,255,0.5);margin-top:.8rem;display:flex;align-items:center;gap:.3rem}
.st{font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--text);margin-bottom:.9rem;
  display:flex;align-items:center;gap:.55rem}
.st::after{content:'';flex:1;height:1px;background:var(--border)}
.alert{padding:.85rem 1.1rem;border-radius:10px;font-size:.88rem;margin-bottom:1.2rem}
.alert-success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}
.alert-warning{background:#fff8e0;border:1px solid #f0d080;color:#7a5c00}
.d-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:1rem;margin-bottom:1.5rem}
.d-card{background:var(--surface);border:1.5px solid var(--border);border-radius:13px;padding:1.2rem;
  text-decoration:none;color:inherit;display:block;
  transition:transform .2s,border-color .2s,box-shadow .2s;box-shadow:0 2px 8px rgba(10,126,116,0.06)}
.d-card:hover{transform:translateY(-3px);border-color:var(--primary);box-shadow:0 6px 24px rgba(10,126,116,0.13)}
.d-card-header{display:flex;justify-content:space-between;align-items:flex-start;margin-bottom:.75rem}
.order-num{font-weight:700;font-size:.95rem;color:var(--primary);font-family:'Playfair Display',serif}
.badge{display:inline-block;padding:.22rem .7rem;border-radius:20px;font-size:.72rem;font-weight:600}
.b-assigned{background:#e0f0ff;color:#0c4080}
.b-picked{background:#fff8e0;color:#7a5c00}
.b-out{background:var(--primary-lt);color:var(--primary)}
.cust-name{font-size:.9rem;font-weight:600;color:var(--text);margin-bottom:.3rem}
.addr-text{font-size:.82rem;color:var(--muted);line-height:1.5;margin-bottom:.75rem}
.d-footer{display:flex;justify-content:space-between;align-items:center;
  padding-top:.75rem;border-top:1px solid var(--border)}
.d-amount{font-weight:700;font-size:.95rem}
.d-amount.cod{color:var(--orange)}
.d-amount.paid{color:var(--green)}
.pay-tag{font-size:.75rem;padding:.22rem .65rem;border-radius:6px;font-weight:600}
.pt-cod{background:#fff8e0;color:#7a5c00}
.pt-paid{background:#e6f5ec;color:#155a30}
.empty{text-align:center;padding:2rem 1rem;color:var(--muted);
  background:var(--surface);border:1px solid var(--border);border-radius:13px;margin-bottom:1rem}
.wallet-card{background:var(--surface);border:1px solid var(--border);border-radius:13px;
  padding:1.3rem;box-shadow:0 2px 12px rgba(10,126,116,0.08);margin-bottom:1.4rem;transition:border-color .3s,background .3s}
.wallet-card.wallet-negative{
  background:#fdf0ee;border:1.5px solid #e8b4ad;
  box-shadow:0 2px 18px rgba(224,80,80,0.15)}
.wallet-big{font-family:'Playfair Display',serif;font-size:1.8rem;font-weight:700;
  color:#7c3aed;margin:.3rem 0 .1rem;transition:color .3s}
.wallet-big.negative{color:#e05050}
.wallet-lbl{font-size:.72rem;color:var(--muted);text-transform:uppercase;letter-spacing:.05em}
.notif-bell{position:relative;cursor:pointer;padding:.3rem .6rem;border-radius:8px;
  background:var(--primary-lt);border:1px solid var(--border);transition:background .2s}
.notif-bell:hover{background:#d4eeeb}
.notif-bell svg{width:20px;height:20px;stroke:var(--primary);stroke-width:2;fill:none}
.notif-count{position:absolute;top:-5px;right:-5px;background:#e05050;color:#fff;
  font-size:.6rem;font-weight:800;border-radius:50%;width:17px;height:17px;
  display:flex;align-items:center;justify-content:center;border:2px solid var(--bg)}
.notif-dropdown{position:absolute;top:calc(100% + 8px);right:0;width:340px;
  background:var(--surface);border:1.5px solid var(--border);border-radius:14px;
  box-shadow:0 8px 32px rgba(10,126,116,.15);z-index:200;overflow:hidden;display:none}
.notif-dropdown.open{display:block}
.notif-hd{padding:.75rem 1rem;background:var(--primary-lt);border-bottom:1px solid var(--border);
  display:flex;align-items:center;justify-content:space-between}
.notif-hd-title{font-size:.82rem;font-weight:700;color:var(--primary)}
.notif-mark-all{font-size:.75rem;color:var(--primary);background:none;border:none;
  cursor:pointer;font-family:'DM Sans',sans-serif;font-weight:600}
.notif-mark-all:hover{text-decoration:underline}
.notif-list{max-height:360px;overflow-y:auto}
.notif-item{padding:.75rem 1rem;border-bottom:1px solid var(--border);
  display:flex;gap:.65rem;align-items:flex-start;transition:background .15s;cursor:pointer}
.notif-item:last-child{border-bottom:none}
.notif-item:hover{background:#f4f9f8}
.notif-item.unread{background:#f0faf8;border-left:3px solid var(--primary)}
.notif-item.unread:hover{background:#e4f4f0}
.notif-icon{width:34px;height:34px;border-radius:50%;flex-shrink:0;
  display:flex;align-items:center;justify-content:center;font-size:.95rem}
.ni-assign{background:#e0f0ff;color:#0c4080}
.ni-cancel{background:#fdf0ee;color:#8b2010}
.ni-refund{background:#fff8e0;color:#7a5c00}
.ni-wallet{background:#f5f3ff;color:#6d28d9}
.ni-default{background:var(--primary-lt);color:var(--primary)}
.notif-body{flex:1;min-width:0}
.notif-title{font-size:.83rem;font-weight:600;color:var(--text);margin-bottom:.15rem;
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.notif-msg{font-size:.77rem;color:var(--muted);line-height:1.4;
  display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.notif-time{font-size:.68rem;color:var(--muted);margin-top:.2rem;white-space:nowrap}
.notif-empty{padding:2rem 1rem;text-align:center;color:var(--muted);font-size:.84rem}
.notif-unread-dot{width:7px;height:7px;border-radius:50%;background:var(--primary);
  flex-shrink:0;margin-top:4px}
@keyframes blink-border{
  0%,100%{border-color:#e05050;box-shadow:0 0 0 2px rgba(224,80,80,0.18);}
  50%{border-color:#ff8a8a;box-shadow:0 0 0 5px rgba(224,80,80,0.10);}
}
@keyframes blink-icon{
  0%,100%{opacity:1;}
  50%{opacity:.35;}
}
@keyframes pulse-dot{0%,100%{opacity:1;transform:scale(1)}50%{opacity:.4;transform:scale(.7)}}
.wallet-low-banner{
  background:#fff0f0;
  border:2px solid #e05050;
  border-radius:14px;
  padding:1.2rem 1.4rem;
  margin-bottom:1.3rem;
  animation:blink-border 1.3s ease-in-out infinite;
  display:flex;align-items:center;justify-content:space-between;gap:1rem;flex-wrap:wrap}
.wlb-left{display:flex;align-items:center;gap:.9rem}
.wlb-icon{font-size:2rem;animation:blink-icon 1.3s ease-in-out infinite}
.wlb-title{font-weight:700;color:#8b2010;font-size:.96rem;margin-bottom:.2rem}
.wlb-sub{font-size:.8rem;color:#b03030}
.btn-topup-now{padding:.65rem 1.3rem;background:#e05050;color:#fff;border:none;
  border-radius:9px;font-size:.88rem;font-weight:700;cursor:pointer;
  font-family:'DM Sans',sans-serif;white-space:nowrap;
  animation:blink-icon 1.3s ease-in-out infinite}
.btn-topup-now:hover{background:#b03030;animation:none}
@media(max-width:720px){.d-grid{grid-template-columns:1fr}}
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
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= staffName != null ? staffName : "Delivery Staff" %></div>
      <div class="sb-role">
        <span class="online-dot <%= isOnline ? "dot-online" : (isOnBreak ? "dot-break" : "dot-offline") %>"></span>
        <%= isOnline ? "Online" : (isOnBreak ? "On Break" : "Offline") %>
        <% if (walletNegative) { %> · ⚠ Wallet Low<% } %>
      </div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a active" href="<%= request.getContextPath() %>/delivery">
      <span class="ni">📊</span>Dashboard
    </a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet">
      <span class="ni">💰</span>Wallet
    </a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance">
      <span class="ni">🕐</span>Attendance
    </a>
    <a class="nav-a" href="deliverySlot.jsp">
      <span class="ni">📅</span>My Slots
    </a>
       <a class="nav-a" href="deliveryHelpdesk.jsp">
      <span class="ni">🎧</span>Help Desk
    </a>

    <div class="nav-lbl" style="margin-top:.5rem">Today</div>
    <div class="nav-a" style="pointer-events:none;opacity:.75">
      <span class="ni">⏳</span>Active
      <span style="margin-left:auto;background:rgba(255,255,255,0.15);padding:.1rem .5rem;border-radius:20px;font-size:.72rem"><%= active.size() %></span>
    </div>
    <a class="nav-a" href="deliveryProfile.jsp"><span class="ni">👤</span>My Profile</a>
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
    <div class="tb-title">Bill<span>Sync</span> — Delivery Portal</div>
    <div class="tb-right">
  <div id="clk" class="tb-clock"></div>

  <!-- NOTIFICATION BELL -->
  <div style="position:relative" id="notifWrap">
    <button class="notif-bell" onclick="toggleNotif()" id="notifBell" aria-label="Notifications">
      <svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
        <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9"/>
        <path d="M13.73 21a2 2 0 0 1-3.46 0"/>
      </svg>
      <span class="notif-count" id="notifCount" style="display:none">0</span>
    </button>

    <div class="notif-dropdown" id="notifDropdown">
      <div class="notif-hd">
        <span class="notif-hd-title">🔔 Notifications</span>
        <button class="notif-mark-all" onclick="markAllRead()">Mark all read</button>
      </div>
      <div class="notif-list" id="notifList">
        <div class="notif-empty">Loading…</div>
      </div>
    </div>
  </div>
  <!-- END NOTIFICATIONS -->

  <div class="delivery-chip">🚚 DELIVERY STAFF</div>
</div>
  </div>

  <div class="content">

    <div class="welcome">
      <div class="wt">
        <h2>Hello, <em><%= firstName %></em>! 👋</h2>
        <p>Here are your delivery assignments. Tap any card to manage it.</p>
      </div>
      <div class="we">🚚</div>
    </div>

    <%-- Alert messages --%>
    <% if ("punchedIn".equals(msg)) { %><div class="alert alert-success">✅ You're now Online!</div><% }
    else if ("punchedOut".equals(msg)) { %><div class="alert alert-success">✅ Gone Offline! Hours logged: <%= hrsParam != null ? hrsParam : "0" %> hrs.</div><% }
    else if ("delivered".equals(msg) && !"1".equals(request.getParameter("walletLow"))) { %><div class="alert alert-success">✅ Order delivered! Payment recorded and wallet updated.</div><% }
    else if ("pickedUp".equals(msg)) { %><div class="alert alert-success">📦 Order picked up! Head out for delivery.</div><% }
    else if ("alreadyOnline".equals(msg)) { %><div class="alert alert-warning">⚠ You are already online.</div><% }
    else if ("onBreak".equals(msg)) { %><div class="alert alert-success">⏸ You are now on break.</div><% }
    else if ("resumed".equals(msg)) { %><div class="alert alert-success">▶ Welcome back! You are now online.</div><% }
    else if ("topUpSuccess".equals(msg)) { %>
      <div class="alert alert-success">💳 Wallet topped up successfully!
        <% if ("1".equals(request.getParameter("resumed"))) { %> You are back online.<% } %>
      </div>
    <% } %>

    <% if ("cannotBreak".equals(err)) { %><div class="alert alert-danger">⚠ Cannot take break while you have active deliveries! Complete them first.</div><% } %>
    <% if ("walletLow".equals(err)) { %><div class="alert alert-danger">🚫 Your wallet balance is negative. Please top up before going online.</div><% } %>
    <% if ("breakExceeded".equals(err)) { %><div class="alert alert-danger">⏰ You were automatically taken offline because your break exceeded 10 minutes.</div><% } %>
    <% if ("noActiveSlot".equals(err)) { %>
      <div class="alert alert-danger">
        📅 You don't have a slot booked for this time window.
        <a href="<%= request.getContextPath() %>/deliverySlot.jsp" style="color:#8b2010;font-weight:700">Book a slot →</a>
      </div>
    <% } %>
    <%-- FIX 2: Show slotEnded alert only once, inline here, not duplicated via JS at the bottom --%>
    <% if ("slotEnded".equals(err)) { %>
      <div class="alert alert-danger">⏰ Your slot has ended. You have been automatically taken offline and attendance has been recorded.</div>
    <% } %>
    <% if (err != null && !"cannotBreak".equals(err) && !"walletLow".equals(err)
                       && !"breakExceeded".equals(err) && !"noActiveSlot".equals(err)
                       && !"slotEnded".equals(err)) { %>
      <div class="alert alert-danger">⚠ <%= err %></div>
    <% } %>

    <%-- Wallet-low blinking banner --%>
    <% if (walletNegative) { %>
    <div class="wallet-low-banner">
      <div class="wlb-left">
        <div class="wlb-icon">🔴</div>
        <div>
          <div class="wlb-title">Wallet balance is negative — you are offline!</div>
          <div class="wlb-sub">
            Current balance: <strong>₹<%= walletBalance.toPlainString() %></strong> &nbsp;·&nbsp;
            Top up your wallet to go back online and accept deliveries.
          </div>
        </div>
      </div>
      <button class="btn-topup-now" onclick="openTopUp()">💳 Top Up Now</button>
    </div>
    <% } %>

    <%-- Cancellation notification banner --%>
    <% if (cancelNotifMsg != null) { %>
    <div style="background:#fff8e6;border:1.5px solid #d97706;border-radius:12px;
         padding:1rem 1.3rem;margin-bottom:1.2rem;
         display:flex;align-items:center;justify-content:space-between;gap:1rem;flex-wrap:wrap">
      <div style="display:flex;align-items:center;gap:.85rem">
        <div style="font-size:1.8rem">⚠️</div>
        <div>
          <div style="font-weight:700;color:#92400e;font-size:.92rem"><%= cancelNotifMsg %></div>
          <div style="font-size:.78rem;color:#78350f;margin-top:.2rem">You are free to accept new deliveries.</div>
        </div>
      </div>
      <form method="post" action="<%= request.getContextPath() %>/delivery" style="flex-shrink:0">
        <input type="hidden" name="action" value="dismissNotif">
        <input type="hidden" name="notifId" value="<%= cancelNotifId %>">
        <button type="submit"
          style="padding:.45rem .9rem;background:#fff;border:1.5px solid #d97706;
                 border-radius:7px;font-size:.8rem;font-weight:700;cursor:pointer;
                 color:#92400e;font-family:'DM Sans',sans-serif">
          ✓ Got it
        </button>
      </form>
    </div>
    <% } %>

    <%-- Status / Punch card --%>
    <div class="punch-card" style="<%= walletNegative ? "border-color:#e05050;background:#fff8f8;" : "" %>">

      <div class="punch-status-row">
        <div class="punch-indicator">
          <div class="dot <%= isOnline ? "dot-on" : (isOnBreak ? "dot-brk" : "dot-off") %>"></div>
          <span>
            <% if (isOnline)            { %>🟢 Online<% }
               else if (isOnBreak)      { %>⏸ On Break<% }
               else if (walletNegative) { %>🔴 Offline — Wallet Low<% }
               else                     { %>🔴 Offline<% } %>
          </span>
        </div>
        <% if (todayHours != null && todayHours.compareTo(java.math.BigDecimal.ZERO) > 0) { %>
        <div class="punch-hours">Today: <%= todayHours %> hrs worked</div>
        <% } %>

        <% if (isOnline || isOnBreak) { %>
        <div style="margin-left:auto;display:flex;gap:1rem;align-items:center">
          <div style="display:flex;flex-direction:column;align-items:center;gap:2px">
            <span style="font-size:11px;color:var(--muted);text-transform:uppercase;letter-spacing:.05em">Shift</span>
            <span id="timer-val" style="font-size:.88rem;font-weight:700;color:var(--primary);font-variant-numeric:tabular-nums">00:00:00</span>
          </div>
          <% if (isOnBreak) { %>
          <div style="width:1px;height:28px;background:var(--border)"></div>
          <div style="display:flex;flex-direction:column;align-items:center;gap:2px">
            <span style="font-size:11px;color:#854F0B;text-transform:uppercase;letter-spacing:.05em">Break</span>
            <span id="break-val" style="font-size:.88rem;font-weight:700;color:#d4872a;font-variant-numeric:tabular-nums">00:00:00</span>
          </div>
          <% } %>
        </div>
        <% } %>
      </div>

      <div class="punch-actions">
        <% if (walletNegative) { %>
          <button type="button" class="btn-punch btn-online" disabled title="Top up your wallet to go online">
            🔴 Go Online (Wallet Low)
          </button>
          <button type="button" class="btn-punch btn-break"
            style="background:#7c3aed;color:#fff;"
            onclick="openTopUp()">
            💳 Top Up to Go Online
          </button>

        <% } else if (isOffline) { %>
          <% if (!hasActiveSlot) { %>
            <button type="button" class="btn-punch btn-online" disabled
                    style="opacity:.5;cursor:not-allowed"
                    title="Book a slot for this time window to go online">
              🔴 No Slot — Can't Go Online
            </button>
            <a href="<%= request.getContextPath() %>/deliverySlot.jsp"
               class="btn-punch"
               style="background:#0a7e74;color:#fff;text-decoration:none">
              📅 Book a Slot
            </a>
          <% } else { %>
            <form method="post" action="<%= request.getContextPath() %>/delivery">
              <input type="hidden" name="action" value="punchIn">
              <button type="submit" class="btn-punch btn-online">🟢 Go Online</button>
            </form>
          <% } %>

        <% } else if (isOnline) { %>
          <form method="post" action="<%= request.getContextPath() %>/delivery">
            <input type="hidden" name="action" value="goOnBreak">
            <button type="submit" class="btn-punch btn-break"
                    <%= hasActiveDeliveries ? "disabled" : "" %>
                    onclick="return <%= hasActiveDeliveries ? "false" : "confirm('Take a break? You won\\'t receive new deliveries.')" %>">
              ⏸ Take a Break
            </button>
          </form>
          <div class="punch-divider"></div>
          <form method="post" action="<%= request.getContextPath() %>/delivery">
            <input type="hidden" name="action" value="punchOut">
            <button type="submit" class="btn-punch btn-offline-btn"
              onclick="return confirm('Go Offline? Your hours will be logged.')">
              🔴 Go Offline
            </button>
          </form>

        <% } else if (isOnBreak) { %>
          <form method="post" action="<%= request.getContextPath() %>/delivery">
            <input type="hidden" name="action" value="resumeFromBreak">
            <button type="submit" class="btn-punch btn-resume"
              onclick="return confirm('Resume and go back online?')">
              ▶ Resume Work
            </button>
          </form>
          <div class="punch-divider"></div>
          <form method="post" action="<%= request.getContextPath() %>/delivery">
            <input type="hidden" name="action" value="punchOut">
            <button type="submit" class="btn-punch btn-offline-btn"
              onclick="return confirm('Go Offline? Your hours will be logged.')">
              🔴 Go Offline
            </button>
          </form>
        <% } %>
      </div>

    </div>

    <% if (hasActiveDeliveries && isOnline) { %>
    <div class="alert alert-warning" style="margin-top:-.5rem;margin-bottom:1rem">
      ⚠️ You have <strong><%= active.size() %> active delivery(ies)</strong>. Complete them before taking a break.
    </div>
    <% } %>

    <div id="today-slots-strip" style="margin-top:1rem"></div>

    <%-- Today's Earnings Card --%>
    <a href="<%= request.getContextPath() %>/delivery?action=earnings" class="earnings-card">
      <div class="ec-top">
        <span class="ec-label">💰 Today's Earnings</span>
        <span class="ec-badge"><%= completed.size() %> delivered</span>
      </div>
      <div class="ec-amount">₹<%= deliveryEarnings.toPlainString() %></div>
      <div class="ec-sub">70% of delivery charges · tap to view breakdown</div>
      <div class="ec-arrow">View earnings history →</div>
    </a>

    <%-- Wallet Card --%>
    <div class="wallet-card <%= walletNegative ? "wallet-negative" : "" %>">
      <div class="wallet-lbl">
        Wallet Balance
        <% if (walletNegative) { %> &nbsp;⚠️ <span style="color:#e05050;font-weight:700">NEGATIVE</span><% } %>
      </div>
      <div class="wallet-big <%= walletNegative ? "negative" : "" %>">
        ₹<%= walletBalance.toPlainString() %>
      </div>
      <% if (walletNegative) { %>
      <div style="font-size:.8rem;color:#b03030;margin-bottom:.8rem">
        Your wallet is negative. Top up to restore your balance and go back online.
      </div>
      <% } %>
      <div style="display:flex;gap:.75rem;margin-top:.9rem;flex-wrap:wrap;align-items:center">
        <button onclick="openTopUp()"
          style="padding:.6rem 1.3rem;background:<%= walletNegative ? "#e05050" : "#7c3aed" %>;color:#fff;border:none;
                 border-radius:9px;font-size:.88rem;font-weight:700;cursor:pointer;
                 font-family:'DM Sans',sans-serif;">
          💳 <%= walletNegative ? "Top Up to Resume" : "Top Up Wallet" %>
        </button>
        <a href="<%= request.getContextPath() %>/delivery?action=wallet"
           style="font-size:.82rem;color:var(--primary);text-decoration:none">View transactions →</a>
      </div>
    </div>

    <%-- Active Deliveries --%>
    <div class="st">⏳ Active Deliveries</div>
    <% if (active.isEmpty()) { %>
    <div class="empty"><p>✅ No active deliveries right now.</p></div>
    <% } else { %>
    <div class="d-grid">
      <% for (DeliveryAssignment a : active) {
        if ("CANCEL_REQUESTED".equals(a.getDeliveryStatus())) continue;
        String bc="b-assigned", bl="Assigned";
        if ("PICKED_UP".equals(a.getDeliveryStatus()))        {bc="b-picked";bl="Picked Up";}
        if ("OUT_FOR_DELIVERY".equals(a.getDeliveryStatus())) {bc="b-out";   bl="Out for Delivery";}
        boolean isCod="COD".equals(a.getPaymentMethod())
                   ||"Cash on Delivery".equals(a.getPaymentMethod())
                   ||"Cash".equals(a.getPaymentMethod());
        boolean isReplacement = a.getDeliveryNotes() != null && a.getDeliveryNotes().toUpperCase().contains("REPLACEMENT");
      %>
      <a href="<%= request.getContextPath() %>/delivery?action=viewDelivery&id=<%= a.getAssignmentId() %>"
         class="d-card" style="position:relative;overflow:hidden;">
        <% if (isReplacement) { %>
        <div style="position:absolute;top:0;right:0;background:#ede9fe;color:#6d28d9;
                    font-size:.62rem;padding:3px 8px;font-weight:800;
                    border-bottom-left-radius:8px;border-left:1px solid #ddd6fe;
                    border-bottom:1px solid #ddd6fe;z-index:10;">🔄 REPLACEMENT</div>
        <% } %>
        <div class="d-card-header">
          <span class="order-num">#ORD-<%= String.format("%05d",a.getOrderId()) %></span>
          <span class="badge <%= bc %>"><%= bl %></span>
        </div>
        <div class="cust-name"><%= a.getCustomerName() %> &nbsp;·&nbsp; <%= a.getCustomerPhone() %></div>
        <div class="addr-text">📍 <%= a.getDeliveryAddress() %></div>
        <div class="d-footer">
          <span class="d-amount <%= isCod?"cod":"paid" %>">₹<%= a.getGrandTotal()!=null?a.getGrandTotal().toPlainString():"0" %></span>
          <span class="pay-tag <%= isCod?"pt-cod":"pt-paid" %>"><%= isCod?"💵 COLLECT CASH":"✅ PAID ONLINE" %></span>
        </div>
      </a>
      <% } %>
    </div>
    <% } %>

    <%-- Pending Cancellation Orders --%>
    <%
    boolean hasCancelRequested = false;
    for (DeliveryAssignment a : assignments) {
        if ("CANCEL_REQUESTED".equals(a.getDeliveryStatus())) { hasCancelRequested = true; break; }
    }
    %>
    <% if (hasCancelRequested) { %>
    <div class="st" style="margin-top:1rem">⏳ Awaiting Admin Approval</div>
    <% for (DeliveryAssignment a : assignments) {
        if (!"CANCEL_REQUESTED".equals(a.getDeliveryStatus())) continue;
    %>
    <div style="background:#fff8e6;border:1.5px solid #d97706;border-radius:13px;
         padding:1.2rem;margin-bottom:.75rem;display:flex;
         align-items:center;justify-content:space-between;gap:1rem;flex-wrap:wrap">
      <div>
        <div style="font-weight:700;color:#92400e;font-size:.92rem">
          #ORD-<%= String.format("%05d", a.getOrderId()) %> —
          <%= a.getCustomerName() %>
        </div>
        <div style="font-size:.8rem;color:#78350f;margin-top:.3rem">
          🚫 Customer requested cancellation — waiting for admin to approve.
          You cannot deliver this order.
        </div>
      </div>
      <span style="background:#fef3c7;color:#92400e;border:1px solid #fcd34d;
            padding:.3rem .85rem;border-radius:20px;font-size:.75rem;font-weight:700;
            white-space:nowrap">
        ⏳ Cancel Pending
      </span>
    </div>
    <% } %>
    <% } %>

  </div>
</div>

<script>
// Clock
function updateClock(){
  var n = new Date();
  document.getElementById('clk').textContent =
    n.toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'}) + ' · ' +
    n.toLocaleDateString('en-IN',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock, 1000);

// Location ping
// FIX 3: Use URLSearchParams for safer body encoding
function sendLocation(){
  if (!navigator.geolocation) return;
  navigator.geolocation.getCurrentPosition(function(p){
    var body = new URLSearchParams({
      action: 'updateLocation',
      lat: p.coords.latitude,
      lng: p.coords.longitude
    });
    fetch('<%= request.getContextPath() %>/delivery', {
      method: 'POST',
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: body.toString()
    });
  });
}
sendLocation(); setInterval(sendLocation, 60000);

// Today's slots strip
fetch('<%= request.getContextPath() %>/delivery/slots?action=today')
  .then(function(r){ return r.json(); })
  .then(function(data){
    if (!data.success || !data.slots.length) return;
    var html = '<div style="font-size:.78rem;font-weight:700;color:var(--muted);margin-bottom:.4rem">TODAY\'S SLOTS</div>'
             + '<div style="display:flex;gap:.5rem;flex-wrap:wrap">';
    data.slots.forEach(function(s){
      var color = s.status==='ACTIVE'    ? '#27a96c'
                : s.status==='BLOCKED'   ? '#e05050'
                : s.status==='COMPLETED' ? '#888'
                : '#0a7e74';
      html += '<div style="background:'+color+'1a;border:1.5px solid '+color+
              ';border-radius:9px;padding:.4rem .8rem;font-size:.75rem;font-weight:700;color:'+color+'">'
           + s.label + (s.bonusPaid ? ' 🏆' : '') + '</div>';
    });
    html += '</div>';
    document.getElementById('today-slots-strip').innerHTML = html;
  });
</script>

<!-- Razorpay SDK -->
<script src="https://checkout.razorpay.com/v1/checkout.js"></script>

<!-- Top-Up Modal -->
<div id="topUpOverlay" style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.5);
     z-index:999;align-items:center;justify-content:center">
  <div style="background:#fff;border-radius:16px;padding:2rem;width:340px;
              box-shadow:0 8px 40px rgba(0,0,0,0.2)">
    <div style="font-family:'Playfair Display',serif;font-size:1.2rem;
                margin-bottom:.4rem;color:#1a2e2c">💳 Top Up Wallet</div>
    <% if (walletNegative) { %>
    <div style="background:#fdf0ee;border:1px solid #e8b4ad;border-radius:8px;
                padding:.6rem .9rem;font-size:.82rem;color:#8b2010;margin-bottom:.9rem">
      <%-- FIX 4: Use pre-computed negBalanceStr to avoid inline BigDecimal method chaining in scriptlet --%>
      ⚠️ Wallet is at <strong>₹<%= walletBalance.toPlainString() %></strong>. Top up at least
      <strong>₹<%= negBalanceStr %></strong> to clear the negative balance.
    </div>
    <% } else { %>
    <div style="font-size:.82rem;color:#6b8f8b;margin-bottom:1rem">
      Current balance: <strong style="color:#7c3aed">₹<%= walletBalance.toPlainString() %></strong>
    </div>
    <% } %>
    <div style="display:grid;grid-template-columns:1fr 1fr;gap:.5rem;margin-bottom:1rem">
      <% int[] presets = {100, 200, 500, 1000};
         for (int p : presets) { %>
      <button onclick="setAmount(<%= p %>)"
        style="padding:.6rem;border:1.5px solid #dde8e6;border-radius:8px;
               background:#f4f6f5;cursor:pointer;font-weight:600;
               font-family:'DM Sans',sans-serif;font-size:.88rem">
        ₹<%= p %>
      </button>
      <% } %>
    </div>
    <input type="number" id="topUpAmt" placeholder="Or enter amount (min ₹10)"
      style="width:100%;padding:.75rem;border:1.5px solid #dde8e6;border-radius:9px;
             font-size:1rem;outline:none;margin-bottom:1rem;font-family:'DM Sans',sans-serif">
    <button onclick="startTopUp()"
      style="width:100%;padding:.8rem;background:#0a7e74;color:#fff;border:none;
             border-radius:10px;font-size:.95rem;font-weight:700;cursor:pointer;
             font-family:'DM Sans',sans-serif;margin-bottom:.6rem">
      Proceed to Pay
    </button>
    <button onclick="closeTopUp()"
      style="width:100%;padding:.65rem;background:#f4f6f5;border:1.5px solid #dde8e6;
             border-radius:10px;font-size:.88rem;cursor:pointer;
             font-family:'DM Sans',sans-serif">
      Cancel
    </button>
    <div id="topUpErr" style="color:#e05050;font-size:.78rem;margin-top:.5rem;display:none"></div>
  </div>
</div>

<script>
function openTopUp()  { document.getElementById('topUpOverlay').style.display='flex'; }
function closeTopUp() { document.getElementById('topUpOverlay').style.display='none'; }
function setAmount(n) { document.getElementById('topUpAmt').value = n; }

function startTopUp() {
  var amt = parseFloat(document.getElementById('topUpAmt').value);
  var errDiv = document.getElementById('topUpErr');
  errDiv.style.display = 'none';
  if (!amt || amt < 10) {
    errDiv.textContent = 'Please enter at least ₹10.';
    errDiv.style.display = 'block';
    return;
  }
  fetch('<%= request.getContextPath() %>/delivery', {
    method: 'POST',
    headers: {'Content-Type': 'application/x-www-form-urlencoded'},
    body: 'action=topUpWallet&amount=' + amt
  })
  .then(function(r){ return r.json(); })
  .then(function(data){
    if (data.error) {
      errDiv.textContent = data.error;
      errDiv.style.display = 'block';
      return;
    }
    closeTopUp();
    var options = {
      key:         data.key_id,
      amount:      data.amount,
      currency:    data.currency,
      order_id:    data.rzp_order_id,
      name:        'BillSync',
      description: 'Wallet Top-Up',
      theme: { color: '#0a7e74' },
      handler: function(resp) {
        var form = document.createElement('form');
        form.method = 'POST';
        form.action = '<%= request.getContextPath() %>/delivery';
        var fields = {
          action:              'topUpSuccess',
          razorpay_payment_id: resp.razorpay_payment_id,
          razorpay_order_id:   resp.razorpay_order_id,
          razorpay_signature:  resp.razorpay_signature,
          topup_amount:        (data.amount / 100).toFixed(2)
        };
        Object.entries(fields).forEach(function([k,v]){
          var inp = document.createElement('input');
          inp.type='hidden'; inp.name=k; inp.value=v;
          form.appendChild(inp);
        });
        document.body.appendChild(form);
        form.submit();
      },
      modal: { ondismiss: function(){ openTopUp(); } }
    };
    new Razorpay(options).open();
  })
  .catch(function(){
    errDiv.textContent = 'Network error. Try again.';
    errDiv.style.display = 'block';
  });
}

// FIX 5: Shift/break timer — standalone IIFE, no orphaned closing brackets
(function(){
  var isOnline  = <%= isOnline %>;
  var isOnBreak = <%= isOnBreak %>;
  if (!isOnline && !isOnBreak) return;

  var shiftEpoch = 0;
  var breakEpoch = 0;

  <%
    long shiftEpochMs = 0;
    try (Connection _tc = DBConnection.getConnection();
         PreparedStatement _tp = _tc.prepareStatement(
             "SELECT punched_in_at FROM users WHERE id=?")) {
        _tp.setInt(1, staffId);
        ResultSet _tr = _tp.executeQuery();
        if (_tr.next() && _tr.getTimestamp("punched_in_at") != null)
            shiftEpochMs = _tr.getTimestamp("punched_in_at").getTime();
    } catch(Exception _te) { _te.printStackTrace(); }

    long breakEpochMs = 0;
    if ("BREAK".equals(staffStatus)) {
        try (Connection _bc = DBConnection.getConnection();
             PreparedStatement _bp = _bc.prepareStatement(
                 "SELECT break_start FROM break_logs " +
                 "WHERE staff_id=? AND break_end IS NULL " +
                 "ORDER BY break_start DESC LIMIT 1")) {
            _bp.setInt(1, staffId);
            ResultSet _br = _bp.executeQuery();
            if (_br.next() && _br.getTimestamp("break_start") != null)
                breakEpochMs = _br.getTimestamp("break_start").getTime();
        } catch(Exception _be) { _be.printStackTrace(); }
    }
  %>

  shiftEpoch = <%= shiftEpochMs %>;
  breakEpoch = <%= breakEpochMs %>;

  function pad(n){ return n < 10 ? '0'+n : ''+n; }
  function fmt(epoch){
    if (!epoch) return '00:00:00';
    var diff = Math.max(0, Math.floor((Date.now() - epoch) / 1000));
    return pad(Math.floor(diff/3600)) + ':' + pad(Math.floor((diff%3600)/60)) + ':' + pad(diff%60);
  }
  function tick(){
    var sv = document.getElementById('timer-val');
    var bv = document.getElementById('break-val');
    if (sv && shiftEpoch) sv.textContent = fmt(shiftEpoch);
    if (bv && breakEpoch) bv.textContent = fmt(breakEpoch);
  }
  tick();
  setInterval(tick, 1000);
 

})(); // end timer IIFE

// Auto punch-out when slot expires (runs always when online or on break)
setInterval(function() {
  fetch('<%= request.getContextPath() %>/DeliveryAttendanceServlet?action=close_expired')
    .then(function(r){ return r.json(); })
    .then(function(d){
      if (d.closed && d.closed > 0) {
        window.location.href = '<%= request.getContextPath() %>/delivery?err=slotEnded';
      }
    })
    .catch(function(){});
}, 60000);

<% if (isOnline || isOnBreak) {
    java.time.LocalTime slotEndTime = null;
    try {
        slotEndTime = new com.sibs.dao.SlotDAO().getActiveSlotEndTime(staffId);
    } catch(Exception _se) {}

    if (slotEndTime != null) {
        java.time.LocalDateTime _now = java.time.LocalDateTime.now();
        java.time.LocalDateTime _slotEnd = java.time.LocalDate.now().atTime(slotEndTime);
        long msUntilEnd = java.time.Duration.between(_now, _slotEnd).toMillis();
        if (msUntilEnd > 0) {
%>
(function(){
  var msUntilEnd = <%= msUntilEnd %>;
  var startTime  = Date.now();

  var countdownEl = document.createElement('div');
  countdownEl.id  = 'slot-end-countdown';
  countdownEl.style.cssText =
    'font-size:.75rem;color:#d4872a;font-weight:600;'
    + 'background:#fff8e6;border:1px solid #f0d080;'
    + 'border-radius:20px;padding:.2rem .75rem;white-space:nowrap';
  var statusRow = document.querySelector('.punch-status-row');
  if (statusRow) statusRow.appendChild(countdownEl);

  function pad(n){ return n < 10 ? '0'+n : ''+n; }
  function updateCountdown(){
    var remaining = msUntilEnd - (Date.now() - startTime);
    if (remaining <= 0) {
      window.location.href = '<%= request.getContextPath() %>/delivery';
      return;
    }
    var totalSec = Math.floor(remaining / 1000);
    var h = Math.floor(totalSec / 3600);
    var m = Math.floor((totalSec % 3600) / 60);
    var s = totalSec % 60;
    var el = document.getElementById('slot-end-countdown');
    if (el) {
      el.textContent = '⏰ Slot ends in ' + (h ? h + 'h ' : '') + pad(m) + 'm ' + pad(s) + 's';
    }
  }

  updateCountdown();
  var countdownTimer = setInterval(updateCountdown, 1000);

  setInterval(function(){
	    fetch('<%= request.getContextPath() %>/delivery/slots?action=today')
	      .then(function(r){ return r.json(); })
	      .then(function(data){
	        if (!data.success) return;
	        var hasActive = data.slots && data.slots.some(function(s){
	          return s.status === 'ACTIVE' || s.status === 'BOOKED';
	        });
	        if (!hasActive) {
	          clearInterval(countdownTimer);
	          // ✅ Trigger server-side auto-offline + attendance write, then redirect
	          fetch('<%= request.getContextPath() %>/DeliveryAttendanceServlet?action=close_expired')
	            .then(function(){ 
	              window.location.href = '<%= request.getContextPath() %>/delivery?err=slotEnded'; 
	            })
	            .catch(function(){ 
	              window.location.href = '<%= request.getContextPath() %>/delivery?err=slotEnded'; 
	            });
	        }
	      })
	      .catch(function(){});
	  }, 120000);
	})();
//✅ Fire once immediately on page load
fetch('<%= request.getContextPath() %>/DeliveryAttendanceServlet?action=close_expired')
  .then(function(r){ return r.json(); })
  .then(function(d){
    if (d.closed && d.closed > 0) {
      window.location.href = '<%= request.getContextPath() %>/delivery?err=slotEnded';
    }
  })
  .catch(function(){});
<%
        }
    }
}
%>
//── NOTIFICATIONS ──
var notifOpen = false;

function toggleNotif() {
  notifOpen = !notifOpen;
  document.getElementById('notifDropdown').classList.toggle('open', notifOpen);
  if (notifOpen) loadNotifs();
}

// Close on outside click
document.addEventListener('click', function(e) {
  var wrap = document.getElementById('notifWrap');
  if (notifOpen && !wrap.contains(e.target)) {
    notifOpen = false;
    document.getElementById('notifDropdown').classList.remove('open');
  }
});

function getNotifIcon(type) {
  if (!type) return 'ni-default';
  type = type.toUpperCase();
  if (type.includes('ASSIGN'))   return 'ni-assign';
  if (type.includes('CANCEL'))   return 'ni-cancel';
  if (type.includes('REFUND'))   return 'ni-refund';
  if (type.includes('WALLET') || type.includes('TOPUP')) return 'ni-wallet';
  return 'ni-default';
}

function getNotifEmoji(type) {
  if (!type) return '🔔';
  type = type.toUpperCase();
  if (type.includes('ASSIGN'))   return '📦';
  if (type.includes('CANCEL'))   return '❌';
  if (type.includes('REFUND'))   return '💸';
  if (type.includes('WALLET') || type.includes('TOPUP')) return '💳';
  if (type.includes('HELPDESK')) return '🎧';
  return '🔔';
}

function loadNotifs() {
	fetch('<%= request.getContextPath() %>/deliveryNotif?action=list')
    .then(function(r){ return r.json(); })
    .then(function(data) {
      if (!data.success) return;
      var list = document.getElementById('notifList');
      var unread = 0;

      if (!data.items || data.items.length === 0) {
        list.innerHTML = '<div class="notif-empty">🎉 No notifications yet.</div>';
        updateBellCount(0);
        return;
      }

      var html = '';
      data.items.forEach(function(n) {
        if (!n.is_read) unread++;
        var iconClass = getNotifIcon(n.type);
        var emoji     = getNotifEmoji(n.type);
        html += '<div class="notif-item ' + (n.is_read ? '' : 'unread') + '" ' +
                'onclick="markRead(' + n.id + ', this)">' +
                '<div class="notif-icon ' + iconClass + '">' + emoji + '</div>' +
                '<div class="notif-body">' +
                  '<div class="notif-title">' + n.title + '</div>' +
                  '<div class="notif-msg">' + n.message + '</div>' +
                  '<div class="notif-time">🕐 ' + n.time + '</div>' +
                '</div>' +
                (!n.is_read ? '<div class="notif-unread-dot"></div>' : '') +
                '</div>';
      });
      list.innerHTML = html;
      updateBellCount(unread);
    })
    .catch(function() {
      document.getElementById('notifList').innerHTML =
        '<div class="notif-empty">⚠ Could not load notifications.</div>';
    });
}

function updateBellCount(count) {
  var el = document.getElementById('notifCount');
  if (count > 0) {
    el.textContent = count > 99 ? '99+' : count;
    el.style.display = 'flex';
  } else {
    el.style.display = 'none';
  }
}

function markRead(id, el) {
  if (el && el.classList.contains('unread')) {
    el.classList.remove('unread');
    var dot = el.querySelector('.notif-unread-dot');
    if (dot) dot.remove();
    fetch('<%= request.getContextPath() %>/deliveryNotif?action=markRead&id=' + id, { method: 'POST' })
    var countEl = document.getElementById('notifCount');
    var cur = parseInt(countEl.textContent) || 0;
    updateBellCount(Math.max(0, cur - 1));
  }
}

function markAllRead() {
	fetch('<%= request.getContextPath() %>/deliveryNotif?action=markRead&id=all', { method: 'POST' })
    .then(function() { loadNotifs(); });
}

// Poll for new notifications every 60s
loadNotifs();
setInterval(loadNotifs, 60000);
</script>

</body>
</html>