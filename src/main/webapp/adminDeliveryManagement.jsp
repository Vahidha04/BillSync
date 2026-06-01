<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.model.User, com.sibs.model.DeliveryAssignment, com.sibs.model.Bill, java.util.List" %>
<%
    String sessionRole = (String) session.getAttribute("role");
    if (sessionRole == null ||
        (!sessionRole.equalsIgnoreCase("admin") && !sessionRole.equalsIgnoreCase("staff"))) {
        response.sendRedirect("login.jsp"); return;
    }
    boolean isAdmin = "admin".equalsIgnoreCase(sessionRole);
    boolean isStaff = "staff".equalsIgnoreCase(sessionRole);

    @SuppressWarnings("unchecked")
    List<User>               allStaff    = (List<User>)               request.getAttribute("allStaff");
    @SuppressWarnings("unchecked")
    List<DeliveryAssignment> allAssign   = (List<DeliveryAssignment>) request.getAttribute("allAssignments");
    @SuppressWarnings("unchecked")
    List<Bill>               packedOrders= (List<Bill>)               request.getAttribute("packedOrders");
    if (allStaff     == null) allStaff     = new java.util.ArrayList<>();
    if (allAssign    == null) allAssign    = new java.util.ArrayList<>();
    if (packedOrders == null) packedOrders = new java.util.ArrayList<>();

    String activeTab  = request.getParameter("tab") != null ? request.getParameter("tab") : (isStaff ? "assign" : "staff");
    String successMsg = (String) request.getAttribute("assignMsg");
    String errorMsg   = (String) request.getAttribute("assignError");

    long staffActive  = allStaff.stream().filter(s -> s.isActive()).count();
    long staffOnline  = allStaff.stream().filter(s -> "ONLINE".equalsIgnoreCase(s.getStatus())).count();
    long asgPending   = allAssign.stream().filter(a -> !"DELIVERED".equals(a.getDeliveryStatus())).count();
    long asgDone      = allAssign.stream().filter(a ->  "DELIVERED".equals(a.getDeliveryStatus())).count();

    // Count online AND free (no active delivery) partners
    long availablePartners = allStaff.stream().filter(s ->
        "ONLINE".equalsIgnoreCase(s.getStatus()) && s.getPendingDeliveries() == 0
    ).count();
    
    
%>
<!DOCTYPE html><html lang="en"><head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Delivery Management</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{--teal:#0a7e74;--gold:#f0c040;--bg:#f4f6f5;--surface:#fff;--border:#dde8e6;--text:#1a2e2c;--muted:#6b8f8b;--success:#27a96c;--danger:#e05050;--warning:#e6a817;--orange:#d4872a;}
*{box-sizing:border-box;margin:0;padding:0;}body{background:var(--bg);color:var(--text);font-family:'DM Sans',sans-serif;}
header{background:var(--teal);padding:14px 28px;display:flex;align-items:center;justify-content:space-between;border-bottom:3px solid var(--gold);}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.35rem;}
header a{color:rgba(255,255,255,.85);font-size:.84rem;text-decoration:none;}
.container{max-width:1100px;margin:0 auto;padding:22px 18px;}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:20px;}
.stat-card{background:var(--surface);border:1px solid var(--border);border-radius:10px;padding:15px;text-align:center;}
.stat-val{font-size:1.6rem;font-weight:700;color:var(--teal);}.stat-lbl{font-size:.7rem;color:var(--muted);text-transform:uppercase;margin-top:3px;}
.tabs{display:flex;border-bottom:2px solid var(--border);margin-bottom:20px;flex-wrap:wrap;}
.tab{padding:10px 18px;cursor:pointer;color:var(--muted);font-size:.86rem;font-weight:500;border-bottom:2px solid transparent;margin-bottom:-2px;transition:.2s;}
.tab.active,.tab:hover{color:var(--teal);border-bottom-color:var(--teal);}
.pane{display:none;}.pane.active{display:block;}
.alert{padding:11px 14px;border-radius:8px;margin-bottom:14px;font-size:.88rem;}
.alert-success{background:#d4edda;border:1px solid #b8dfc5;color:#155724;}
.alert-danger{background:#f8d7da;border:1px solid #f1aeb5;color:#721c24;}
.alert-info{background:#d1ecf1;border:1px solid #bee5eb;color:#0c5460;}
.assign-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:13px;}
.assign-card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:17px;}
.assign-card .oid{font-weight:700;font-size:.92rem;color:var(--teal);margin-bottom:4px;}
.assign-card .meta{font-size:.82rem;color:var(--muted);margin-bottom:9px;line-height:1.6;}
.assign-card .addr{background:#f4f6f5;border-left:3px solid var(--teal);padding:7px 10px;font-size:.8rem;border-radius:0 6px 6px 0;margin-bottom:12px;}
select{width:100%;background:var(--surface);border:1px solid var(--border);border-radius:8px;color:var(--text);padding:8px 11px;font-family:'DM Sans',sans-serif;font-size:.86rem;margin-bottom:9px;}
select:focus{outline:none;border-color:var(--teal);}
.btn{padding:9px 18px;border-radius:8px;font-size:.86rem;font-weight:600;cursor:pointer;border:none;display:inline-block;text-align:center;}
.btn-assign{background:var(--teal);color:#fff;width:100%;}.btn-assign:hover{background:#085c55;}
.btn-assign:disabled{background:#aaa;cursor:not-allowed;}
.btn-gold{background:var(--gold);color:#6b4d00;}.btn-gold:hover{background:#c9a020;}
.btn-danger{background:var(--danger);color:#fff;padding:5px 10px;font-size:.78rem;}
.btn-edit{background:#e8f5f3;color:var(--teal);border:1px solid var(--teal);padding:5px 10px;font-size:.78rem;}
.dt{width:100%;border-collapse:collapse;background:var(--surface);border-radius:10px;overflow:hidden;border:1px solid var(--border);}
.dt th{padding:10px 13px;border-bottom:2px solid var(--teal);color:var(--muted);text-align:left;font-size:.74rem;text-transform:uppercase;background:#e8f5f3;}
.dt td{padding:10px 13px;border-bottom:1px solid var(--border);font-size:.84rem;}
.dt tr:hover td{background:#f8fffe;}
.badge{display:inline-block;padding:3px 9px;border-radius:20px;font-size:.72rem;font-weight:600;}
.b-active{background:#d4edda;color:#155724;border:1px solid #b8dfc5;}
.b-inactive{background:#f8d7da;color:#721c24;border:1px solid #f1aeb5;}
.b-online{background:#d4edda;color:#155724;border:1px solid #b8dfc5;}
.b-break{background:#fff3cd;color:#856404;border:1px solid #ffeaa7;}
.b-offline{background:#f0f0f0;color:#666;border:1px solid #ccc;}
.b-del{background:#d4edda;color:#155724;}.b-prog{background:#d1ecf1;color:#0c5460;}.b-new{background:#fff3cd;color:#856404;}
.form-card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:22px;margin-bottom:18px;}
.form-card h3{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.05rem;margin-bottom:16px;}
.form-grid2{display:grid;grid-template-columns:1fr 1fr;gap:11px;}
.fg label{display:block;font-size:.74rem;color:var(--muted);margin-bottom:4px;text-transform:uppercase;letter-spacing:.05em;}
.fg input{width:100%;background:var(--bg);border:1px solid var(--border);border-radius:8px;color:var(--text);padding:9px 12px;font-family:'DM Sans',sans-serif;font-size:.88rem;}
.fg input:focus{outline:none;border-color:var(--teal);box-shadow:0 0 0 3px rgba(10,126,116,0.1);}
.fg select{width:100%;background:var(--bg);border:1px solid var(--border);border-radius:8px;color:var(--text);padding:9px 12px;font-family:'DM Sans',sans-serif;font-size:.88rem;margin-bottom:0;}
.empty{text-align:center;padding:36px;color:var(--muted);}
.notice{border-radius:8px;padding:11px 16px;font-size:.86rem;margin-bottom:16px;display:flex;align-items:flex-start;gap:.6rem;}
.notice-warn{background:#fff8e0;border:1px solid #f0d080;color:#7a5c00;}
.notice-info{background:#e8f5f3;border:1px solid var(--border);color:var(--teal);}
/* availability legend */
.avail-legend{display:flex;gap:1rem;flex-wrap:wrap;margin-bottom:12px;font-size:.8rem;align-items:center;}
.avail-dot{width:10px;height:10px;border-radius:50%;display:inline-block;margin-right:4px;}
/* Edit modal */
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(0,0,0,.5);z-index:1000;align-items:center;justify-content:center;}
.modal-overlay.active{display:flex;}
.modal{background:#fff;border-radius:16px;padding:24px;width:90%;max-width:520px;border:1px solid var(--border);}
.modal h3{font-family:'Playfair Display',serif;color:var(--teal);margin-bottom:16px;}
</style></head><body>
<header>
    <h1>Delivery Management</h1>
    <a href="adminDashboard.jsp" style="color:#fff;">← Dashboard</a>
</header>
<div class="container">
<%= session.getAttribute("role") %> packedOrders=<%= packedOrders.size() %> 
<% if (successMsg!=null){%><div class="alert alert-success">✔ <%=successMsg%></div><%}%>
<% if (errorMsg  !=null){%><div class="alert alert-danger">✖ <%=errorMsg%></div><%}%>

<div class="stats">
  <div class="stat-card"><div class="stat-val"><%=packedOrders.size()%></div><div class="stat-lbl">Orders to Assign</div></div>
  <div class="stat-card"><div class="stat-val" style="color:var(--success)"><%=staffOnline%></div><div class="stat-lbl">Online Partners</div></div>
  <div class="stat-card"><div class="stat-val" style="color:var(--warning)"><%=asgPending%></div><div class="stat-lbl">In Progress</div></div>
  <div class="stat-card"><div class="stat-val" style="color:var(--success)"><%=asgDone%></div><div class="stat-lbl">Delivered</div></div>
</div>

<div class="tabs">
  <%-- Assign tab: STAFF ONLY --%>
  <% if (isStaff) { %>
  <div class="tab <%="assign".equals(activeTab)?"active":""%>" onclick="st('assign')">
    Assign Orders
    <%if(!packedOrders.isEmpty()){%>
    <span style="background:var(--danger);color:#fff;border-radius:10px;font-size:.68rem;padding:1px 6px;"><%=packedOrders.size()%></span>
    <%}%>
  </div>
  <% } %>
  <div class="tab <%="track".equals(activeTab)?"active":""%>"    onclick="st('track')">Assignments (<%=allAssign.size()%>)</div>
  <div class="tab <%="staff".equals(activeTab)?"active":""%>"    onclick="st('staff')">Partners (<%=allStaff.size()%>)</div>
  <%if(isAdmin){%>
  <div class="tab <%="addstaff".equals(activeTab)?"active":""%>" onclick="st('addstaff')">+ Add Partner</div>
  <%}%>
</div>

<%-- ═══════ ASSIGN (staff only) ═══════ --%>
<% if (isStaff) { %>
<div id="pane-assign" class="pane <%="assign".equals(activeTab)?"active":""%>">

  <%-- Info notice about the rule --%>
  <div class="notice notice-info">
    ℹ️ <strong>Assignment rules:</strong>
    You can only assign to a delivery partner who is <strong>🟢 Online</strong> and has
    <strong>no active delivery</strong> in progress. Offline and busy partners are disabled.
  </div>

  <%
    @SuppressWarnings("unchecked")
    List<Object[]> alreadyAssigned = (List<Object[]>) request.getAttribute("alreadyAssigned");
    if (alreadyAssigned == null) alreadyAssigned = new java.util.ArrayList<>();

    // Count truly available partners (online + free)
    long freeOnlineCount = allStaff.stream().filter(s ->
        "ONLINE".equalsIgnoreCase(s.getStatus()) && s.getPendingDeliveries() == 0
    ).count();
  %>

  <%if(packedOrders.isEmpty()){%>
    <div class="empty"><p>✅ No packed orders waiting for assignment.</p></div>
  <%}else if(freeOnlineCount == 0){%>
    <div class="alert alert-danger">
      ⚠ No delivery partners are currently <strong>online and available</strong>.
      All partners are either offline, on break, or busy with an active delivery.
    </div>
  <%}else{%>
    <div class="avail-legend">
      <span><span class="avail-dot" style="background:#27a96c"></span> Online & Free — can be assigned</span>
      <span><span class="avail-dot" style="background:#e6a817"></span> Online but Busy — has active order</span>
      <span><span class="avail-dot" style="background:#aaa"></span> Offline / On Break — unavailable</span>
    </div>
    <div class="assign-grid">
    <%for(Bill b:packedOrders){
        boolean isCOD="COD".equals(b.getPaymentMethod())||"Cash".equals(b.getPaymentMethod());
    %>
    <div class="assign-card">
      <div class="oid">#BILL-<%=b.getBillId()%></div>
      <div class="meta">
        <strong><%=b.getCustomerName()!=null?b.getCustomerName():"—"%></strong>
        · ₹<%=String.format("%.2f",b.getTotalAmount())%>
        · <span style="color:<%=isCOD?"var(--orange)":"var(--success)"%>">
            <%=isCOD?"💵 COD":"✅ Paid"%>
          </span>
      </div>
      <%if(b.getShippingAddress()!=null&&!b.getShippingAddress().isEmpty()){%>
      <div class="addr">📍 <%=b.getShippingAddress()%></div>
      <%}%>
      <form method="post" action="adminDelivery">
        <input type="hidden" name="action"  value="assign">
        <input type="hidden" name="orderId" value="<%=b.getBillId()%>">
        <select name="staffId" required id="sel_<%=b.getBillId()%>"
                onchange="updateAssignBtn(<%=b.getBillId()%>, this)">
          <option value="">— Select Delivery Partner —</option>
          <%for(User s : allStaff){
              boolean isOnline  = "ONLINE".equalsIgnoreCase(s.getStatus());
              boolean isOnBreak = "BREAK".equalsIgnoreCase(s.getStatus());
              boolean hasDel    = s.getPendingDeliveries() > 0;
              boolean canAssign = isOnline && !hasDel;
              String  label;
              if (canAssign) {
                  label = "🟢 " + s.getFullName() + " — Available";
              } else if (isOnline && hasDel) {
                  label = "🟡 " + s.getFullName() + " — Busy (1 active order)";
              } else if (isOnBreak) {
                  label = "⏸ " + s.getFullName() + " — On Break";
              } else {
                  label = "⚫ " + s.getFullName() + " — Offline";
              }
          %>
          <option value="<%=s.getId()%>"
                  <%=!canAssign?"disabled":""%>
                  data-available="<%=canAssign%>">
            <%=label%>
          </option>
          <%}%>
        </select>
        <button type="submit" class="btn btn-assign"
                id="btn_<%=b.getBillId()%>" disabled
                onclick="return confirmAssign(<%=b.getBillId()%>)">
          🚚 Assign &amp; Dispatch
        </button>
      </form>
    </div>
    <%}%>
    </div>
  <%}%>

  <%-- Already Assigned section --%>
  <% if (!alreadyAssigned.isEmpty()) { %>
  <div style="margin-top:24px;">
    <h3 style="font-size:.88rem;color:var(--muted);text-transform:uppercase;
        letter-spacing:.06em;margin-bottom:12px;padding-bottom:8px;border-bottom:1px solid var(--border);">
      ✅ Already Assigned Orders
    </h3>
    <div class="assign-grid">
    <% for (Object[] a : alreadyAssigned) { %>
    <div class="assign-card" style="border-color:#a8d5b8;background:#f0fdf4;">
      <div class="oid">#BILL-<%= a[0] %></div>
      <div style="font-size:.82rem;margin-bottom:5px;">👤 <strong><%= a[4] %></strong></div>
      <div style="font-size:.82rem;color:var(--success);font-weight:600;margin-bottom:8px;">
        🚚 Assigned to: <strong><%= a[2] %> <%= a[3] %></strong>
      </div>
      <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;">
        <span class="badge b-prog"><%= a[1].toString().replace("_"," ") %></span>
        <span style="font-size:.72rem;color:var(--muted);"><%= a[5] %></span>
      </div>
      <div style="background:#dcfce7;border:1px solid #a8d5b8;border-radius:7px;
           padding:7px 10px;font-size:.78rem;color:#155724;text-align:center;">
        ✅ In Progress — Cannot reassign
      </div>
    </div>
    <% } %>
    </div>
  </div>
  <% } %>

</div>
<% } /* end isStaff assign pane */ %>

<%-- ═══════ TRACK ═══════ --%>
<div id="pane-track" class="pane <%="track".equals(activeTab)?"active":""%>">
<%if(allAssign.isEmpty()){%>
  <div class="empty"><p>No assignments yet.</p></div>
<%}else{%>
  <table class="dt"><thead><tr>
    <th>Bill</th><th>Customer</th><th>Partner</th><th>Payment</th><th>Status</th><th>Assigned</th><th>Delivered</th>
  </tr></thead><tbody>
  <%for(DeliveryAssignment a:allAssign){
    String ds=a.getDeliveryStatus()!=null?a.getDeliveryStatus():"ASSIGNED";
    String db="DELIVERED".equals(ds)?"b-del":"PICKED_UP".equals(ds)||"OUT_FOR_DELIVERY".equals(ds)?"b-prog":"b-new";%>
  <tr>
    <td><strong>#BILL-<%=a.getOrderId()%></strong></td>
    <td><%=a.getCustomerName()%><br><span style="font-size:.72rem;color:var(--muted)"><%=a.getCustomerPhone()%></span></td>
    <td><%=a.getStaffName()%></td>
    <td style="color:<%="COD".equals(a.getPaymentMethod())?"var(--orange)":"var(--success)"%>;font-weight:600;">
      <%=a.getPaymentMethod()%>
      <%if(a.isCodCollected()){%><br><span style="font-size:.72rem;color:var(--success)">💰 ₹<%=a.getCodAmount()%></span><%}%>
    </td>
    <td><span class="badge <%=db%>"><%=ds.replace("_"," ")%></span></td>
    <td style="font-size:.74rem;color:var(--muted)"><%=a.getAssignedAt()%></td>
    <td style="font-size:.74rem;color:var(--muted)"><%=a.getDeliveredAt()!=null?a.getDeliveredAt():"—"%></td>
  </tr>
  <%}%></tbody></table>
<%}%>
</div>

<%-- ═══════ STAFF LIST ═══════ --%>
<div id="pane-staff" class="pane <%="staff".equals(activeTab)?"active":""%>">
  <%if(isStaff){%>
  <div class="notice notice-info">
    👁 View only. Contact admin to add, edit, or remove delivery partners.
  </div>
  <%}%>
  <%if(allStaff.isEmpty()){%>
    <div class="empty"><p>No delivery partners added yet.</p></div>
  <%}else{%>
  <table class="dt"><thead><tr>
    <th>Name</th><th>Phone</th><th>Vehicle</th>
    <th>Status</th>
    <th>Availability</th>
    <th>Wallet</th>
    <th>Hrs Today</th>
    <th>Active</th><th>Delivered</th><th>Location</th>
    <%if(isAdmin){%><th>Actions</th><%}%>
  </tr></thead><tbody>
  <%for(User s:allStaff){
    boolean sOnline  = "ONLINE".equalsIgnoreCase(s.getStatus());
    boolean sOnBreak = "BREAK".equalsIgnoreCase(s.getStatus());
    boolean sBusy    = s.getPendingDeliveries() > 0;

    java.math.BigDecimal staffWallet = java.math.BigDecimal.ZERO;
    java.math.BigDecimal staffHrs    = java.math.BigDecimal.ZERO;
    try {
        com.sibs.dao.WalletDAO wdao = new com.sibs.dao.WalletDAO();
        staffWallet = wdao.getWalletBalance(s.getId());
        staffHrs    = wdao.getTodayHours(s.getId());
    } catch(Exception ignored){}
  %>
  <tr>
    <td><strong><%=s.getFullName()%></strong><br><span style="font-size:.72rem;color:var(--muted)"><%=s.getUsername()%></span></td>
    <td><%=s.getPhone()%></td>
    <td style="color:var(--muted)"><%=s.getVehicleNumber()!=null?s.getVehicleNumber():"—"%></td>
    <td><span class="badge <%=s.isActive()?"b-active":"b-inactive"%>"><%=s.isActive()?"Active":"Inactive"%></span></td>
    <td>
      <%if(sOnline && !sBusy){%>
        <span class="badge b-online">🟢 Free</span>
      <%}else if(sOnline && sBusy){%>
        <span class="badge" style="background:#fff8e0;color:#7a5c00;border:1px solid #f0d080;">🟡 Busy</span>
      <%}else if(sOnBreak){%>
        <span class="badge b-break">⏸ On Break</span>
      <%}else{%>
        <span class="badge b-offline">⚫ Offline</span>
      <%}%>
    </td>
    <td style="font-weight:700;color:#7c3aed">₹<%=staffWallet.toPlainString()%></td>
    <td style="font-weight:700;color:var(--teal)"><%=staffHrs.setScale(1, java.math.RoundingMode.HALF_UP)%> h</td>
    <td style="text-align:center;font-weight:700;color:var(--warning)"><%=s.getPendingDeliveries()%></td>
    <td style="text-align:center;font-weight:700;color:var(--success)"><%=s.getCompletedDeliveries()%></td>
    <td style="font-size:.74rem">
      <%if(s.getCurrentLat()!=0){%>
      <a href="https://maps.google.com/?q=<%=s.getCurrentLat()%>,<%=s.getCurrentLng()%>" target="_blank" style="color:var(--teal)">📍 Map</a>
      <%}else{%>—<%}%>
    </td>
    <%if(isAdmin){%>
    <td>
      <button class="btn btn-edit" onclick="openEditModal(
        <%=s.getId()%>,
        '<%=s.getFirstName().replace("'","\\\'")%>',
        '<%=s.getLastName()!=null?s.getLastName().replace("'","\\\'"):""%>',
        '<%=s.getPhone()%>',
        '<%=s.getEmail()!=null?s.getEmail():""%>',
        '<%=s.getVehicleNumber()!=null?s.getVehicleNumber():""%>',
        '<%=s.getStatus()%>')">Edit</button>
      <form method="post" action="adminDelivery" style="display:inline;"
            onsubmit="return confirm('Delete this delivery partner?')">
        <input type="hidden" name="action" value="deleteStaff">
        <input type="hidden" name="staffId" value="<%=s.getId()%>">
        <button type="submit" class="btn btn-danger">Delete</button>
      </form>
    </td>
    <%}%>
  </tr>
  <%}%></tbody></table>
  <%}%>
</div>

<%-- ═══════ ADD STAFF (admin only) ═══════ --%>
<%if(isAdmin){%>
<div id="pane-addstaff" class="pane <%="addstaff".equals(activeTab)?"active":""%>">
  <div class="form-card">
    <h3>Add New Delivery Partner</h3>
    <p style="font-size:.84rem;color:var(--muted);margin-bottom:16px;">Login credentials will be emailed automatically.</p>
    <form method="post" action="adminDelivery">
      <input type="hidden" name="action" value="addStaff">
      <div class="form-grid2">
        <div class="fg"><label>First Name *</label><input type="text" name="firstName" placeholder="First name" required></div>
        <div class="fg"><label>Last Name</label><input type="text" name="lastName" placeholder="Last name"></div>
        <div class="fg"><label>Phone *</label><input type="text" name="phone" placeholder="10-digit mobile" required></div>
        <div class="fg"><label>Email (for credentials)</label><input type="email" name="email" placeholder="delivery@example.com"></div>
        <div class="fg"><label>Gender</label>
          <select name="gender"><option value="Male">Male</option><option value="Female">Female</option><option value="Other">Other</option></select>
        </div>
        <div class="fg"><label>Vehicle Number</label><input type="text" name="vehicleNumber" placeholder="e.g. TS09AB1234"></div>
        <div class="fg"><label>Login Username *</label><input type="text" name="username" placeholder="unique username" required></div>
        <div class="fg"><label>Login Password *</label><input type="password" name="password" placeholder="strong password" required></div>
      </div>
      <button type="submit" class="btn btn-gold" style="margin-top:14px;padding:11px 28px;width:auto;">+ Add Delivery Partner</button>
    </form>
  </div>
</div>
<%}%>

</div><!-- /container -->

<%-- Edit Modal (admin only) --%>
<%if(isAdmin){%>
<div class="modal-overlay" id="editModal">
  <div class="modal">
    <h3>Edit Delivery Partner</h3>
    <form method="post" action="adminDelivery">
      <input type="hidden" name="action" value="editStaff">
      <input type="hidden" name="staffId" id="edit_staffId">
      <div class="form-grid2">
        <div class="fg"><label>First Name</label><input type="text" name="firstName" id="edit_firstName"></div>
        <div class="fg"><label>Last Name</label><input type="text" name="lastName" id="edit_lastName"></div>
        <div class="fg"><label>Phone</label><input type="text" name="phone" id="edit_phone"></div>
        <div class="fg"><label>Email</label><input type="email" name="email" id="edit_email"></div>
        <div class="fg"><label>Vehicle</label><input type="text" name="vehicleNumber" id="edit_vehicle"></div>
        <div class="fg"><label>Status</label>
          <select name="status" id="edit_status">
  <option value="ACTIVE">Active</option>
  <option value="INACTIVE">Inactive</option>
</select>
        </div>
      </div>
      <div style="display:flex;gap:10px;margin-top:14px;">
        <button type="submit" class="btn btn-assign" style="flex:2;">💾 Save Changes</button>
        <button type="button" class="btn btn-edit" onclick="closeEditModal()" style="flex:1;">Cancel</button>
      </div>
    </form>
  </div>
</div>
<%}%>

<script>
// ── Tab switching ─────────────────────────────────────────────────────────
function st(n) {
    document.querySelectorAll('.tab').forEach(function(t){
        t.classList.toggle('active', t.textContent.trim().toLowerCase().startsWith(
            n === 'assign' ? 'assign' :
            n === 'track'  ? 'assign' :   // won't match — we rely on data approach
            n
        ));
    });
    document.querySelectorAll('.pane').forEach(function(p){ p.classList.remove('active'); });
    var el = document.getElementById('pane-'+n);
    if (el) el.classList.add('active');
    // Update tab active state by matching pane id to onclick
    document.querySelectorAll('.tab').forEach(function(t){
        var fn = t.getAttribute('onclick');
        if (fn && fn.includes("'"+n+"'")) t.classList.add('active');
        else t.classList.remove('active');
    });
}

// ── Assignment dropdown → enable button only if available partner selected ─
function updateAssignBtn(billId, selectEl) {
    var btn = document.getElementById('btn_' + billId);
    if (!btn) return;
    var selected = selectEl.options[selectEl.selectedIndex];
    var isAvail  = selected && selected.getAttribute('data-available') === 'true';
    btn.disabled = !isAvail;
}

// ── Confirm before assigning ──────────────────────────────────────────────
function confirmAssign(billId) {
    var sel  = document.getElementById('sel_' + billId);
    var name = sel ? sel.options[sel.selectedIndex].text : 'this partner';
    return confirm('Assign order #BILL-' + billId + ' to ' + name.replace(/🟢\s*/,'') + '?');
}

// ── Edit modal ────────────────────────────────────────────────────────────
function openEditModal(id,fn,ln,phone,email,vehicle,status) {
    document.getElementById('edit_staffId').value   = id;
    document.getElementById('edit_firstName').value = fn;
    document.getElementById('edit_lastName').value  = ln;
    document.getElementById('edit_phone').value     = phone;
    document.getElementById('edit_email').value     = email;
    document.getElementById('edit_vehicle').value   = vehicle;
    document.getElementById('edit_status').value    = status;
    document.getElementById('editModal').classList.add('active');
}
function closeEditModal() {
    document.getElementById('editModal').classList.remove('active');
}
var em = document.getElementById('editModal');
if (em) em.addEventListener('click', function(e){ if(e.target===this) closeEditModal(); });
</script>
</body></html>
