<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.List, java.util.Map" %>
<%@ page import="java.math.BigDecimal" %>
<%
    Integer staffId = (Integer) session.getAttribute("deliveryStaffId");
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    String staffName = (String) session.getAttribute("deliveryStaffName");
    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";

    @SuppressWarnings("unchecked")
    List<Map<String,Object>> earningsRows = (List<Map<String,Object>>) request.getAttribute("earningsRows");
    if (earningsRows == null) earningsRows = new java.util.ArrayList<>();

    BigDecimal walletBalance = (BigDecimal) request.getAttribute("walletBalance");
    if (walletBalance == null) walletBalance = BigDecimal.ZERO;

    // Calculate grand total
    BigDecimal grandTotal = BigDecimal.ZERO;
    int totalDeliveries = 0;
    for (Map<String,Object> r : earningsRows) {
        BigDecimal d = (BigDecimal) r.get("dailyTotal");
        if (d != null) grandTotal = grandTotal.add(d);
        Object dv = r.get("deliveries");
        if (dv != null) totalDeliveries += ((Number) dv).intValue();
    }

    // Staff status
    String staffStatus = "ONLINE";
    try (java.sql.Connection _sc = com.sibs.dao.DBConnection.getConnection();
         java.sql.PreparedStatement _sp = _sc.prepareStatement("SELECT status FROM users WHERE id=?")) {
        _sp.setInt(1, staffId);
        java.sql.ResultSet _sr = _sp.executeQuery();
        if (_sr.next()) staffStatus = _sr.getString("status") != null ? _sr.getString("status") : "ONLINE";
    } catch(Exception ignored) {}
    boolean isOnBreak  = "BREAK".equalsIgnoreCase(staffStatus);
    boolean isOffline  = "OFFLINE".equalsIgnoreCase(staffStatus);
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — My Earnings</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#fff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent)}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a:hover{color:#fff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1);display:flex;flex-direction:column;gap:.5rem}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50}
.tb-title{font-family:'Playfair Display',serif;font-size:1.25rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.content{padding:1.75rem;flex:1;max-width:900px}

/* Hero summary */
.hero-earn{background:linear-gradient(135deg,#1a7a48,#0f5733);border-radius:16px;
  padding:1.8rem 2rem;margin-bottom:1.6rem;display:flex;align-items:center;
  justify-content:space-between;gap:1.5rem;flex-wrap:wrap}
.he-left{}
.he-lbl{font-size:.74rem;text-transform:uppercase;letter-spacing:.08em;color:rgba(255,255,255,0.55);font-weight:700;margin-bottom:.4rem}
.he-amount{font-family:'Playfair Display',serif;font-size:2.8rem;font-weight:700;color:#fff;line-height:1}
.he-sub{font-size:.8rem;color:rgba(255,255,255,0.55);margin-top:.4rem}
.he-stats{display:flex;gap:1.2rem;flex-wrap:wrap}
.he-stat{background:rgba(255,255,255,0.12);border-radius:10px;padding:.75rem 1.1rem;text-align:center;min-width:90px}
.he-stat-val{font-family:'Playfair Display',serif;font-size:1.4rem;font-weight:700;color:#fff}
.he-stat-lbl{font-size:.7rem;color:rgba(255,255,255,0.6);margin-top:.15rem}

/* Table */
.section-title{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--text);margin-bottom:.9rem;
  display:flex;align-items:center;gap:.55rem}
.section-title::after{content:'';flex:1;height:1px;background:var(--border)}
.earn-table{width:100%;border-collapse:collapse;background:var(--surface);border-radius:12px;
  overflow:hidden;border:1px solid var(--border);box-shadow:0 2px 8px rgba(10,126,116,0.06)}
.earn-table thead th{background:var(--primary-lt);font-size:.72rem;text-transform:uppercase;
  letter-spacing:.06em;color:var(--primary);padding:.75rem 1.1rem;text-align:left;font-weight:700;
  border-bottom:2px solid var(--border)}
.earn-table tbody td{padding:.8rem 1.1rem;font-size:.9rem;color:var(--text2);border-bottom:1px solid var(--border)}
.earn-table tbody tr:last-child td{border-bottom:none}
.earn-table tbody tr:hover{background:#f9fffe}
.today-row{background:#e8f5f3 !important;font-weight:600}
.today-badge{display:inline-block;font-size:.65rem;background:var(--primary);color:#fff;
  padding:.1rem .45rem;border-radius:10px;margin-left:.4rem;vertical-align:middle}
.deliveries-badge{display:inline-flex;align-items:center;justify-content:center;
  width:26px;height:26px;border-radius:50%;background:var(--primary-lt);color:var(--primary);
  font-size:.8rem;font-weight:700}
.amount-cell{font-weight:700;color:var(--green);font-size:.95rem}

.empty-state{text-align:center;padding:3rem 2rem;color:var(--muted);
  background:var(--surface);border:1px solid var(--border);border-radius:13px}
.empty-state .ei{font-size:2.5rem;margin-bottom:.75rem}

.info-note{margin-top:1.2rem;padding:.85rem 1.1rem;background:var(--primary-lt);
  border:1px solid var(--border);border-radius:10px;font-size:.82rem;color:var(--muted);line-height:1.7}

@media(max-width:600px){.he-amount{font-size:2rem}}
</style>
</head>
<body>

<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🚚</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= staffName != null ? staffName : "Delivery Staff" %></div>
      <div class="sb-role">Delivery Partner</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery"><span class="ni">📊</span>Dashboard</a>
    <a class="nav-a active" href="<%= request.getContextPath() %>/delivery?action=earnings"><span class="ni">💰</span>My Earnings</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet"><span class="ni">👛</span>Wallet</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance"><span class="ni">🕐</span>Attendance</a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<div class="main">
  <div class="topbar">
    <div class="tb-title">My <span>Earnings</span></div>
    <div id="clk" class="tb-clock"></div>
  </div>
  <div class="content">

    <!-- Hero summary -->
    <div class="hero-earn">
      <div class="he-left">
        <div class="he-lbl">Total Earned · Last 30 Days</div>
        <div class="he-amount">₹<%= grandTotal.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() %></div>
        <div class="he-sub">70% of delivery charges per order</div>
      </div>
      <div class="he-stats">
        <div class="he-stat">
          <div class="he-stat-val"><%= totalDeliveries %></div>
          <div class="he-stat-lbl">Deliveries</div>
        </div>
        <div class="he-stat">
          <div class="he-stat-val">₹<%= walletBalance.toPlainString() %></div>
          <div class="he-stat-lbl">Wallet</div>
        </div>
      </div>
    </div>

<!-- Date filter controls -->
<div style="display:flex;align-items:center;gap:12px;margin-bottom:1rem;flex-wrap:wrap">
  <div class="section-title" style="margin-bottom:0;flex:1">📅 Daily Earnings Breakdown</div>
  <div style="display:flex;align-items:center;gap:8px">
    <input type="date" id="fromDate" style="padding:.45rem .75rem;border:1.5px solid var(--border);border-radius:8px;font-size:.82rem;font-family:'DM Sans',sans-serif;color:var(--text);background:var(--surface);cursor:pointer;outline:none">
    <span style="font-size:.8rem;color:var(--muted)">to</span>
    <input type="date" id="toDate" style="padding:.45rem .75rem;border:1.5px solid var(--border);border-radius:8px;font-size:.82rem;font-family:'DM Sans',sans-serif;color:var(--text);background:var(--surface);cursor:pointer;outline:none">
    <button onclick="applyFilter()" style="padding:.45rem 1rem;background:var(--primary);color:#fff;border:none;border-radius:8px;font-size:.82rem;font-weight:600;cursor:pointer;font-family:'DM Sans',sans-serif">Filter</button>
    <button onclick="clearFilter()" style="padding:.45rem .8rem;background:var(--surface);color:var(--muted);border:1.5px solid var(--border);border-radius:8px;font-size:.82rem;cursor:pointer;font-family:'DM Sans',sans-serif">Clear</button>
  </div>
</div>

<!-- Table wrapper — filtered by JS -->
<% if (earningsRows.isEmpty()) { %>
<div class="empty-state" id="earnings-empty">
  <div class="ei">💰</div>
  <div style="font-size:.95rem;font-weight:600;margin-bottom:.4rem">No earnings yet</div>
  <div style="font-size:.82rem">Complete deliveries to start earning.</div>
</div>
<% } else { %>
<table class="earn-table" id="earn-table">
  <thead>
    <tr>
      <th>Date</th>
      <th>Day</th>
      <th>Deliveries</th>
      <th>Delivery Charges</th>
      <th>Amount Received (70%)</th>
    </tr>
  </thead>
  <tbody id="earn-tbody">
    <%
      java.text.SimpleDateFormat dayFmt  = new java.text.SimpleDateFormat("EEEE");
      java.text.SimpleDateFormat dateFmt = new java.text.SimpleDateFormat("dd MMM yyyy");
      java.text.SimpleDateFormat cmpFmt  = new java.text.SimpleDateFormat("yyyy-MM-dd");
      String todayStr = cmpFmt.format(new java.util.Date());

      for (Map<String,Object> row : earningsRows) {
        java.sql.Date earnDate   = (java.sql.Date) row.get("date");
        int deliveries           = ((Number) row.get("deliveries")).intValue();
        BigDecimal dailyTotal    = (BigDecimal) row.get("dailyTotal");
        BigDecimal totalCharge   = (BigDecimal) row.get("totalCharge");
        if (dailyTotal  == null) dailyTotal  = BigDecimal.ZERO;
        if (totalCharge == null) totalCharge = BigDecimal.ZERO;
        boolean isToday = earnDate != null && cmpFmt.format(earnDate).equals(todayStr);
        String isoDate  = earnDate != null ? cmpFmt.format(earnDate) : "";
    %>
    <tr class="earn-row <%= isToday ? "today-row" : "" %>" data-date="<%= isoDate %>">
      <td>
        <%= earnDate != null ? dateFmt.format(earnDate) : "—" %>
        <% if (isToday) { %><span class="today-badge">Today</span><% } %>
      </td>
      <td style="color:var(--muted)"><%= earnDate != null ? dayFmt.format(earnDate) : "" %></td>
      <td><span class="deliveries-badge"><%= deliveries %></span></td>
      <td>₹<%= totalCharge.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() %></td>
      <td class="amount-cell">₹<%= dailyTotal.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() %></td>
    </tr>
    <% } %>
  </tbody>
  <tfoot>
    <tr id="totals-row" style="background:#f4f6f5;font-weight:700">
      <td colspan="2" style="color:var(--muted);font-size:.82rem;text-transform:uppercase;letter-spacing:.05em">
        Total (<span id="total-label">30 days</span>)
      </td>
      <td><span class="deliveries-badge" id="total-del" style="background:#0a7e74;color:#fff"><%= totalDeliveries %></span></td>
      <td style="color:var(--text)">—</td>
      <td class="amount-cell" style="font-size:1rem" id="total-amt">₹<%= grandTotal.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() %></td>
    </tr>
    <tr id="no-results-row" style="display:none">
      <td colspan="5" style="text-align:center;padding:2rem;color:var(--muted);font-size:.88rem">
        No earnings found for the selected date range.
      </td>
    </tr>
  </tfoot>
</table>
<% } %>

    <div class="info-note">
      💡 <strong style="color:var(--primary)">How earnings work:</strong>
      You earn <strong>70%</strong> of the delivery charge for every successfully delivered order.
      Earnings are credited to your wallet automatically after delivery confirmation.
    </div>

  </div>
</div>

<script>
function updateClock(){
  var n=new Date(),el=document.getElementById('clk');
  if(el) el.textContent=n.toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'})
    +' · '+n.toLocaleDateString('en-IN',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock,1000);
//Set default date range — last 30 days
(function(){
  var today = new Date();
  var from  = new Date(); from.setDate(today.getDate() - 29);
  document.getElementById('toDate').value   = today.toISOString().split('T')[0];
  document.getElementById('fromDate').value = from.toISOString().split('T')[0];
})();

function applyFilter() {
  var from = document.getElementById('fromDate').value;
  var to   = document.getElementById('toDate').value;
  var rows = document.querySelectorAll('.earn-row');

  var visibleDel = 0, visibleAmt = 0, visibleCount = 0;

  rows.forEach(function(row) {
    var d = row.getAttribute('data-date');
    var show = (!from || d >= from) && (!to || d <= to);
    row.style.display = show ? '' : 'none';
    if (show) {
      visibleCount++;
      // Parse deliveries count from badge
      var badge = row.querySelector('.deliveries-badge');
      if (badge) visibleDel += parseInt(badge.textContent) || 0;
      // Parse amount from last cell
      var amtCell = row.querySelector('.amount-cell');
      if (amtCell) visibleAmt += parseFloat(amtCell.textContent.replace('₹','')) || 0;
    }
  });

  // Update totals row
  document.getElementById('total-del').textContent = visibleDel;
  document.getElementById('total-amt').textContent = '₹' + visibleAmt.toFixed(2);

  // Update label
  if (from && to) {
    document.getElementById('total-label').textContent = from + ' → ' + to;
  } else if (from) {
    document.getElementById('total-label').textContent = 'from ' + from;
  } else if (to) {
    document.getElementById('total-label').textContent = 'up to ' + to;
  } else {
    document.getElementById('total-label').textContent = 'all time';
  }

  // Show/hide no-results row
  var noRes = document.getElementById('no-results-row');
  if (noRes) noRes.style.display = visibleCount === 0 ? '' : 'none';
}

function clearFilter() {
  var today = new Date();
  var from  = new Date(); from.setDate(today.getDate() - 29);
  document.getElementById('toDate').value   = today.toISOString().split('T')[0];
  document.getElementById('fromDate').value = from.toISOString().split('T')[0];
  applyFilter();
}

// Apply default filter on load
window.addEventListener('load', applyFilter);
</script>
</body>
</html>
