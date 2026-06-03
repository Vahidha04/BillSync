<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.CustomerDAO" %>
<%@ page import="com.sibs.model.Customer" %>
<%@ page import="com.sibs.dao.ProductDAO" %>
<%@ page import="com.sibs.model.Product" %>
<%@ page import="java.util.List" %>
<%
    if (session.getAttribute("userId") == null) { response.sendRedirect("login.jsp"); return; }
    String role = (String) session.getAttribute("role");
    if (!"staff".equalsIgnoreCase(role) && !"viewer".equalsIgnoreCase(role)) {
        response.sendRedirect("login.jsp"); return;
    }
    boolean isViewer = "viewer".equalsIgnoreCase(role);
    String staffName = (String) session.getAttribute("fullName");
    String activeTab = request.getParameter("tab") != null ? request.getParameter("tab") : "dashboard";

    CustomerDAO customerDAO = new CustomerDAO();
    ProductDAO productDAO = new ProductDAO();
    List<Customer> customers = customerDAO.getAllCustomers();
    List<Product> products = productDAO.getAllProducts();
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Staff Dashboard</title>
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#ffffff;--card:#ffffff;--card2:#e8f5f3;
  --border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;
  --green:#27a96c;--green-lt:#d4edda;
  --cream:#1a2e2c;--muted:#6b8f8b;--text:#1a2e2c;--text2:#3d5c58;--sw:255px;
  --amber:#f0c040;--gold:#f0c040;--red:#e05050;--teal:#0a7e74;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* ── Sidebar ── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);border-right:1px solid var(--border);
  display:flex;flex-direction:column;position:fixed;top:0;left:0;bottom:0;z-index:100;
  box-shadow:2px 0 16px rgba(10,126,116,0.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);
  display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#ffffff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);
  border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#ffffff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s;
  cursor:pointer;background:none;border-right:none;border-top:none;border-bottom:none;
  width:100%;text-align:left;font-family:'DM Sans',sans-serif}
.nav-a:hover{color:#fff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1);display:flex;flex-direction:column;gap:.5rem}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;color:#ff8a8a;
  font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}
.access-notice{margin:.75rem 1.1rem;padding:.7rem .9rem;background:rgba(240,192,64,0.1);
  border:1px solid rgba(240,192,64,0.3);border-radius:8px;font-size:.74rem;color:rgba(240,192,64,0.85);line-height:1.5}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,0.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-right{display:flex;align-items:center;gap:.75rem}
.clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);
  border-radius:20px;font-size:.74rem;color:var(--muted)}

/* ── Topbar live status chip ── */
.status-chip{padding:.28rem .85rem;border-radius:20px;font-size:.72rem;font-weight:700;
  display:inline-flex;align-items:center;gap:.35rem;transition:all .3s}
.status-chip.working  {background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.status-chip.break    {background:#fff8e6;border:1px solid #f0d080;color:#7a5400}
.status-chip.out      {background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}
.status-chip.offline  {background:#f0f0f0;border:1px solid #ccc;color:#555}

.staff-chip{padding:.28rem .75rem;background:#d4edda;border:1px solid #b8dfc5;
  border-radius:20px;font-size:.72rem;font-weight:600;color:#155724}
.content{padding:1.75rem;flex:1}

/* ── Welcome ── */
.welcome{background:linear-gradient(135deg,var(--primary),var(--primary-dk));border:1px solid var(--border);
  border-radius:16px;padding:1.6rem 1.8rem;display:flex;align-items:center;
  justify-content:space-between;margin-bottom:1.75rem;position:relative;overflow:hidden}
.welcome::before{content:'';position:absolute;top:-30px;right:-30px;width:180px;height:180px;
  border-radius:50%;background:rgba(240,192,64,0.12)}
.wt h2{font-family:'Playfair Display',serif;font-size:1.5rem;color:#fff;margin-bottom:.25rem}
.wt h2 em{font-style:normal;color:var(--accent)}
.wt p{color:rgba(255,255,255,0.65);font-size:.84rem}
.we{font-size:3rem;position:relative;z-index:1}

/* ── Stats ── */
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(175px,1fr));gap:1rem;margin-bottom:1.75rem}
.sc{background:var(--surface);border:1px solid var(--border);border-radius:13px;padding:1.2rem;
  position:relative;overflow:hidden;transition:transform .2s,box-shadow .2s}
.sc:hover{transform:translateY(-3px);box-shadow:0 4px 24px rgba(10,126,116,0.12)}
.sc .al{position:absolute;top:0;left:0;right:0;height:3px;border-radius:13px 13px 0 0}
.si{font-size:1.4rem;margin-bottom:.55rem}
.sv{font-family:'Playfair Display',serif;font-size:1.8rem;font-weight:700;color:var(--text)}
.sl{font-size:.75rem;color:var(--muted);margin-top:.12rem}

/* ── Section title ── */
.st{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--text);margin-bottom:.85rem;
  display:flex;align-items:center;gap:.5rem}
.st::after{content:'';flex:1;height:1px;background:var(--border)}

/* ── Action cards ── */
.action-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:.9rem;margin-bottom:1.75rem}
.ac{background:var(--surface);border:1.5px solid var(--border);border-radius:12px;padding:1.1rem .9rem;
  text-align:center;text-decoration:none;cursor:pointer;transition:all .2s;
  display:flex;flex-direction:column;align-items:center;gap:.55rem}
.ac:hover{background:var(--primary-lt);border-color:var(--primary);transform:translateY(-2px)}
.ac-icon{font-size:1.5rem}
.ac-label{font-size:.8rem;color:var(--text);font-weight:500}
.ac-sub{font-size:.7rem;color:var(--muted)}

/* ── Table card ── */
.tc{background:var(--surface);border:1px solid var(--border);border-radius:13px;overflow:hidden;margin-bottom:1.5rem;
  box-shadow:0 2px 12px rgba(10,126,116,0.08)}
.th{padding:1rem 1.3rem;display:flex;align-items:center;justify-content:space-between;
  background:var(--primary-lt);border-bottom:1px solid var(--border)}
.th-t{font-size:.88rem;font-weight:600;color:var(--primary)}
table{width:100%;border-collapse:collapse}
thead tr{background:var(--primary-lt);border-bottom:1px solid var(--border)}
thead th{padding:.65rem 1rem;text-align:left;font-size:.67rem;text-transform:uppercase;
  letter-spacing:.07em;color:var(--primary);font-weight:700}
tbody tr{border-bottom:1px solid var(--border);transition:background .15s}
tbody tr:last-child{border-bottom:none}
tbody tr:hover{background:#f8fffe}
tbody td{padding:.7rem 1rem;font-size:.84rem;color:var(--text2)}

/* ── Avatar ── */
.av{width:27px;height:27px;border-radius:50%;
  background:var(--primary-lt);border:1.5px solid var(--border);
  display:inline-flex;align-items:center;justify-content:center;
  font-size:.7rem;font-weight:700;color:var(--primary);margin-right:.4rem;vertical-align:middle}

/* ── Badges ── */
.badge{padding:.2rem .55rem;border-radius:20px;font-size:.68rem;font-weight:600;letter-spacing:.04em;display:inline-block}
.b-active  {background:#d4edda;color:#155724;border:1px solid #b8dfc5}
.b-inactive{background:#f8d7da;color:#721c24;border:1px solid #f1aeb5}
.cat-badge{padding:.18rem .55rem;border-radius:5px;font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.05em}
.cat-Fruits    {background:#ffe5cc;color:#7a3500}
.cat-Vegetables{background:#d4edda;color:#155724}
.cat-Meat      {background:#f8d7da;color:#721c24}
.cat-Non-Veg   {background:#f8d7da;color:#721c24}
.cat-Milk      {background:#d1ecf1;color:#0c5460}
.price-text{color:var(--primary-dk)!important;font-weight:700;font-size:.88rem}
.p-name    {color:var(--primary)!important;font-weight:700;font-size:.88rem}

/* ── Attendance buttons ── */
.btn{padding:.4rem .9rem;border-radius:8px;font-size:.82rem;font-family:'DM Sans',sans-serif;
  font-weight:600;cursor:pointer;border:2px solid transparent;transition:all .22s;text-decoration:none;display:inline-flex;align-items:center;gap:.4rem}
.btn:disabled{opacity:.35;cursor:not-allowed;filter:grayscale(.5)}

/* Default (inactive) button styles — muted outlines */
#checkInBtn  {background:#fff;border-color:#27a96c;color:#27a96c}
#breakInBtn  {background:#fff;border-color:#d4872a;color:#d4872a}
#breakOutBtn {background:#fff;border-color:#0a7e74;color:#0a7e74}
#checkOutBtn {background:#fff;border-color:#e05050;color:#e05050}

/* Active / pressed state — filled */
#checkInBtn.btn-active  {background:#27a96c;border-color:#27a96c;color:#fff;box-shadow:0 2px 10px rgba(39,169,108,.35)}
#breakInBtn.btn-active  {background:#f0c040;border-color:#c9a020;color:#3d2a00;box-shadow:0 2px 10px rgba(240,192,64,.35)}
#breakOutBtn.btn-active {background:#0a7e74;border-color:#085c55;color:#fff;box-shadow:0 2px 10px rgba(10,126,116,.35)}
#checkOutBtn.btn-active {background:#e05050;border-color:#b03030;color:#fff;box-shadow:0 2px 10px rgba(224,80,80,.35)}

.btn-green{background:var(--green);color:#fff;border-color:var(--green)}
.btn-green:hover:not(:disabled){background:#1d8a57}
.btn-sm-out{background:transparent;border:1.5px solid var(--border);color:var(--muted);
  padding:.32rem .75rem;border-radius:7px;cursor:pointer;font-family:'DM Sans',sans-serif;
  font-size:.74rem;transition:all .2s}
.btn-sm-out:hover{border-color:var(--primary);color:var(--primary)}
/* ── Leave apply button ── */
.leave-apply-btn{
  padding:.55rem 1.2rem;background:var(--primary);color:#fff;border:none;
  border-radius:10px;font-size:.87rem;font-weight:700;cursor:pointer;
  font-family:'DM Sans',sans-serif;box-shadow:0 3px 12px rgba(10,126,116,0.3);
  transition:all .2s;display:inline-flex;align-items:center;gap:.4rem
}
.leave-apply-btn:hover{background:var(--primary-dk);transform:translateY(-1px)}

/* ── Filter chips ── */
.leave-filter-btn{
  padding:.32rem .85rem;border-radius:20px;font-size:.78rem;font-weight:600;
  border:1.5px solid var(--border);cursor:pointer;background:#fff;
  color:var(--text2);font-family:'DM Sans',sans-serif;transition:all .18s
}
.leave-filter-btn:hover:not(.active){border-color:var(--primary);color:var(--primary)}
.leave-filter-btn.active{
  background:var(--primary);color:#fff;border-color:var(--primary)
}

/* ── Modal ── */
.leave-modal-box{
  background:#fff;border-radius:18px;width:100%;max-width:520px;max-height:92vh;
  overflow-y:auto;box-shadow:0 20px 60px rgba(10,126,116,0.2);
  animation:leaveModalPop .28s ease
}
@keyframes leaveModalPop{from{opacity:0;transform:scale(.95) translateY(12px)}to{opacity:1;transform:none}}
.leave-modal-header{
  background:linear-gradient(135deg,var(--primary),var(--primary-dk));
  padding:1.3rem 1.6rem;border-radius:18px 18px 0 0;
  display:flex;align-items:flex-start;justify-content:space-between
}
.leave-modal-title{
  font-family:'Playfair Display',serif;font-size:1.2rem;color:#fff;margin-bottom:.15rem
}
.leave-modal-sub{font-size:.75rem;color:rgba(255,255,255,.65)}
.leave-modal-close{
  background:rgba(255,255,255,.15);border:none;color:#fff;
  border-radius:50%;width:30px;height:30px;font-size:1rem;
  cursor:pointer;line-height:1;flex-shrink:0
}

/* ── Leave type grid ── */
.leave-type-grid{
  display:grid;grid-template-columns:repeat(5,1fr);gap:.5rem;margin-top:.35rem
}
.leave-type-btn{
  display:flex;flex-direction:column;align-items:center;gap:.3rem;
  padding:.65rem .4rem;border:1.5px solid var(--border);border-radius:10px;
  background:#fff;cursor:pointer;font-family:'DM Sans',sans-serif;
  font-size:.72rem;color:var(--text2);font-weight:600;transition:all .18s
}
.leave-type-btn span:first-child{font-size:1.3rem}
.leave-type-btn:hover:not(.selected){border-color:var(--primary);color:var(--primary);background:var(--primary-lt)}
.leave-type-btn.selected{
  border-color:var(--primary);background:var(--primary);color:#fff
}

/* ── Form elements ── */
.leave-fg{display:flex;flex-direction:column;gap:.35rem;margin-bottom:1rem}
.leave-fl{
  font-size:.72rem;font-weight:700;text-transform:uppercase;letter-spacing:.07em;
  color:var(--muted)
}
.leave-fi{
  width:100%;padding:.6rem .9rem;background:var(--bg);border:1.5px solid var(--border);
  border-radius:9px;color:var(--text);font-family:'DM Sans',sans-serif;font-size:.88rem;
  outline:none;transition:border-color .2s
}
.leave-fi:focus{border-color:var(--primary);box-shadow:0 0 0 3px rgba(10,126,116,0.1)}

/* ── Day count pill ── */
.leave-day-count-pill{
  display:inline-flex;align-items:center;gap:.4rem;
  padding:.3rem .85rem;background:var(--primary-lt);border:1.5px solid var(--primary);
  border-radius:20px;font-size:.82rem;font-weight:700;color:var(--primary)
}

/* ── Leave status badges ── */
.l-badge{
  padding:.22rem .65rem;border-radius:20px;font-size:.72rem;
  font-weight:700;letter-spacing:.04em;display:inline-flex;align-items:center;gap:.3rem
}
.l-pending  {background:#fff3cd;color:#856404;border:1px solid #ffeaa7}
.l-approved {background:#d4edda;color:#155724;border:1px solid #b8dfc5}
.l-rejected {background:#f8d7da;color:#721c24;border:1px solid #f1aeb5}

/* ── Leave type mini badge ── */
.lt-badge{
  padding:.18rem .5rem;border-radius:5px;font-size:.7rem;
  font-weight:700;text-transform:uppercase;letter-spacing:.05em
}
.lt-SICK      {background:#fde8e8;color:#8b1a1a}
.lt-CASUAL    {background:#e8f5e9;color:#1b5e20}
.lt-EARNED    {background:#fff8e1;color:#e65100}
.lt-EMERGENCY {background:#fce4ec;color:#880e4f}
.lt-OTHER     {background:#ede7f6;color:#311b92}

/* ── Leave stat card ── */
.leave-stat-card{
  background:var(--surface);border:1px solid var(--border);border-radius:12px;
  padding:1rem 1.1rem;position:relative;overflow:hidden;text-align:center
}
.leave-stat-card .al{
  position:absolute;top:0;left:0;right:0;height:3px;border-radius:12px 12px 0 0
}
/* ── Panes ── */
.pane{display:none}.pane.active{display:block}

/* ── Products pane ── */
#pane-products .tc{background:#fff;border:1px solid var(--border);border-radius:13px}
#pane-products .filter-bar{display:flex;gap:.75rem;flex-wrap:wrap;align-items:center;
  padding:1rem 1.3rem;border-bottom:1px solid var(--border);background:var(--primary-lt)}
#pane-products .search-wrap{position:relative;flex:1;min-width:200px}
#pane-products .search-wrap input{width:100%;padding:.55rem 1rem .55rem 2.2rem;
  background:#fff;border:1.5px solid var(--border);border-radius:9px;
  color:var(--text);font-family:'DM Sans',sans-serif;font-size:.88rem;outline:none;transition:border-color .2s}
#pane-products .search-wrap input:focus{border-color:var(--primary)}
#pane-products .s-ico{position:absolute;left:.7rem;top:50%;transform:translateY(-50%);
  color:var(--muted);font-size:.9rem;pointer-events:none}
#pane-products .cat-btn{padding:.38rem .88rem;border-radius:20px;font-size:.78rem;font-weight:600;
  border:1.5px solid var(--border);cursor:pointer;transition:all .2s;
  background:#fff;color:var(--text2);font-family:'DM Sans',sans-serif}
#pane-products .cat-btn.active{background:var(--primary);color:#fff;border-color:var(--primary)}
#pane-products .cat-btn:hover:not(.active){border-color:var(--primary);color:var(--primary)}
#pane-products tr.stock-critical{background:rgba(224,80,80,.06)!important;border-left:3px solid var(--red)}
@keyframes badgePulse {
    0%,100% { transform: scale(1); }
    50%      { transform: scale(1.15); }
}
/* ── Attendance summary cards ── */
.att-stat{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:1rem 1.2rem;
  position:relative;overflow:hidden;text-align:center}
.att-stat .al{position:absolute;top:0;left:0;right:0;height:3px;border-radius:12px 12px 0 0}
</style>
</head>
<body>

<!-- ══ SIDEBAR ══════════════════════════════════════════════ -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= staffName != null ? staffName.substring(0,1).toUpperCase() : "S" %></div>
    <div>
      <div class="sb-uname"><%= staffName %></div>
      <div class="sb-role"><%= role.toUpperCase() %></div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Overview</div>
    <button class="nav-a <%= "dashboard".equals(activeTab)?"active":"" %>" onclick="switchTab('dashboard',this)">
      <span class="ni">📊</span>Dashboard
    </button>
    <div class="nav-lbl">Attendance</div>
    <button class="nav-a" onclick="switchTab('attendance',this)">
      <span class="ni">🕒</span>Attendance
    </button>
     <div class="nav-lbl" style="margin-top:.5rem">Leave</div>
    <button class="nav-a" onclick="switchTab('leave',this)">
      <span class="ni">🗓️</span>My Leaves
      <span id="sb-leave-pending-badge"
        style="display:none;margin-left:auto;background:var(--accent);color:#3d2a00;
               font-size:.65rem;font-weight:700;padding:.1rem .45rem;border-radius:20px"></span>
    </button>
    <% if (!isViewer) { %>
    <div class="nav-lbl" style="margin-top:.5rem">Billing</div>
 <a class="nav-a" href="billing?action=list" id="bills-nav-link">
    <span class="ni">🧾</span>Bills
    <span id="bill-alert-badge"
        style="display:none;margin-left:auto;background:var(--red);color:#fff;
               font-size:.65rem;font-weight:700;padding:.1rem .45rem;
               border-radius:20px;animation:badgePulse 1.5s infinite">
    </span>
</a>
    <div class="nav-lbl" style="margin-top:.5rem">Orders &amp; Delivery</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/orderManagement?action=listOrders">
  <span class="ni">📦</span>Process Orders
  <span id="process-orders-badge"
      style="display:none;margin-left:auto;background:var(--red);color:#fff;
             font-size:.65rem;font-weight:700;padding:.1rem .45rem;
             border-radius:20px;animation:badgePulse 1.5s infinite">
  </span>
</a>
<a class="nav-a" href="<%= request.getContextPath() %>/adminDelivery?tab=assign">
  <span class="ni">🚚</span>Assign Orders
  <span id="assign-orders-badge"
      style="display:none;margin-left:auto;background:var(--amber);color:#3d2a00;
             font-size:.65rem;font-weight:700;padding:.1rem .45rem;
             border-radius:20px;animation:badgePulse 1.5s infinite">
  </span>
</a>
  <a class="nav-a" href="<%= request.getContextPath() %>/orderManagement?action=listOrders&tab=requests">
  <span class="ni">📨</span>Customer Requests
  <span id="customer-requests-badge"
      style="display:none;margin-left:auto;background:var(--red);color:#fff;
             font-size:.65rem;font-weight:700;padding:.1rem .45rem;
             border-radius:20px;animation:badgePulse 1.5s infinite">
  </span>
</a>
<a class="nav-a" href="<%= request.getContextPath() %>/staffSlotOverview.jsp">
  <span class="ni">📅</span>Slot Overview
</a>

<a class="nav-a" href="staffHelpdesk.jsp">
  <span class="ni">🎧</span>Help Desk
  <span id="helpdesk-alert-badge"
      style="display:none;margin-left:auto;background:var(--red);color:#fff;
             font-size:.65rem;font-weight:700;padding:.1rem .45rem;
             border-radius:20px;animation:badgePulse 1.5s infinite">
  </span>
</a>
    <% } %>
    <div class="nav-lbl" style="margin-top:.5rem">Catalog</div>
    <button class="nav-a <%= "products".equals(activeTab)?"active":"" %>" onclick="switchTab('products',this)">
      <span class="ni">📦</span>Products
    </button>

    <button class="nav-a" onclick="switchTab('customers',this)">
      <span class="ni">👥</span>Customers
    </button>
    
  </nav>
  <div class="access-notice">
    🔒 Registration is admin-only. Contact your administrator to add new users.
  </div>
  <div class="sb-foot">
    <a class="nav-a" href="profile.jsp"><span class="ni">👤</span>My Profile</a>
    <a class="btn-out" href="LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<!-- ══ MAIN ═════════════════════════════════════════════════ -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Staff Portal</div>
   <div class="tb-right">
  <div class="clock" id="clk"></div>
  <div class="status-chip offline" id="topbar-status">⭘ Offline</div>

  <!-- ── Notification Bell ── -->
  <div style="position:relative;display:inline-flex" id="notifWrap">
    <button id="notifBellBtn" onclick="toggleNotifPanel()"
      style="background:none;border:0.5px solid var(--border);border-radius:8px;
             width:36px;height:36px;display:flex;align-items:center;justify-content:center;
             cursor:pointer;color:var(--text);transition:background .15s;position:relative"
      aria-label="Notifications">
      🔔
      <span id="notifBadge"
        style="display:none;position:absolute;top:-5px;right:-5px;
               background:#e05050;color:#fff;font-size:10px;font-weight:700;
               min-width:18px;height:18px;border-radius:9px;
               align-items:center;justify-content:center;padding:0 4px">0</span>
    </button>

    <div id="notifPanel"
      style="display:none;position:absolute;top:44px;right:0;width:360px;
             background:var(--surface);border:1px solid var(--border);
             border-radius:13px;z-index:999;overflow:hidden;
             box-shadow:0 8px 32px rgba(10,126,116,0.15)">

      <div style="padding:12px 16px;border-bottom:1px solid var(--border);
                  display:flex;align-items:center;justify-content:space-between">
        <span style="font-size:.88rem;font-weight:600;color:var(--text)">Notifications</span>
        <button onclick="notifMarkAll()"
          style="font-size:.75rem;color:var(--primary);border:none;background:none;
                 cursor:pointer;font-family:'DM Sans',sans-serif">Mark all read</button>
      </div>

      <div id="notifFilterRow"
        style="display:flex;gap:6px;padding:8px 14px;border-bottom:1px solid var(--border);
               overflow-x:auto;flex-wrap:nowrap"></div>

      <div id="notifList" style="max-height:360px;overflow-y:auto"></div>

      <div style="padding:10px;border-top:1px solid var(--border);text-align:center">
        <span style="font-size:.75rem;color:var(--muted)">Showing last 50 notifications</span>
      </div>
    </div>
  </div>
  <!-- ── End Bell ── -->

  <div class="staff-chip"><%= isViewer ? "👁️ VIEWER" : "🧑‍💼 STAFF" %></div>
</div>
  </div>

  <div class="content">

    <!-- ══ PANE: Dashboard ══════════════════════════════════ -->
    <div id="pane-dashboard" class="pane <%= "dashboard".equals(activeTab)?"active":"" %>">
      <div class="welcome">
        <div class="wt">
          <h2>Hello, <em><%= staffName %></em>!</h2>
          <p><%= isViewer
              ? "You have read-only access. View reports and customer info."
              : "Create bills, assign deliveries, and view sales reports." %></p>
        </div>
        <div class="we"><%= isViewer ? "👁️" : "🧑‍💼" %></div>
      </div>

      <div class="stats">
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--green),#80e0a0)"></div>
          <div class="si">🧾</div><div class="sv">28</div><div class="sl">Bills Today</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--amber),var(--gold))"></div>
          <div class="si">💰</div><div class="sv">₹18K</div><div class="sl">Today Revenue</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--teal),#80e0d0)"></div>
          <div class="si">👥</div><div class="sv"><%= customers.size() %></div><div class="sl">Customers</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,#a878d8,#c8a0f0)"></div>
          <div class="si">📦</div><div class="sv"><%= products.size() %></div><div class="sl">Products</div>
        </div>
      </div>

      <!-- Quick Actions only — NO duplicate attendance card here -->
      <div class="st">Quick Actions</div>
      <div class="action-grid">
        <% if (!isViewer) { %>
        <a class="ac" href="billing?action=create">
          <span class="ac-icon">🧾</span>
          <span class="ac-label">New Bill</span>
          <span class="ac-sub">Create invoice</span>
        </a>
        <a class="ac" href="<%= request.getContextPath() %>/adminDelivery?tab=assign">
          <span class="ac-icon">🚚</span>
          <span class="ac-label">Assign Orders</span>
          <span class="ac-sub">Dispatch delivery</span>
        </a>
        <% } %>
        <button class="ac" onclick="switchTab('attendance',this)">
          <span class="ac-icon">🕒</span>
          <span class="ac-label">Attendance</span>
          <span class="ac-sub">Check in / out</span>
        </button>
        <button class="ac" onclick="switchTab('customers',this)">
          <span class="ac-icon">👥</span>
          <span class="ac-label">Customers</span>
          <span class="ac-sub">View list</span>
        </button>
        <button class="ac" onclick="switchTab('bills',this)">
          <span class="ac-icon">📋</span>
          <span class="ac-label">Bill History</span>
          <span class="ac-sub">All invoices</span>
        </button>
        
    <a class="ac" href="<%= request.getContextPath() %>/staffSlotOverview.jsp">
  <span class="ac-icon">📅</span>
  <span class="ac-label">Slot Overview</span>
  <span class="ac-sub">Delivery slots</span>
</a>
<a class="ac" href="staffHelpdesk.jsp">
          <span class="ac-icon">🎧</span>
          <span class="ac-label">Help Desk</span>
          <span class="ac-sub">Staff tickets</span>
        </a>
      </div>
    </div>

    <!-- ══ PANE: Bills ══════════════════════════════════════ -->
    <div id="pane-bills" class="pane">
      <div class="tc">
        <div class="th">
          <div class="th-t">🧾 Bills</div>
          <a href="billing?action=create" class="btn btn-green">+ New Bill</a>
        </div>
        <p style="padding:1.5rem;color:var(--muted);font-size:.88rem;">
          <a href="billing?action=list" style="color:var(--green);font-weight:600;">→ Open full bill management page</a>
          &nbsp;&nbsp;(manage order status, payments, cancellations &amp; print invoices)
        </p>
      </div>
    </div>

    <!-- ══ PANE: Customers ══════════════════════════════════ -->
    <div id="pane-customers" class="pane">
      <div class="tc">
        <div class="th">
          <div class="th-t">👥 Customer List
            <span style="color:var(--muted);font-size:.75rem;font-weight:400">(View Only)</span>
          </div>
        </div>
        <table>
          <thead>
            <tr><th>Name</th><th>Email</th><th>Phone</th><th>Gender</th><th>Status</th></tr>
          </thead>
          <tbody>
            <% for (Customer c : customers) { %>
            <tr>
              <td><span class="av"><%= c.getFirstName().substring(0,1).toUpperCase() %></span><%= c.getFullName() %></td>
              <td><%= c.getEmail()  != null ? c.getEmail()  : "-" %></td>
              <td><%= c.getPhone()  != null ? c.getPhone()  : "-" %></td>
              <td><%= c.getGender() != null ? c.getGender() : "-" %></td>
              <td><span class="badge <%= c.isActive()?"b-active":"b-inactive" %>"><%= c.getStatus().toUpperCase() %></span></td>
            </tr>
            <% } %>
            <% if (customers.isEmpty()) { %>
            <tr><td colspan="5" style="text-align:center;padding:2rem;color:var(--muted)">No customers found.</td></tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ══ PANE: Products ══════════════════════════════════ -->
    <div id="pane-products" class="pane <%= "products".equals(activeTab)?"active":"" %>">
      <div class="tc">
        <div class="th">
          <div class="th-t">📦 Product Catalogue</div>
          <%
            int lowStockCount = 0;
            for (Product pr : products) { if (pr.getQuantity() <= 5) lowStockCount++; }
          %>
          <% if (lowStockCount > 0) { %>
          <span style="background:rgba(224,80,80,.15);color:#e05050;
            border:1px solid rgba(224,80,80,.35);padding:.25rem .75rem;
            border-radius:20px;font-size:.74rem;font-weight:700;">
            ⚠️ <%= lowStockCount %> Low Stock
          </span>
          <% } %>
        </div>
        <div class="filter-bar">
          <div class="search-wrap">
            <span class="s-ico">🔍</span>
            <input type="text" id="prodSearch" placeholder="Search product..." onkeyup="filterProducts()">
          </div>
          <div style="display:flex;gap:8px;flex-wrap:wrap">
            <button class="cat-btn active" onclick="filterByCategory('All',this)">All</button>
            <button class="cat-btn" onclick="filterByCategory('Vegetables',this)">Vegetables</button>
            <button class="cat-btn" onclick="filterByCategory('Fruits',this)">Fruits</button>
            <button class="cat-btn" onclick="filterByCategory('Non-Veg',this)">Non-Veg</button>
            <button class="cat-btn" onclick="filterByCategory('Milk',this)">Milk &amp; Dairy</button>
          </div>
        </div>
        <table id="prodTable">
          <thead>
            <tr><th>Image</th><th>Product Name</th><th>Category</th><th>Price</th><th>Stock</th><th>Unit</th></tr>
          </thead>
          <tbody>
          <%
            for (Product p : products) {
              double qty = p.getQuantity();
              boolean isLow = qty <= 5;
              String rowCls = isLow ? "stock-critical" : "";
              String qtyColor = isLow ? "#e05050" : qty <= 15 ? "#d4872a" : "#2e9e5e";
          %>
            <tr class="product-row <%= rowCls %>" data-category="<%= p.getCategory() %>">
              <td><img src="uploads/food/<%= p.getImagePath() %>"
                   style="width:46px;height:46px;object-fit:cover;border-radius:8px;border:1px solid #eee"
                   onerror="this.style.display='none'"></td>
              <td class="p-name"><%= p.getProductName() %></td>
              <td><span class="cat-badge cat-<%= p.getCategory().replace(" ","-") %>"><%= p.getCategory() %></span></td>
              <td><span class="price-text">₹<%= p.getPrice() %></span></td>
              <td>
                <span style="font-weight:700;color:<%= qtyColor %>"><%= qty %></span>
                <% if (isLow) { %><span style="font-size:.68rem;color:#e05050;margin-left:.3rem;font-weight:600">⚠️ Low</span><% } %>
              </td>
              <td style="color:#888;font-size:.84rem"><%= p.getUnit() != null ? p.getUnit() : "" %></td>
            </tr>
          <% } %>
          <% if (products.isEmpty()) { %>
            <tr><td colspan="6" style="text-align:center;padding:2rem;color:#aaa">No products found.</td></tr>
          <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ══ PANE: Attendance ════════════════════════════════ -->
    <div id="pane-attendance" class="pane">

      <div style="margin-bottom:1.2rem;display:flex;align-items:center;
                  justify-content:space-between;flex-wrap:wrap;gap:.75rem">
        <div class="st" style="margin:0">🕒 My Attendance</div>
        <div style="display:flex;gap:4px;background:#eaf0ef;border:1px solid var(--border);
                    border-radius:10px;padding:4px">
          <button onclick="switchAttTab('daily',this)"   id="my-tab-daily"
            style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;font-weight:600;
                   font-size:12px;background:var(--primary);color:#fff;font-family:'DM Sans',sans-serif">
            Daily
          </button>
          <button onclick="switchAttTab('weekly',this)"  id="my-tab-weekly"
            style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;font-weight:600;
                   font-size:12px;background:transparent;color:var(--muted);font-family:'DM Sans',sans-serif">
            Weekly
          </button>
          <button onclick="switchAttTab('monthly',this)" id="my-tab-monthly"
            style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;font-weight:600;
                   font-size:12px;background:transparent;color:var(--muted);font-family:'DM Sans',sans-serif">
            Monthly
          </button>
        </div>
      </div>



<!-- PRE-BOOKING PANEL -->
<div class="tc" style="margin-bottom:1rem">
  <div class="th">
    <div class="th-t">📅 Shift Schedule</div>
    <button onclick="showPreBookModal()"
      style="padding:5px 14px;border-radius:8px;border:1.5px solid var(--primary);
             background:transparent;color:var(--primary);cursor:pointer;font-size:.78rem;
             font-weight:600;font-family:'DM Sans',sans-serif">+ Pre-book</button>
  </div>
  <div id="shift-panel" style="padding:16px">
    <div style="text-align:center;color:var(--muted);padding:1rem">Loading shift info…</div>
  </div>
  <!-- Upcoming bookings strip -->
  <div id="upcoming-bookings" style="padding:0 16px 16px;display:none">
    <div style="font-size:.75rem;font-weight:700;text-transform:uppercase;
                letter-spacing:.08em;color:var(--muted);margin-bottom:8px">Upcoming shifts</div>
    <div id="upcoming-list" style="display:flex;gap:8px;flex-wrap:wrap"></div>
  </div>
</div>
      <!-- Session control card -->
      <div class="tc" style="margin-bottom:1rem">
        <div class="th">
          <div class="th-t">🕒 Today's Session</div>
          <div id="attendanceStatus" style="font-size:.8rem;font-weight:700;color:var(--primary)">Loading…</div>
        </div>
        <div style="padding:14px 16px;display:flex;gap:.8rem;flex-wrap:wrap">
          <button class="btn" id="checkInBtn"  onclick="attendanceAction('checkin')">✅ Check In</button>
          <button class="btn" id="breakInBtn"  onclick="attendanceAction('breakin')">☕ Break In</button>
          <button class="btn" id="breakOutBtn" onclick="attendanceAction('breakout')">▶ Break Out</button>
          <button class="btn" id="checkOutBtn" onclick="attendanceAction('checkout')">🚪 Check Out</button>
        </div>
        <div style="padding:0 16px 16px;display:grid;
                    grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:.8rem">
          <div class="att-stat">
            <div class="al" style="background:linear-gradient(90deg,var(--teal),#80d4c0)"></div>
            <div class="si">⏱</div>
            <div class="sv" id="workingHours">0h 0m</div>
            <div class="sl">Working Hours</div>
          </div>
          <div class="att-stat">
            <div class="al" style="background:linear-gradient(90deg,var(--amber),var(--gold))"></div>
            <div class="si">☕</div>
            <div class="sv" id="breakMinutes">0</div>
            <div class="sl">Break Minutes</div>
          </div>
          <div class="att-stat">
            <div class="al" style="background:linear-gradient(90deg,var(--green),#80e0a0)"></div>
            <div class="si">📌</div>
            <div class="sv" id="attendanceLabel" style="font-size:1.2rem">—</div>
            <div class="sl">Day Status</div>
          </div>
        </div>
      </div>

      <!-- DAILY view -->
      <div id="my-pane-daily" class="tc">
        <div class="th"><div class="th-t">Last 7 Days</div></div>
        <div style="overflow-x:auto">
          <table>
            <thead><tr>
              <th>Date</th><th>Day</th><th>Check-In</th><th>Check-Out</th>
              <th>Break</th><th>Working Hours</th><th>Status</th>
            </tr></thead>
            <tbody id="my-daily-body">
              <tr><td colspan="7" style="text-align:center;padding:1.5rem;color:var(--muted)">Loading…</td></tr>
            </tbody>
          </table>
        </div>
        <div style="padding:16px">
          <div class="st" style="font-size:.88rem">Today's Break Log</div>
          <table>
            <thead><tr><th>Break Start</th><th>Break End</th><th>Duration</th></tr></thead>
            <tbody id="breakLogBody">
              <tr><td colspan="3" style="text-align:center;color:var(--muted)">No breaks yet</td></tr>
            </tbody>
          </table>
        </div>
      </div>

      <!-- WEEKLY view -->
      <div id="my-pane-weekly" style="display:none">
        <div class="tc">
          <div class="th"><div class="th-t">Last 7 Days — Working Hours</div></div>
          <div style="padding:20px">
            <div id="my-weekly-bars"
              style="display:flex;align-items:flex-end;gap:12px;height:130px;padding:0 8px"></div>
            <div style="display:flex;gap:16px;margin-top:14px;font-size:.75rem;flex-wrap:wrap">
              <span style="color:#27a96c;font-weight:600">● Present/Late</span>
              <span style="color:#f0c040;font-weight:600">● Half Day</span>
              <span style="color:#e05050;font-weight:600">● Absent</span>
            </div>
          </div>
        </div>
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:.9rem;margin-top:1rem">
          <div class="sc"><div class="si">✅</div><div class="sv" id="wk-present">0</div><div class="sl">Days Present</div></div>
          <div class="sc"><div class="si">⏱</div><div class="sv" id="wk-total">0h</div><div class="sl">Total Hours</div></div>
          <div class="sc"><div class="si">📊</div><div class="sv" id="wk-avg">0h</div><div class="sl">Avg / Day</div></div>
          <div class="sc"><div class="si">☕</div><div class="sv" id="wk-break">0h</div><div class="sl">Break Time</div></div>
        </div>
      </div>

      <!-- MONTHLY view -->
      <div id="my-pane-monthly" style="display:none">
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));
                    gap:.9rem;margin-bottom:1.2rem" id="my-monthly-stats"></div>
        <div class="tc">
          <div class="th"><div class="th-t">Full 30-Day Log</div></div>
          <div style="overflow-x:auto">
            <table>
              <thead><tr>
                <th>Date</th><th>Day</th><th>Check-In</th><th>Check-Out</th>
                <th>Break</th><th>Working Hours</th><th>Status</th>
              </tr></thead>
              <tbody id="my-monthly-body">
                <tr><td colspan="7" style="text-align:center;padding:1.5rem;color:var(--muted)">Loading…</td></tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div><!-- /pane-attendance -->
 <div id="pane-leave" class="pane">

      <!-- ── Header row ── -->
      <div style="display:flex;align-items:center;justify-content:space-between;
                  flex-wrap:wrap;gap:.75rem;margin-bottom:1.3rem">
        <div class="st" style="margin:0">🗓️ Leave Management</div>
        <button class="leave-apply-btn" onclick="openLeaveModal()">
          ＋ Apply for Leave
        </button>
      </div>

      <!-- ── Status filter chips ── -->
      <div style="display:flex;gap:.5rem;flex-wrap:wrap;margin-bottom:1.2rem">
        <button class="leave-filter-btn active" data-filter="ALL"
          onclick="setLeaveFilter('ALL',this)">All</button>
        <button class="leave-filter-btn" data-filter="PENDING"
          onclick="setLeaveFilter('PENDING',this)">⏳ Pending</button>
        <button class="leave-filter-btn" data-filter="APPROVED"
          onclick="setLeaveFilter('APPROVED',this)">✅ Approved</button>
        <button class="leave-filter-btn" data-filter="REJECTED"
          onclick="setLeaveFilter('REJECTED',this)">❌ Rejected</button>
      </div>

      <!-- ── Stats row ── -->
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));
                  gap:.85rem;margin-bottom:1.4rem" id="leave-stats-row">
        <!-- rendered by JS -->
      </div>

      <!-- ── Leave history table ── -->
      <div class="tc" id="leave-history-card">
        <div class="th">
          <div class="th-t">📋 My Leave History</div>
          <div id="leave-count-badge"
            style="font-size:.75rem;color:var(--muted)">Loading…</div>
        </div>
        <div style="overflow-x:auto">
          <table id="leave-history-table">
            <thead>
              <tr>
                <th>#</th>
                <th>Leave Type</th>
                <th>From</th>
                <th>To</th>
                <th>Days</th>
                <th>Reason</th>
                <th>Applied On</th>
                <th>Status</th>
                <th>Admin Note</th>
              </tr>
            </thead>
            <tbody id="leave-history-body">
              <tr>
                <td colspan="9" style="text-align:center;padding:2rem;color:var(--muted)">
                  Loading…
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

    </div>
  </div><!-- end .content -->
</div><!-- end .main -->
<!-- PRE-BOOK MODAL -->
<div id="preBookModal"
  style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.45);
         z-index:999;align-items:center;justify-content:center">
  <div style="background:#fff;border-radius:16px;padding:1.75rem;width:380px;
              max-width:95vw;box-shadow:0 8px 40px rgba(0,0,0,0.2)">
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:1.2rem">
      <div style="font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--text)">
        Pre-book a Shift
      </div>
      <button onclick="closePreBookModal()"
        style="background:none;border:none;font-size:1.2rem;cursor:pointer;color:var(--muted)">✕</button>
    </div>
    <div style="margin-bottom:1rem">
      <label style="font-size:.8rem;font-weight:600;color:var(--text2);display:block;margin-bottom:5px">
        Date
      </label>
      <input type="date" id="pb-date"
        style="width:100%;padding:.55rem .9rem;border:1.5px solid var(--border);
               border-radius:9px;font-family:'DM Sans',sans-serif;font-size:.9rem;
               color:var(--text);outline:none">
    </div>
    <div style="margin-bottom:1.4rem">
      <label style="font-size:.8rem;font-weight:600;color:var(--text2);display:block;margin-bottom:8px">
        Shift
      </label>
      <div style="display:flex;flex-direction:column;gap:8px" id="pb-shift-options">
        <!-- rendered by JS -->
      </div>
    </div>
    <div style="display:flex;gap:.75rem">
      <button onclick="closePreBookModal()"
        style="flex:1;padding:.6rem;border-radius:9px;border:1.5px solid var(--border);
               background:transparent;color:var(--muted);cursor:pointer;
               font-family:'DM Sans',sans-serif;font-size:.88rem">Cancel</button>
      <button onclick="submitPreBook()"
        style="flex:2;padding:.6rem;border-radius:9px;border:none;
               background:var(--primary);color:#fff;cursor:pointer;font-weight:700;
               font-family:'DM Sans',sans-serif;font-size:.88rem">Confirm Booking</button>
    </div>
  </div>
</div>
<div id="leaveApplyModal"
  style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.5);
         z-index:1000;align-items:center;justify-content:center;padding:1rem">
  <div class="leave-modal-box">

    <!-- header -->
    <div class="leave-modal-header">
      <div>
        <div class="leave-modal-title">🗓️ Apply for Leave</div>
        <div class="leave-modal-sub">Fill in the details below and submit your request</div>
      </div>
      <button onclick="closeLeaveModal()" class="leave-modal-close">✕</button>
    </div>

    <div style="padding:1.5rem">

      <!-- Leave Type -->
      <div class="leave-fg">
        <label class="leave-fl">Leave Type <span style="color:var(--red)">*</span></label>
        <div class="leave-type-grid" id="leave-type-grid">
          <button class="leave-type-btn" data-type="SICK"      onclick="selectLeaveType(this)">
            <span>🤒</span><span>Sick Leave</span>
          </button>
          <button class="leave-type-btn" data-type="CASUAL"    onclick="selectLeaveType(this)">
            <span>🌴</span><span>Casual Leave</span>
          </button>
          <button class="leave-type-btn" data-type="EARNED"    onclick="selectLeaveType(this)">
            <span>⭐</span><span>Earned Leave</span>
          </button>
          <button class="leave-type-btn" data-type="EMERGENCY" onclick="selectLeaveType(this)">
            <span>🚨</span><span>Emergency</span>
          </button>
          <button class="leave-type-btn" data-type="OTHER"     onclick="selectLeaveType(this)">
            <span>📋</span><span>Other</span>
          </button>
        </div>
        <input type="hidden" id="apply-leave-type">
      </div>

      <!-- Date range -->
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:.9rem">
        <div class="leave-fg">
          <label class="leave-fl">From Date <span style="color:var(--red)">*</span></label>
          <input type="date" id="apply-from-date" class="leave-fi"
            onchange="recalcDays()">
        </div>
        <div class="leave-fg">
          <label class="leave-fl">To Date <span style="color:var(--red)">*</span></label>
          <input type="date" id="apply-to-date" class="leave-fi"
            onchange="recalcDays()">
        </div>
      </div>

      <!-- Day count pill -->
      <div id="leave-day-pill" style="display:none;margin-bottom:1rem">
        <span class="leave-day-count-pill" id="leave-day-count-text">0 day(s)</span>
      </div>

      <!-- Reason -->
      <div class="leave-fg">
        <label class="leave-fl">Reason <span style="color:var(--red)">*</span></label>
        <textarea id="apply-reason" class="leave-fi" rows="3"
          placeholder="Please describe the reason for your leave request…"
          style="resize:vertical;min-height:80px"></textarea>
      </div>

      <!-- Submit -->
      <div style="display:flex;gap:.75rem;margin-top:1.2rem">
        <button onclick="closeLeaveModal()"
          style="flex:1;padding:.65rem;border-radius:9px;border:1.5px solid var(--border);
                 background:transparent;color:var(--muted);cursor:pointer;
                 font-family:'DM Sans',sans-serif;font-size:.88rem">Cancel</button>
        <button onclick="submitLeave()"
          style="flex:2;padding:.65rem;border-radius:9px;border:none;
                 background:var(--primary);color:#fff;cursor:pointer;font-weight:700;
                 font-family:'DM Sans',sans-serif;font-size:.88rem;
                 box-shadow:0 3px 12px rgba(10,126,116,0.35);transition:opacity .2s"
          onmouseover="this.style.opacity='.85'" onmouseout="this.style.opacity='1'">
          📤 Submit Leave Request
        </button>
      </div>
    </div>

  </div>
</div>
<script>
// ════════════════════════════════════════════════════════
// CLOCK
// ════════════════════════════════════════════════════════
function tick() {
  var n = new Date();
  document.getElementById('clk').textContent =
    n.toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' }) + ' · ' +
    n.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' });
}
tick();
setInterval(tick, 30000);

// ════════════════════════════════════════════════════════
// TAB SWITCHING
// ════════════════════════════════════════════════════════
function switchTab(name, el) {
  document.querySelectorAll('.pane').forEach(function (p) { p.classList.remove('active'); });
  document.querySelectorAll('.nav-a').forEach(function (a) { a.classList.remove('active'); });
  var p = document.getElementById('pane-' + name);
  if (p) p.classList.add('active');
  if (el) el.classList.add('active');
  if (name === 'attendance') {
    loadAttendanceStatus();
    loadBreakLogs();
    loadAttendance();
    loadMyShift();
    loadUpcomingBookings();
  }
}

// ════════════════════════════════════════════════════════
// PRODUCT FILTERS
// ════════════════════════════════════════════════════════
var selectedCategory = 'All';
function filterByCategory(category, btn) {
  document.querySelectorAll('.cat-btn').forEach(function (b) { b.classList.remove('active'); });
  btn.classList.add('active');
  selectedCategory = category;
  filterProducts();
}
function filterProducts() {
  var searchText = document.getElementById('prodSearch').value.toLowerCase();
  document.querySelectorAll('.product-row').forEach(function (row) {
    var matchCat  = selectedCategory === 'All' || row.dataset.category === selectedCategory;
    var matchName = row.querySelector('.p-name').textContent.toLowerCase().includes(searchText);
    row.style.display = matchCat && matchName ? '' : 'none';
  });
}

//════════════════════════════════════════════════════════
//TOPBAR STATUS CHIP
//════════════════════════════════════════════════════════
function updateTopbarStatus(state) {
var chip = document.getElementById('topbar-status');
if (!chip) return;
chip.className = 'status-chip';
if (state === 'WORKING') {
 chip.classList.add('working');
 chip.textContent = '🟢 Working';
} else if (state === 'ON_BREAK') {
 chip.classList.add('break');
 chip.textContent = '☕ On Break';
} else if (state === 'PUNCHED_OUT') {
 chip.classList.add('out');
 chip.textContent = '🔴 Checked Out';
} else {
 chip.classList.add('offline');
 chip.textContent = '⭘ Offline';
}
}

//════════════════════════════════════════════════════════
//BUTTON STATE MANAGER
//════════════════════════════════════════════════════════
function applyButtonState(state) {
var ci = document.getElementById('checkInBtn');
var bi = document.getElementById('breakInBtn');
var bo = document.getElementById('breakOutBtn');
var co = document.getElementById('checkOutBtn');

[ci, bi, bo, co].forEach(function (b) { if (b) b.classList.remove('btn-active'); });

if (state === 'NOT_IN') {
 if (ci) { ci.disabled = false; ci.title = ''; }
 if (bi) { bi.disabled = true; }
 if (bo) { bo.disabled = true; }
 if (co) { co.disabled = true; }
} else if (state === 'WORKING') {
 if (ci) { ci.disabled = true; }
 if (bi) { bi.disabled = false; bi.classList.add('btn-active'); }
 if (bo) { bo.disabled = true; }
 if (co) { co.disabled = false; co.classList.add('btn-active'); }
} else if (state === 'ON_BREAK') {
 if (ci) { ci.disabled = true; }
 if (bi) { bi.disabled = true; }
 if (bo) { bo.disabled = false; bo.classList.add('btn-active'); }
 if (co) { co.disabled = true; }
} else if (state === 'PUNCHED_OUT') {
 [ci, bi, bo, co].forEach(function (b) { if (b) b.disabled = true; });
}
}

//════════════════════════════════════════════════════════
//ATTENDANCE ACTIONS (check-in / break / check-out)
//════════════════════════════════════════════════════════
async function attendanceAction(action) {
try {
 var r = await fetch('AttendanceServlet?action=' + action, { method: 'POST' });
 var d = await r.json();

 if (d.needsShift) {
   var sp = document.getElementById('shift-panel');
   if (sp) sp.scrollIntoView({ behavior: 'smooth' });
   alert(d.message || 'Please select a shift first');
   loadMyShift();
   return;
 }

 if (d.breakLimitReached) {
   alert(d.message || 'Maximum 2 breaks per shift reached');
   return;
 }

 if (!d.success) {
   alert(d.message || 'Action failed');
   return;
 }

 alert(d.message);
 await loadAttendanceStatus();
 loadBreakLogs();
 loadAttendance();
 if (action === 'checkin') loadMyShift();
} catch (e) { alert('Attendance action failed'); }
}

//════════════════════════════════════════════════════════
//LOAD ATTENDANCE STATUS (topbar + buttons + stats)
//Tracks previous state to detect auto-checkout and refresh
//════════════════════════════════════════════════════════
var _prevAttState = null;   // tracks last known state for change detection

async function loadAttendanceStatus() {
try {
 var r    = await fetch('AttendanceServlet?action=status');
 var data = await r.json();

 var statusEl = document.getElementById('attendanceStatus');

 // ── Not checked in ────────────────────────────────
 if (!data.checkedIn) {
   // If we were previously working/on-break and now NOT_IN,
   // it means auto-checkout fired — refresh everything
   if (_prevAttState && _prevAttState !== 'NOT_IN' && _prevAttState !== 'PUNCHED_OUT') {
     _refreshAfterAutoCheckout();
   }
   _prevAttState = 'NOT_IN';

   if (statusEl) statusEl.innerHTML = '⭘ Not Checked In';
   applyButtonState('NOT_IN');
   updateTopbarStatus('NOT_IN');

   if (_myShiftData && !_myShiftData.hasShift) {
     var ci = document.getElementById('checkInBtn');
     if (ci) { ci.disabled = true; ci.title = 'Please select a shift first'; }
   }

   setDisplayedStats(0, 0, '—', 0);
   return;
 }

 // ── Build break-count chip ────────────────────────
 var breakCount      = data.breakCount      !== undefined ? data.breakCount      : 0;
 var remainingBreaks = data.remainingBreaks !== undefined ? data.remainingBreaks : Math.max(0, 2 - breakCount);
 var bColor = remainingBreaks === 0 ? '#e05050' : remainingBreaks === 1 ? '#d4872a' : '#27a96c';
 var breakChip =
   ' <span style="font-size:.72rem;font-weight:700;padding:.15rem .5rem;border-radius:20px;'
   + 'background:' + bColor + '22;color:' + bColor + ';border:1px solid ' + bColor + '44">'
   + remainingBreaks + ' break' + (remainingBreaks !== 1 ? 's' : '') + ' left</span>';

 // ── State-specific UI ─────────────────────────────
 if (data.checkedOut) {
   // Detect transition into PUNCHED_OUT (could be auto-checkout)
   if (_prevAttState && _prevAttState !== 'PUNCHED_OUT') {
     _refreshAfterAutoCheckout();
   }
   _prevAttState = 'PUNCHED_OUT';

   if (statusEl) statusEl.innerHTML = '✅ Checked Out';
   applyButtonState('PUNCHED_OUT');
   updateTopbarStatus('PUNCHED_OUT');

 } else if (data.inBreak) {
   _prevAttState = 'ON_BREAK';
   if (statusEl) statusEl.innerHTML = '☕ On Break' + breakChip;
   applyButtonState('ON_BREAK');
   updateTopbarStatus('ON_BREAK');

 } else {
   _prevAttState = 'WORKING';
   if (statusEl) statusEl.innerHTML = '🟢 Working' + breakChip;
   applyButtonState('WORKING');
   updateTopbarStatus('WORKING');

   if (remainingBreaks === 0) {
     var bi = document.getElementById('breakInBtn');
     if (bi) {
       bi.disabled = true;
       bi.classList.remove('btn-active');
       bi.title = 'Maximum 2 breaks per shift reached';
     }
   }
 }

 setDisplayedStats(data.netMin || 0, data.breakMin || 0, data.status || 'PRESENT', remainingBreaks);

} catch (e) { console.error('loadAttendanceStatus error', e); }
}

//Called when we detect the state transitioned to checked-out/not-in
//without the user clicking a button (i.e. auto-checkout happened)
function _refreshAfterAutoCheckout() {
console.log('[Attendance] Auto-checkout detected — refreshing history & shift panel');
// Only reload heavy data if the attendance pane is currently visible
var attPane = document.getElementById('pane-attendance');
if (attPane && attPane.classList.contains('active')) {
 loadAttendance();
 loadBreakLogs();
 loadMyShift();
 loadUpcomingBookings();
}
}

//════════════════════════════════════════════════════════
//DISPLAY STATS CARDS
//════════════════════════════════════════════════════════
function setDisplayedStats(netMin, breakMin, status, remainingBreaks) {
var wh = document.getElementById('workingHours');
var bm = document.getElementById('breakMinutes');
var al = document.getElementById('attendanceLabel');
var br = document.getElementById('breaksRemaining');

if (wh) wh.textContent = Math.floor(netMin / 60) + 'h ' + (netMin % 60) + 'm';
if (bm) bm.textContent = breakMin + 'm';
if (al) al.textContent = statusLabel(status);

if (br) {
 if (remainingBreaks === undefined || remainingBreaks === null) {
   br.textContent = '—';
 } else {
   br.textContent = remainingBreaks + ' / 2';
   br.style.color = remainingBreaks === 0 ? '#e05050'
                  : remainingBreaks === 1 ? '#d4872a' : '#27a96c';
 }
}
}

//════════════════════════════════════════════════════════
//BOOT: run on page load
//════════════════════════════════════════════════════════

// Always update topbar status on load
loadAttendanceStatus();
loadMyLeaves();

// ── Read ?tab= from URL and activate it on page load ──────────────
(function() {
    var urlParams = new URLSearchParams(window.location.search);
    var tabParam  = urlParams.get('tab');
    if (tabParam) {
        var navBtn = document.querySelector('.nav-a[onclick*="switchTab(\'' + tabParam + '\'"]');
        switchTab(tabParam, navBtn || document.createElement('button'));
    }
})();

// If attendance pane is the active tab on load, populate everything
if (document.getElementById('pane-attendance') &&
    document.getElementById('pane-attendance').classList.contains('active')) {
    loadBreakLogs();
    loadAttendance();
    loadMyShift();
    loadUpcomingBookings();
}

//Auto-refresh topbar status every 60 seconds
//(also detects auto-checkout and triggers history refresh if needed)
setInterval(loadAttendanceStatus, 60000);

//════════════════════════════════════════════════════════
//SHIFT METADATA
//════════════════════════════════════════════════════════
var SHIFT_META = [
{ id:1, name:'Morning (6 AM – 2 PM)',   range:'6:00 AM – 2:00 PM',  late:'Late after 6:10 AM',  col:'#0a7e74', bg:'#e8f5f3', bufferEnd:'6:10 AM',  end:'2:00 PM'  },
{ id:2, name:'Evening (2 PM – 10 PM)',  range:'2:00 PM – 10:00 PM', late:'Late after 2:10 PM',  col:'#7c5cbf', bg:'#ede8f8', bufferEnd:'2:10 PM',  end:'10:00 PM' },
{ id:3, name:'Night (10 PM – 6 AM)',    range:'10:00 PM – 6:00 AM', late:'Late after 10:10 PM', col:'#185fa5', bg:'#e8f0fb', bufferEnd:'10:10 PM', end:'6:00 AM'  }
];

//════════════════════════════════════════════════════════
//SHIFT PANEL — load, render, select
//════════════════════════════════════════════════════════
var _myShiftData = null;

async function loadMyShift() {
try {
 var r = await fetch('ShiftBookingServlet?action=myShift', { cache:'no-store' });
 var d = await r.json();
 _myShiftData = d;
 renderShiftPanel(d);
} catch(e) { console.error('loadMyShift error', e); }
}

function renderShiftPanel(d) {
var wrap = document.getElementById('shift-panel');
if (!wrap) return;
var checkedIn = d.checkedIn === true;

if (!d.hasShift) {
 renderShiftSelector(d.allShifts || []);
 var ci = document.getElementById('checkInBtn');
 if (ci) { ci.disabled = true; ci.title = 'Please select a shift first'; }
 return;
}

var sid = d.shiftId;
if (sid === 0) {
 wrap.innerHTML =
   '<div style="background:#fff8e6;border:1px solid #f0d080;border-radius:10px;padding:14px">'
   + '<div style="font-weight:700;color:#7a5400">⚠️ Shift not recorded</div>'
   + '<div style="font-size:.8rem;color:#7a5400;margin-top:4px">'
   + 'You are checked in but no shift was selected. Contact admin if this is incorrect.</div>'
   + '</div>';
 return;
}

var m = SHIFT_META[sid - 1];
wrap.innerHTML =
 '<div style="background:' + m.bg + ';border:1.5px solid ' + m.col + '55;border-radius:12px;padding:16px">'
 + '<div style="display:flex;align-items:flex-start;justify-content:space-between;flex-wrap:wrap;gap:8px">'
 + '<div>'
 + '<div style="font-size:.7rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:' + m.col + ';margin-bottom:4px">YOUR SHIFT TODAY</div>'
 + '<div style="font-size:1.1rem;font-weight:700;color:' + m.col + '">' + m.name + '</div>'
 + '<div style="font-size:.78rem;color:#555;margin-top:4px">Late if check-in after <strong>' + m.bufferEnd + '</strong> &nbsp;|&nbsp; Ends <strong>' + m.end + '</strong></div>'
 + (checkedIn
     ? '<div style="color:#185fa5;font-size:.8rem;margin-top:6px;font-weight:600">✅ Checked in — shift locked. Auto-checkout at ' + m.end + '</div>'
     : '<div style="color:#27a96c;font-size:.8rem;margin-top:6px;font-weight:600">✓ You can check in now</div>')
 + '</div>'
 + (checkedIn
     ? '<span style="font-size:.74rem;color:var(--muted)">🔒 Locked after check-in</span>'
     : '<button onclick="showShiftSelector()" style="border:1.5px solid ' + m.col + ';border-radius:8px;padding:6px 14px;background:transparent;color:' + m.col + ';cursor:pointer;font-size:.78rem;font-weight:600;font-family:\'DM Sans\',sans-serif">✏️ Change</button>')
 + '</div></div>';
}

function renderShiftSelector(shifts) {
var wrap = document.getElementById('shift-panel');
if (!wrap) return;

function isSelectable(m) {
 var now    = new Date();
 var nowMin = now.getHours() * 60 + now.getMinutes();
 if (m.id === 1) return nowMin >= 6*60 && nowMin < 14*60;
 if (m.id === 2) return nowMin >= 14*60 && nowMin < 22*60;
 if (m.id === 3) return nowMin >= 22*60 || nowMin < 6*60;
 return false;
}

var html =
 '<div style="background:#fff8e6;border:1px solid #f0d080;border-radius:10px;padding:12px 14px;margin-bottom:12px">'
 + '<div style="font-weight:700;color:#7a5400;margin-bottom:3px">⚙️ Select your shift for today</div>'
 + '<div style="font-size:.8rem;color:#7a5400">Select the shift you are working today. Only the currently active shift window is available.</div>'
 + '</div>'
 + '<div style="font-size:.8rem;font-weight:600;color:var(--primary);margin-bottom:10px" id="shift-live-clock"></div>'
 + '<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:10px">';

(shifts.length ? shifts : SHIFT_META).forEach(function(shift) {
 var idx       = (shift.shiftId || shift.id) - 1;
 var m         = SHIFT_META[idx] || SHIFT_META[0];
 var canSelect = isSelectable(m);
 html +=
   '<button onclick="' + (canSelect ? 'selectShift(' + m.id + ')' : 'void(0)') + '" '
   + 'style="border:2px solid ' + (canSelect ? m.col : '#dde8e6') + ';border-radius:12px;'
   + 'padding:14px 16px;background:' + (canSelect ? m.bg : '#f4f6f5') + ';'
   + 'cursor:' + (canSelect ? 'pointer' : 'not-allowed') + ';text-align:left;width:100%;'
   + 'font-family:\'DM Sans\',sans-serif;transition:all .2s;opacity:' + (canSelect ? '1' : '.5') + '">'
   + '<div style="font-weight:700;color:' + (canSelect ? m.col : '#aaa') + ';font-size:.9rem">' + m.name + '</div>'
   + '<div style="font-size:.72rem;color:#555;margin-top:4px">' + m.range + '</div>'
   + '<div style="font-size:.7rem;margin-top:4px;font-weight:600;color:' + (canSelect ? '#27a96c' : '#aaa') + '">'
     + (canSelect ? '✅ Select this shift' : '🔒 Not your shift window') + '</div>'
   + '<div style="font-size:.68rem;color:#d4872a;margin-top:2px">' + m.late + '</div>'
   + '</button>';
});

html += '</div>';
wrap.innerHTML = html;
startShiftLiveClock();

clearInterval(window._shiftSelectorRefresh);
window._shiftSelectorRefresh = setInterval(function() {
 if (document.getElementById('shift-panel')) renderShiftSelector(shifts);
 else clearInterval(window._shiftSelectorRefresh);
}, 60000);
}

var _shiftClockTimer = null;
function startShiftLiveClock() {
clearInterval(_shiftClockTimer);
_shiftClockTimer = setInterval(function() {
 var el = document.getElementById('shift-live-clock');
 if (!el) { clearInterval(_shiftClockTimer); return; }
 el.textContent = '🕐 Current time: ' + new Date().toLocaleTimeString('en-IN', { hour:'2-digit', minute:'2-digit', second:'2-digit' });
}, 1000);
var el = document.getElementById('shift-live-clock');
if (el) el.textContent = '🕐 Current time: ' + new Date().toLocaleTimeString('en-IN', { hour:'2-digit', minute:'2-digit', second:'2-digit' });
}

function showShiftSelector() { renderShiftSelector(SHIFT_META); }

async function selectShift(shiftId) {
try {
 var r = await fetch('ShiftBookingServlet?action=select&shiftId=' + shiftId, { method:'POST' });
 var d = await r.json();
 if (d.success) {
   var ci = document.getElementById('checkInBtn');
   if (ci) { ci.disabled = false; ci.title = ''; }
   loadMyShift();
 } else { alert(d.message || 'Could not select shift'); }
} catch(e) { alert('Selection failed: ' + e.message); }
}

//════════════════════════════════════════════════════════
//PRE-BOOKING — upcoming strip
//════════════════════════════════════════════════════════
async function loadUpcomingBookings() {
try {
 var r = await fetch('ShiftBookingServlet?action=myBookings', { cache:'no-store' });
 var d = await r.json();
 if (!d.success || !d.bookings) return;
 var strip = document.getElementById('upcoming-bookings');
 var list  = document.getElementById('upcoming-list');
 if (!strip || !list) return;
 var today  = new Date().toISOString().split('T')[0];
 var future = d.bookings.filter(function(b) { return b.date > today; });
 if (!future.length) { strip.style.display = 'none'; return; }
 strip.style.display = 'block';
 var html = '';
 future.forEach(function(b) {
   var m     = SHIFT_META[b.shiftId - 1];
   var label = new Date(b.date + 'T12:00:00').toLocaleDateString('en-IN', { weekday:'short', day:'2-digit', month:'short' });
   html +=
     '<div style="background:' + m.bg + ';border:1px solid ' + m.col + '55;border-radius:8px;padding:6px 10px;display:flex;align-items:center;gap:8px">'
     + '<div>'
     + '<div style="font-size:.72rem;font-weight:700;color:' + m.col + '">' + label + '</div>'
     + '<div style="font-size:.68rem;color:#666">' + m.range + '</div>'
     + '</div>'
     + '<button onclick="cancelPreBook(\'' + b.date + '\')" style="margin-left:6px;background:none;border:none;color:#e05050;cursor:pointer;font-size:.8rem;font-weight:700;padding:2px 4px" title="Cancel booking">✕</button>'
     + '</div>';
 });
 list.innerHTML = html;
} catch(e) { console.error('loadUpcomingBookings', e); }
}

async function cancelPreBook(date) {
if (!confirm('Cancel booking for ' + date + '?')) return;
try {
 var r = await fetch('ShiftBookingServlet?action=cancelBooking&date=' + date, { method:'POST' });
 var d = await r.json();
 alert(d.message);
 loadMyShift();
 loadUpcomingBookings();
} catch(e) { alert('Error: ' + e.message); }
}

//════════════════════════════════════════════════════════
//PRE-BOOK MODAL
//════════════════════════════════════════════════════════
function showPreBookModal() {
var today = new Date();
var maxD  = new Date(); maxD.setDate(today.getDate() + 14);
var fmt   = function(d) { return d.toISOString().split('T')[0]; };
var dateEl = document.getElementById('pb-date');
if (dateEl) { dateEl.min = fmt(today); dateEl.max = fmt(maxD); dateEl.value = fmt(today); }
var opts = document.getElementById('pb-shift-options');
if (opts) {
 var html = '';
 SHIFT_META.forEach(function(m) {
   html +=
     '<label style="display:flex;align-items:center;gap:10px;padding:10px 14px;border:1.5px solid ' + m.col + '44;border-radius:10px;cursor:pointer;background:' + m.bg + '">'
     + '<input type="radio" name="pb-shift" value="' + m.id + '" style="accent-color:' + m.col + '">'
     + '<div><div style="font-weight:700;color:' + m.col + ';font-size:.88rem">' + m.name + '</div>'
     + '<div style="font-size:.72rem;color:#555">' + m.range + '</div></div></label>';
 });
 opts.innerHTML = html;
}
var modal = document.getElementById('preBookModal');
if (modal) modal.style.display = 'flex';
}

function closePreBookModal() {
var modal = document.getElementById('preBookModal');
if (modal) modal.style.display = 'none';
}

async function submitPreBook() {
var dateEl = document.getElementById('pb-date');
var radio  = document.querySelector('input[name="pb-shift"]:checked');
if (!dateEl || !dateEl.value) { alert('Please select a date');  return; }
if (!radio)                   { alert('Please select a shift'); return; }
try {
 var r = await fetch('ShiftBookingServlet?action=preBook&date=' + dateEl.value + '&shiftId=' + radio.value, { method:'POST' });
 var d = await r.json();
 if (d.success) { closePreBookModal(); loadMyShift(); loadUpcomingBookings(); alert(d.message); }
 else           { alert(d.message || 'Pre-booking failed'); }
} catch(e) { alert('Error: ' + e.message); }
}

//════════════════════════════════════════════════════════
//ATTENDANCE TABS
//════════════════════════════════════════════════════════
var _myAttTab  = 'daily';
var _myAllRows = [];

function switchAttTab(tab, btn) {
_myAttTab = tab;
['daily','weekly','monthly'].forEach(function(t) {
 var b = document.getElementById('my-tab-' + t);
 var p = document.getElementById('my-pane-' + t);
 if (!b || !p) return;
 if (t === tab) { b.style.background = 'var(--primary)'; b.style.color = '#fff'; p.style.display = ''; }
 else           { b.style.background = 'transparent';    b.style.color = 'var(--muted)'; p.style.display = 'none'; }
});
renderMyTab(tab, _myAllRows);
}

function renderMyTab(tab, rows) {
if      (tab === 'daily')   { renderMyTable('my-daily-body', rows.slice(0,7)); }
else if (tab === 'weekly')  { renderWeeklyChart(rows.slice(0,7)); renderWeeklyStats(rows.slice(0,7)); }
else if (tab === 'monthly') { renderMonthlyStats(rows); renderMyTable('my-monthly-body', rows); }
}

//════════════════════════════════════════════════════════
//STATUS BADGE HELPERS
//════════════════════════════════════════════════════════
function statusStyle(s) {
if (!s)                    return 'background:#eee;color:#555';
if (s==='PRESENT')         return 'background:#d4edda;color:#155724;border:1px solid #b8dfc5';
if (s==='LATE_PRESENT')    return 'background:#e8f4d4;color:#3a5c12;border:1px solid #c3e6a0';
if (s==='HALF_DAY')        return 'background:#fff3cd;color:#856404;border:1px solid #ffeaa7';
if (s==='LATE_HALF_DAY')   return 'background:#fff3cd;color:#856404;border:1px solid #ffeaa7';
if (s==='ABSENT')          return 'background:#f8d7da;color:#721c24;border:1px solid #f1aeb5';
if (s==='LATE_ABSENT')     return 'background:#f8d7da;color:#721c24;border:1px solid #f1aeb5';
return 'background:#eee;color:#555';
}

function statusLabel(s) {
if (!s) return '—';
var map = { PRESENT:'Present', LATE_PRESENT:'Late Present', HALF_DAY:'Half Day', LATE_HALF_DAY:'Late Half Day', ABSENT:'Absent', LATE_ABSENT:'Late Absent' };
return map[s] || s.replace(/_/g,' ');
}

//════════════════════════════════════════════════════════
//RENDER TABLE (daily & monthly)
//════════════════════════════════════════════════════════
function renderMyTable(tbodyId, rows) {
var tbody = document.getElementById(tbodyId);
if (!tbody) return;
if (!rows.length) {
 tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:1.5rem;color:var(--muted)">No records</td></tr>';
 return;
}
var DAYS = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
var html = '';
rows.forEach(function(row) {
 var dayName = row.date ? DAYS[new Date(row.date).getDay()] : '—';
 var st      = row.status || 'ABSENT';
 var badge   = '<span style="padding:.2rem .6rem;border-radius:20px;font-size:.7rem;font-weight:700;' + statusStyle(st) + '">' + statusLabel(st) + '</span>';
 html +=
   '<tr>'
   + '<td style="font-family:monospace">' + (row.date || '—') + '</td>'
   + '<td style="color:var(--muted)">' + dayName + '</td>'
   + '<td style="color:var(--green);font-weight:600;font-family:monospace">'   + (row.punchIn  || '—') + '</td>'
   + '<td style="color:var(--red);font-weight:600;font-family:monospace">'     + (row.punchOut || '—') + '</td>'
   + '<td style="font-family:monospace">'                                        + (row.breakMin ? row.breakMin + 'm' : '—') + '</td>'
   + '<td style="font-weight:700;color:var(--primary);font-family:monospace">' + (row.workHours || '—') + '</td>'
   + '<td>' + badge + '</td>'
   + '</tr>';
});
tbody.innerHTML = html;
}

//════════════════════════════════════════════════════════
//WEEKLY CHART & STATS
//════════════════════════════════════════════════════════
function parseWorkMin(workHours) {
if (!workHours) return 0;
var m = workHours.match(/(\d+)h\s*(\d+)m/);
return m ? parseInt(m[1])*60 + parseInt(m[2]) : 0;
}

function barColor(status) {
if (!status) return '#e05050';
if (status==='PRESENT'||status==='LATE_PRESENT') return '#0a7e74';
if (status==='HALF_DAY'||status==='LATE_HALF_DAY') return '#d97706';
return '#e05050';
}

function renderWeeklyChart(rows) {
var container = document.getElementById('my-weekly-bars');
if (!container) return;
var vals = rows.map(function(r) { return parseWorkMin(r.workHours); });
var MAX  = Math.max.apply(null, vals.concat([480]));
var html = '';
rows.forEach(function(row) {
 var min   = parseWorkMin(row.workHours);
 var barH  = Math.max(4, Math.round((min/MAX)*90));
 var col   = barColor(row.status);
 var label = row.date ? new Date(row.date).toLocaleDateString('en-IN',{weekday:'short'}) : '—';
 var val   = min ? Math.floor(min/60)+'h'+(min%60)+'m' : '—';
 html +=
   '<div style="flex:1;display:flex;flex-direction:column;align-items:center;gap:5px">'
   + '<div style="font-size:10px;color:#555;font-family:monospace">' + val + '</div>'
   + '<div style="width:100%;height:' + barH + 'px;background:' + col + ';border-radius:4px 4px 0 0"></div>'
   + '<div style="font-size:10px;color:#888">' + label + '</div>'
   + '</div>';
});
container.innerHTML = html;
}

function renderWeeklyStats(rows) {
var totalMin = rows.reduce(function(s,r){ return s+parseWorkMin(r.workHours); },0);
var totalBrk = rows.reduce(function(s,r){ return s+(parseInt(r.breakMin)||0); },0);
var present  = rows.filter(function(r){ return r.status==='PRESENT'||r.status==='LATE_PRESENT'; }).length;
var wDays    = rows.filter(function(r){ return parseWorkMin(r.workHours)>0; });
var avgMin   = wDays.length ? Math.round(totalMin/wDays.length) : 0;
var el;
el=document.getElementById('wk-present'); if(el) el.textContent=present;
el=document.getElementById('wk-total');   if(el) el.textContent=Math.floor(totalMin/60)+'h';
el=document.getElementById('wk-avg');     if(el) el.textContent=Math.floor(avgMin/60)+'h';
el=document.getElementById('wk-break');   if(el) el.textContent=Math.floor(totalBrk/60)+'h';
}

//════════════════════════════════════════════════════════
//MONTHLY STATS TILES
//════════════════════════════════════════════════════════
function renderMonthlyStats(rows) {
var totalMin = rows.reduce(function(s,r){ return s+parseWorkMin(r.workHours); },0);
var totalBrk = rows.reduce(function(s,r){ return s+(parseInt(r.breakMin)||0); },0);
var present  = rows.filter(function(r){ return r.status==='PRESENT'; }).length;
var lateP    = rows.filter(function(r){ return r.status==='LATE_PRESENT'; }).length;
var absent   = rows.filter(function(r){ return r.status==='ABSENT'||r.status==='LATE_ABSENT'; }).length;
var half     = rows.filter(function(r){ return r.status==='HALF_DAY'||r.status==='LATE_HALF_DAY'; }).length;
var late     = rows.filter(function(r){ return (r.status||'').startsWith('LATE_'); }).length;
var wDays    = rows.filter(function(r){ return parseWorkMin(r.workHours)>0; });
var avgMin   = wDays.length ? Math.round(totalMin/wDays.length) : 0;
var tiles = [
 ['Present',    present,                        'days','#27a96c','#d4edda'],
 ['Late In',    lateP,                          'days','#7c5cbf','#ede8f8'],
 ['Absent',     absent,                         'days','#e05050','#f8d7da'],
 ['Half Day',   half,                           'days','#d4872a','#fff3cd'],
 ['Late Total', late,                           'days','#185fa5','#e8f0fb'],
 ['Total Work', Math.floor(totalMin/60)+'h',    '',   '#0a7e74','#e8f5f3'],
 ['Avg / Day',  Math.floor(avgMin/60)+'h',      '',   '#185fa5','#e8f0fb'],
 ['Break',      Math.floor(totalBrk/60)+'h',    '',   '#d4872a','#fff8e6']
];
var html = '';
tiles.forEach(function(t) {
 html +=
   '<div class="sc" style="background:' + t[4] + ';border-color:' + t[3] + '33">'
   + '<div style="position:absolute;top:0;left:0;right:0;height:3px;background:' + t[3] + ';border-radius:13px 13px 0 0"></div>'
   + '<div class="sv" style="color:' + t[3] + ';font-size:1.6rem">' + t[1] + '</div>'
   + '<div class="sl" style="color:' + t[3] + ';opacity:.8">' + t[0] + ' ' + t[2] + '</div>'
   + '</div>';
});
var el = document.getElementById('my-monthly-stats');
if (el) el.innerHTML = html;
}

//════════════════════════════════════════════════════════
//LOAD ATTENDANCE HISTORY
//════════════════════════════════════════════════════════
async function loadAttendance() {
try {
 var r       = await fetch('AttendanceServlet?action=myHistory', { cache:'no-store' });
 var rawText = await r.text();
 var d;
 try { d = JSON.parse(rawText); }
 catch(parseErr) {
   console.error('[Attendance] JSON parse failed:', parseErr);
   var tbody = document.getElementById('my-daily-body');
   if (tbody) tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;color:var(--red);padding:1rem">JSON parse error — check console</td></tr>';
   return;
 }
 if (!d.success) {
   var tbody = document.getElementById('my-daily-body');
   if (tbody) tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;color:var(--red);padding:1rem">Server error: ' + (d.message||'unknown') + '</td></tr>';
   return;
 }
 _myAllRows = d.rows || [];
 if (!_myAllRows.length) {
   var tbody = document.getElementById('my-daily-body');
   if (tbody) tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:1.5rem;color:var(--muted)">No attendance records found.</td></tr>';
   return;
 }
 renderMyTab(_myAttTab, _myAllRows);
} catch(e) {
 console.error('[Attendance] fetch error:', e);
 var tbody = document.getElementById('my-daily-body');
 if (tbody) tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;color:var(--red);padding:1rem">Network error: ' + e.message + '</td></tr>';
}
}

//════════════════════════════════════════════════════════
//BREAK LOG
//════════════════════════════════════════════════════════
async function loadBreakLogs() {
try {
 var r    = await fetch('AttendanceServlet?action=breaklog');
 var data = await r.json();
 var body = document.getElementById('breakLogBody');
 if (!body) return;
 if (!data.breaks || !data.breaks.length) {
   body.innerHTML = '<tr><td colspan="3" style="text-align:center;color:var(--muted)">No breaks yet</td></tr>';
   return;
 }
 var html = '';
 data.breaks.forEach(function(b) {
   html +=
     '<tr>'
     + '<td style="font-family:monospace">' + (b.start||'—') + '</td>'
     + '<td style="font-family:monospace">' + (b.end||'—')   + '</td>'
     + '<td>' + (b.duration!=null ? b.duration+' min' : 'In progress') + '</td>'
     + '</tr>';
 });
 body.innerHTML = html;
} catch(e) { console.error('loadBreakLogs error', e); }
}

//════════════════════════════════════════════════════════
//LEAVE MANAGEMENT — STAFF SIDE
//════════════════════════════════════════════════════════

var _allLeaves      = [];
var _leaveFilter    = 'ALL';
var _selectedLeaveType = '';

//── Open / Close modal ────────────────────────────────
function openLeaveModal() {
// Reset form
_selectedLeaveType = '';
document.querySelectorAll('.leave-type-btn').forEach(function(b){ b.classList.remove('selected'); });
document.getElementById('apply-leave-type').value = '';
document.getElementById('apply-from-date').value  = '';
document.getElementById('apply-to-date').value    = '';
document.getElementById('apply-reason').value     = '';
document.getElementById('leave-day-pill').style.display = 'none';

// Set min date = today
var today = new Date().toISOString().split('T')[0];
document.getElementById('apply-from-date').min = today;
document.getElementById('apply-to-date').min   = today;

document.getElementById('leaveApplyModal').style.display = 'flex';
}
function closeLeaveModal() {
document.getElementById('leaveApplyModal').style.display = 'none';
}
//Close on backdrop click
document.getElementById('leaveApplyModal').addEventListener('click', function(e) {
if (e.target === this) closeLeaveModal();
});

//── Leave type selection ──────────────────────────────
function selectLeaveType(btn) {
document.querySelectorAll('.leave-type-btn').forEach(function(b){ b.classList.remove('selected'); });
btn.classList.add('selected');
_selectedLeaveType = btn.dataset.type;
document.getElementById('apply-leave-type').value = _selectedLeaveType;
}

//── Recalculate day count ─────────────────────────────
function recalcDays() {
var from = document.getElementById('apply-from-date').value;
var to   = document.getElementById('apply-to-date').value;
var pill = document.getElementById('leave-day-pill');
var txt  = document.getElementById('leave-day-count-text');

if (!from || !to) { pill.style.display = 'none'; return; }

var ms   = new Date(to) - new Date(from);
var days = Math.round(ms / (1000 * 60 * 60 * 24)) + 1;

if (days < 1) {
 pill.style.display = 'none';
 return;
}
txt.textContent     = '📅 ' + days + ' day' + (days > 1 ? 's' : '');
pill.style.display  = 'block';

// Sync min of toDate with fromDate
document.getElementById('apply-to-date').min = from;
}

//── Submit leave ──────────────────────────────────────
async function submitLeave() {
var leaveType = document.getElementById('apply-leave-type').value;
var fromDate  = document.getElementById('apply-from-date').value;
var toDate    = document.getElementById('apply-to-date').value;
var reason    = document.getElementById('apply-reason').value.trim();

if (!leaveType)       { alert('Please select a leave type');     return; }
if (!fromDate)        { alert('Please select a start date');     return; }
if (!toDate)          { alert('Please select an end date');      return; }
if (toDate < fromDate){ alert('End date must be after start date'); return; }
if (!reason)          { alert('Please enter a reason');          return; }

try {
 var params = new URLSearchParams({
   action: 'apply', leaveType, fromDate, toDate, reason
 });
 var r = await fetch('LeaveServlet', { method: 'POST', body: params });
 var d = await r.json();
 if (d.success) {
   closeLeaveModal();
   alert(d.message);
   loadMyLeaves();
 } else {
   alert(d.message || 'Failed to submit');
 }
} catch(e) { alert('Error: ' + e.message); }
}

//── Filter ────────────────────────────────────────────
function setLeaveFilter(filter, btn) {
_leaveFilter = filter;
document.querySelectorAll('.leave-filter-btn').forEach(function(b){ b.classList.remove('active'); });
btn.classList.add('active');
renderLeaveTable(_allLeaves);
}

//── Load history from server ──────────────────────────
async function loadMyLeaves() {
var tbody = document.getElementById('leave-history-body');
tbody.innerHTML = '<tr><td colspan="9" style="text-align:center;padding:1.5rem;color:var(--muted)">Loading…</td></tr>';
try {
 var r = await fetch('LeaveServlet?action=myLeaves', { cache: 'no-store' });
 var d = await r.json();
 if (!d.success) {
   tbody.innerHTML = '<tr><td colspan="9" style="text-align:center;color:var(--red);padding:1rem">'
     + (d.message || 'Error') + '</td></tr>';
   return;
 }
 _allLeaves = d.leaves || [];
 renderLeaveStats(_allLeaves);
 renderLeaveTable(_allLeaves);

 // update sidebar pending badge
 var pending = _allLeaves.filter(function(l){ return l.status === 'PENDING'; }).length;
 var badge   = document.getElementById('sb-leave-pending-badge');
 if (badge) {
   if (pending > 0) { badge.textContent = pending; badge.style.display = 'inline-block'; }
   else             { badge.style.display = 'none'; }
 }
} catch(e) {
 tbody.innerHTML = '<tr><td colspan="9" style="text-align:center;color:var(--red);padding:1rem">'
   + 'Network error: ' + e.message + '</td></tr>';
}
}

//── Render stats row ──────────────────────────────────
function renderLeaveStats(leaves) {
var pending  = leaves.filter(function(l){ return l.status === 'PENDING';  }).length;
var approved = leaves.filter(function(l){ return l.status === 'APPROVED'; }).length;
var rejected = leaves.filter(function(l){ return l.status === 'REJECTED'; }).length;
var totalDays = leaves
 .filter(function(l){ return l.status === 'APPROVED'; })
 .reduce(function(s, l){ return s + (l.totalDays || 0); }, 0);

var tiles = [
 { label:'Total Applied', val: leaves.length, icon:'📋', col:'#0a7e74', bg:'#e8f5f3' },
 { label:'Pending',       val: pending,        icon:'⏳', col:'#d4872a', bg:'#fff3cd' },
 { label:'Approved',      val: approved,       icon:'✅', col:'#27a96c', bg:'#d4edda' },
 { label:'Rejected',      val: rejected,       icon:'❌', col:'#e05050', bg:'#f8d7da' },
 { label:'Approved Days', val: totalDays,      icon:'📅', col:'#185fa5', bg:'#e8f0fb' }
];

document.getElementById('leave-stats-row').innerHTML = tiles.map(function(t) {
 return '<div class="leave-stat-card">'
   + '<div class="al" style="background:' + t.col + '"></div>'
   + '<div style="font-size:1.3rem;margin-bottom:.4rem">' + t.icon + '</div>'
   + '<div style="font-family:\'Playfair Display\',serif;font-size:1.7rem;font-weight:700;color:' + t.col + '">' + t.val + '</div>'
   + '<div style="font-size:.74rem;color:var(--muted);margin-top:.1rem">' + t.label + '</div>'
   + '</div>';
}).join('');
}

//── Render table ──────────────────────────────────────
function renderLeaveTable(leaves) {
var filtered = _leaveFilter === 'ALL'
 ? leaves
 : leaves.filter(function(l){ return l.status === _leaveFilter; });

var badge = document.getElementById('leave-count-badge');
if (badge) badge.textContent = filtered.length + ' record' + (filtered.length !== 1 ? 's' : '');

var tbody = document.getElementById('leave-history-body');
if (!filtered.length) {
 tbody.innerHTML = '<tr><td colspan="9" style="text-align:center;padding:2rem;color:var(--muted)">'
   + 'No leave requests found.</td></tr>';
 return;
}

tbody.innerHTML = filtered.map(function(l, idx) {
 // Status badge
 var statusBadge =
   l.status === 'PENDING'  ? '<span class="l-badge l-pending">⏳ Pending</span>'  :
   l.status === 'APPROVED' ? '<span class="l-badge l-approved">✅ Approved</span>' :
                             '<span class="l-badge l-rejected">❌ Rejected</span>';

 // Admin note cell
 var adminNote;
 if (l.status === 'REJECTED' && l.rejectionReason) {
   adminNote = '<div style="max-width:180px;font-size:.78rem;color:#721c24;line-height:1.4">'
     + '📋 ' + escHtml(l.rejectionReason) + '</div>';
 } else if (l.status === 'APPROVED' && l.reviewedByName) {
   adminNote = '<span style="font-size:.76rem;color:#155724">✓ by '
     + escHtml(l.reviewedByName) + '</span>';
 } else {
   adminNote = '<span style="color:var(--muted);font-size:.8rem">—</span>';
 }

 // Review date
 var reviewStr = l.reviewedAt
   ? '<div style="font-size:.68rem;color:var(--muted);margin-top:2px">' + l.reviewedAt.substring(0,10) + '</div>'
   : '';

 return '<tr>'
   + '<td style="color:var(--muted);font-size:.78rem">#' + l.leaveId + '</td>'
   + '<td><span class="lt-badge lt-' + l.leaveType + '">' + l.leaveTypeLabel + '</span></td>'
   + '<td style="font-family:monospace;font-weight:600;color:var(--primary)">'  + (l.fromDate || '—') + '</td>'
   + '<td style="font-family:monospace;font-weight:600;color:var(--primary-dk)">' + (l.toDate   || '—') + '</td>'
   + '<td style="font-weight:700;color:var(--text)">' + l.totalDays + ' day' + (l.totalDays > 1 ? 's' : '') + '</td>'
   + '<td style="font-size:.82rem;max-width:160px;line-height:1.4">' + escHtml(l.reason || '—') + '</td>'
   + '<td style="font-size:.76rem;color:var(--muted)">' + (l.appliedAt ? l.appliedAt.substring(0,10) : '—') + '</td>'
   + '<td>' + statusBadge + reviewStr + '</td>'
   + '<td>' + adminNote + '</td>'
   + '</tr>';
}).join('');
}

function escHtml(str) {
if (!str) return '';
return str.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
}

//════════════════════════════════════════════════════════
//HELPDESK ALERT BADGE — polls every 30s for open tickets
//════════════════════════════════════════════════════════
function loadHelpdeskAlertCount() {
	fetch('helpdeskAction?action=openCount', { cache: 'no-store' })
 .then(function(r) { return r.json(); })
 .then(function(d) {
   var badge = document.getElementById('helpdesk-alert-badge');
   if (!badge) return;
   if (d.count > 0) {
     badge.textContent   = d.count;
     badge.style.display = 'inline-block';
   } else {
     badge.style.display = 'none';
   }
 })
 .catch(function() {});
}

loadHelpdeskAlertCount();
setInterval(loadHelpdeskAlertCount, 30000);

//════════════════════════════════════════════════════════
//ORDER COUNT BADGES — polls every 30s
//════════════════════════════════════════════════════════
function loadOrderCounts() {
fetch('orderManagement?action=counts', { cache: 'no-store' })
 .then(function(r) { return r.json(); })
 .then(function(d) {
   var b1 = document.getElementById('process-orders-badge');
   var b2 = document.getElementById('assign-orders-badge');
   var b3 = document.getElementById('customer-requests-badge');
   if (b1) { b1.textContent = d.processOrders;    b1.style.display = d.processOrders    > 0 ? 'inline-block' : 'none'; }
   if (b2) { b2.textContent = d.assignOrders;     b2.style.display = d.assignOrders     > 0 ? 'inline-block' : 'none'; }
   if (b3) { b3.textContent = d.customerRequests; b3.style.display = d.customerRequests > 0 ? 'inline-block' : 'none'; }
 })
 .catch(function() {});
}

loadOrderCounts();
setInterval(loadOrderCounts, 30000);
//════════════════════════════════════════════════════════
//BILL ALERT BADGE — polls every 30s for new bills
//════════════════════════════════════════════════════════
function loadBillAlertCount() {
 fetch('billAlert?action=count', { cache: 'no-store' })
     .then(function(r) { return r.json(); })
     .then(function(d) {
         var badge = document.getElementById('bill-alert-badge');
         if (!badge) return;
         if (d.count > 0) {
             badge.textContent    = d.count;
             badge.style.display  = 'inline-block';
         } else {
             badge.style.display  = 'none';
         }
     })
     .catch(function() {});
}


//════════════════════════════════════════════════════════
//NOTIFICATION BELL
//════════════════════════════════════════════════════════
var _notifFilter = 'all';
var _notifData   = [];

var NOTIF_FILTERS = [
{key:'all',          label:'All'},
{key:'SLOT_BOOKED',  label:'Slot'},
{key:'ONLINE',       label:'Online'},
{key:'OFFLINE',      label:'Offline'},
{key:'AUTO_OFFLINE', label:'Auto-offline'},
{key:'BREAK_START',  label:'Break'},
{key:'DELIVERY',     label:'Delivery'},
{key:'BONUS_READY',  label:'Bonus'}
];

var NOTIF_ICON = {
SLOT_BOOKED:  '📅', ONLINE: '🟢', OFFLINE: '⭘',
AUTO_OFFLINE: '⏰', BREAK_START: '☕', BREAK_RESUME: '▶',
DELIVERY: '🚚', BONUS_READY: '⭐'
};

function toggleNotifPanel() {
var panel = document.getElementById('notifPanel');
var open  = panel.style.display === 'block';
panel.style.display = open ? 'none' : 'block';
if (!open) loadNotifications();
}

document.addEventListener('click', function(e) {
var wrap = document.getElementById('notifWrap');
if (wrap && !wrap.contains(e.target))
 document.getElementById('notifPanel').style.display = 'none';
});

async function loadNotifications() {
try {
 var url = 'staffNotifications?type=' + _notifFilter;
 var r   = await fetch(url, { cache: 'no-store' });
 var d   = await r.json();
 if (!d.success) return;
 _notifData = d.notifications || [];
 renderNotifFilters();
 renderNotifList();
} catch(e) { console.error('loadNotifications', e); }
}

async function loadNotifCount() {
try {
 var r = await fetch('staffNotifications?action=count', { cache: 'no-store' });
 var d = await r.json();
 var badge = document.getElementById('notifBadge');
 if (!badge) return;
 if (d.count > 0) {
   badge.textContent  = d.count;
   badge.style.display = 'inline-flex';
 } else {
   badge.style.display = 'none';
 }
} catch(e) {}
}

function renderNotifFilters() {
var row = document.getElementById('notifFilterRow');
if (!row) return;
row.innerHTML = NOTIF_FILTERS.map(function(f) {
 var active = _notifFilter === f.key;
 return '<button onclick="setNotifFilter(\'' + f.key + '\')" '
   + 'style="border:1px solid ' + (active ? 'var(--primary)' : 'var(--border)') + ';'
   + 'border-radius:20px;padding:3px 10px;font-size:.72rem;font-weight:600;cursor:pointer;'
   + 'background:' + (active ? 'var(--primary)' : '#fff') + ';'
   + 'color:' + (active ? '#fff' : 'var(--text2)') + ';'
   + 'white-space:nowrap;font-family:\'DM Sans\',sans-serif">'
   + f.label + '</button>';
}).join('');
}

function setNotifFilter(key) {
_notifFilter = key;
loadNotifications();
}

function renderNotifList() {
var list = document.getElementById('notifList');
if (!list) return;
var items = _notifData.filter(function(n) {
 return _notifFilter === 'all' || n.type === _notifFilter;
});
if (!items.length) {
 list.innerHTML = '<div style="padding:2rem;text-align:center;font-size:.83rem;color:var(--muted)">No notifications</div>';
 return;
}
list.innerHTML = items.map(function(n) {
 var icon = NOTIF_ICON[n.type] || '🔔';
 var bg   = n.unread ? 'var(--primary-lt)' : 'transparent';
 var dot  = n.unread
   ? '<span style="width:7px;height:7px;border-radius:50%;background:var(--primary);'
     + 'flex-shrink:0;margin-top:5px;display:inline-block"></span>'
   : '';
 var timeStr = n.time ? new Date(n.time).toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'}) : '';
 return '<div onclick="notifMarkRead(' + n.id + ',this)" '
   + 'style="display:flex;gap:10px;padding:11px 16px;cursor:pointer;'
   + 'background:' + bg + ';border-bottom:1px solid var(--border);transition:background .12s">'
   + '<div style="font-size:1.1rem;width:32px;height:32px;border-radius:50%;'
   +   'background:var(--primary-lt);display:flex;align-items:center;justify-content:center;flex-shrink:0">'
   +   icon + '</div>'
   + '<div style="flex:1;min-width:0">'
   +   '<div style="font-size:.8rem;font-weight:' + (n.unread?'600':'400') + ';'
   +     'color:var(--text);line-height:1.4;margin-bottom:2px">' + escHtml(n.title) + '</div>'
   +   '<div style="font-size:.72rem;color:var(--muted)">' + escHtml(n.meta||'') + ' · ' + timeStr + '</div>'
   + '</div>'
   + dot
   + '</div>';
}).join('');
}

async function notifMarkRead(id, el) {
try {
 var fd = new URLSearchParams({action:'markRead', id:id});
 await fetch('staffNotifications', { method:'POST', body:fd });
} catch(e) {}
if (el) el.style.background = 'transparent';
var n = _notifData.find(function(x){ return x.id===id; });
if (n) n.unread = false;
loadNotifCount();
}

async function notifMarkAll() {
try {
 var fd = new URLSearchParams({action:'markRead', id:'all'});
 await fetch('staffNotifications', { method:'POST', body:fd });
} catch(e) {}
_notifData.forEach(function(n){ n.unread = false; });
renderNotifList();
loadNotifCount();
}

//Load count on start, refresh every 30s
loadNotifCount();
setInterval(loadNotifCount, 30000);

//Load on page start and every 30 seconds
loadBillAlertCount();
setInterval(loadBillAlertCount, 30000);
//── Hook into tab switch ──────────────────────────────
(function() {
var _prev = switchTab;
switchTab = function(name, el) {
 _prev(name, el);
 if (name === 'leave') loadMyLeaves();
};
})();
</script>
</body>
</html>