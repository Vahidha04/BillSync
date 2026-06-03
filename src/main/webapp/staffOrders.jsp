<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.model.Bill, java.util.List, java.math.BigDecimal, java.text.SimpleDateFormat, java.sql.*, com.sibs.dao.DBConnection" %>
<%
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equalsIgnoreCase("admin") && !role.equalsIgnoreCase("staff"))) {
        response.sendRedirect("login.jsp?msg=access_denied"); return;
    }
    boolean isAdmin = role.equalsIgnoreCase("admin");
    boolean isStaff = role.equalsIgnoreCase("staff");

    List<Bill> bills   = (List<Bill>) request.getAttribute("bills");
    BigDecimal revenue = (BigDecimal) request.getAttribute("todayRevenue");
    Integer todayCount = (Integer)    request.getAttribute("todayCount");
    if (bills      == null) bills      = new java.util.ArrayList<>();
    if (revenue    == null) revenue    = BigDecimal.ZERO;
    if (todayCount == null) todayCount = 0;

    String activeTab = request.getParameter("tab") != null ? request.getParameter("tab") : "orders";
    String msg = request.getParameter("msg");

    SimpleDateFormat sdf  = new SimpleDateFormat("dd MMM yyyy, hh:mm");
    SimpleDateFormat sdf2 = new SimpleDateFormat("dd MMM, hh:mm a");

    // ── Check-in gate: query attendance_logs for today ────────────────────
    boolean staffCheckedIn = false;
    String  checkinTimeStr = "";
    if (isStaff) {
        int staffUserId = 0;
        Object uid = session.getAttribute("userId");
        if (uid != null) staffUserId = (Integer) uid;

        try (Connection ac = DBConnection.getConnection();
             PreparedStatement ap = ac.prepareStatement(
                 "SELECT punch_in FROM attendance_logs " +
                 "WHERE user_id = ? AND log_date = CURDATE() AND punch_out IS NULL " +
                 "ORDER BY log_id DESC LIMIT 1")) {
            ap.setInt(1, staffUserId);
            ResultSet ars = ap.executeQuery();
            if (ars.next()) {
                staffCheckedIn = true;
                if (ars.getTimestamp("punch_in") != null)
                    checkinTimeStr = new SimpleDateFormat("hh:mm a").format(ars.getTimestamp("punch_in"));
            }
        } catch (Exception ignored) {}
    }

    // Load requests
    java.util.List<java.util.Map<String,String>> allRequests = new java.util.ArrayList<>();
    try (Connection rc = DBConnection.getConnection();
         PreparedStatement rp = rc.prepareStatement(
             "SELECT r.request_id AS id, r.order_id AS bill_id, r.request_type, r.reason, r.status, " +
             "r.admin_remarks, r.requested_at AS created_at, b.customer_name, 'ORDER' AS source, " +
             "NULL AS product_name, '0' AS refund_amount " +
             "FROM order_requests r JOIN bills b ON b.bill_id = r.order_id " +
             "UNION ALL " +
             "SELECT oir.id, oir.bill_id, oir.request_type, oir.reason, oir.status, oir.admin_remarks, " +
             "oir.created_at, b.customer_name, 'ITEM' AS source, oir.product_name, " +
             "CAST(COALESCE(oir.refund_amount,0) AS CHAR) " +
             "FROM order_item_requests oir JOIN bills b ON b.bill_id = oir.bill_id " +
             "ORDER BY FIELD(status,'PENDING','APPROVED','REJECTED'), created_at DESC LIMIT 300")) {
        ResultSet rrs = rp.executeQuery();
        while (rrs.next()) {
            java.util.Map<String,String> m = new java.util.HashMap<>();
            m.put("requestId",    rrs.getString("id"));
            m.put("orderId",      rrs.getString("bill_id"));
            m.put("requestType",  rrs.getString("request_type"));
            m.put("reason",       rrs.getString("reason")        != null ? rrs.getString("reason")        : "");
            m.put("status",       rrs.getString("status"));
            m.put("adminRemarks", rrs.getString("admin_remarks") != null ? rrs.getString("admin_remarks") : "");
            m.put("createdAt",    rrs.getString("created_at"));
            m.put("customerName", rrs.getString("customer_name"));
            m.put("source",       rrs.getString("source"));
            m.put("productName",  rrs.getString("product_name") != null ? rrs.getString("product_name") : "");
            m.put("refundAmount", rrs.getString("refund_amount") != null ? rrs.getString("refund_amount") : "0");
            allRequests.add(m);
        }
    } catch (Exception ignored) {}

    long pendingReqCount = allRequests.stream().filter(r -> "PENDING".equals(r.get("status"))).count();

    // Stats
    long placed=0, confirmed=0, delivered=0, cancelled=0;
    for (Bill b : bills) {
        String os = b.getOrderStatus() != null ? b.getOrderStatus() : "PENDING";
        if ("PENDING".equals(os) || os.isEmpty()) placed++;
        else if ("CONFIRMED".equals(os)||"PROCESSING".equals(os)||"PACKED".equals(os)||"SHIPPED".equals(os)||"OUT_FOR_DELIVERY".equals(os)) confirmed++;
        else if ("DELIVERED".equals(os)) delivered++;
        else if ("CANCELLED".equals(os)) cancelled++;
    }

    java.util.List<Bill> toPack = new java.util.ArrayList<>();
    for (Bill b : bills) {
        String os = b.getOrderStatus() != null ? b.getOrderStatus() : "PENDING";
        if ("CONFIRMED".equals(os) || "PROCESSING".equals(os) || "PENDING".equals(os) || "PARTIAL_CANCEL".equals(os)) toPack.add(b);
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Orders Management</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{--teal:#0a7e74;--gold:#a07000;--dark:#f4f6f5;--card:#ffffff;--border:#dde8e6;--text:#1a2e2c;--muted:#5a7a77;--success:#1a8a45;--danger:#c0392b;--warning:#b87800;}
*{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--dark);color:var(--text);font-family:'DM Sans',sans-serif;}
header{background:var(--teal);padding:14px 28px;display:flex;align-items:center;justify-content:space-between;}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.35rem;}
header a{color:rgba(255,255,255,0.85);font-size:.84rem;text-decoration:none;}
.container{max-width:1100px;margin:0 auto;padding:22px 18px;}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:20px;}
@media(max-width:700px){.stats{grid-template-columns:1fr 1fr;}}
.stat-card{background:var(--card);border:1px solid var(--border);border-radius:10px;padding:15px;text-align:center;}
.stat-val{font-size:1.6rem;font-weight:700;color:var(--teal);}
.stat-lbl{font-size:.7rem;color:var(--muted);text-transform:uppercase;margin-top:3px;}
.tabs{display:flex;border-bottom:2px solid var(--border);margin-bottom:20px;flex-wrap:wrap;}
.tab{padding:10px 20px;cursor:pointer;color:var(--muted);font-size:.86rem;font-weight:500;border-bottom:2px solid transparent;margin-bottom:-2px;transition:.2s;}
.tab.active,.tab:hover{color:var(--teal);border-bottom-color:var(--teal);}
.bc{display:inline-block;background:var(--danger);color:#fff;border-radius:10px;font-size:.68rem;padding:1px 6px;margin-left:4px;vertical-align:middle;}
.pane{display:none;}
.pane.active{display:block;}
.filter-bar{display:flex;gap:9px;flex-wrap:wrap;margin-bottom:14px;}
.filter-bar input,.filter-bar select{background:#fff;border:1px solid var(--border);border-radius:7px;color:var(--text);padding:7px 11px;font-family:'DM Sans',sans-serif;font-size:.84rem;}
.dt{width:100%;border-collapse:collapse;background:var(--card);border-radius:10px;overflow:hidden;border:1px solid var(--border);}
.dt th{padding:11px 13px;border-bottom:2px solid var(--teal);color:var(--muted);text-align:left;font-size:.74rem;text-transform:uppercase;background:#eef6f4;}
.dt td{padding:11px 13px;border-bottom:1px solid var(--border);font-size:.86rem;color:var(--text);}
.dt tr:last-child td{border-bottom:none;}
.dt tr:hover td{background:#f4f9f8;}
.badge{display:inline-block;padding:3px 9px;border-radius:20px;font-size:.72rem;font-weight:600;}
.b-pending{background:#fff8e0;color:#7a5c00;}
.b-confirmed{background:#e0f0ff;color:#0c4080;}
.b-packed{background:#e6eeff;color:#1a3a8a;}
.b-shipped{background:#e8f5f3;color:var(--teal);}
.b-delivered{background:#e6f5ec;color:#155a30;}
.b-cancelled{background:#fdf0ee;color:#8b2010;}
.b-paid{background:#e6f5ec;color:#155a30;}
.b-cod{background:#fff8e0;color:#7a5c00;}
.btn{padding:6px 13px;border-radius:7px;font-size:.8rem;font-weight:600;cursor:pointer;border:none;text-decoration:none;display:inline-block;}
.btn-teal{background:var(--teal);color:#fff;}
.btn-success{background:var(--success);color:#fff;}
.btn-danger{background:var(--danger);color:#fff;}
.btn-sm{padding:5px 10px;font-size:.76rem;}
.alert{padding:11px 14px;border-radius:8px;margin-bottom:14px;font-size:.88rem;}
.alert-success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30;}
.alert-danger{background:#fdf0ee;border:1px solid #f5c6c0;color:#8b2010;}
.inline-form{display:flex;gap:6px;align-items:center;flex-wrap:wrap;}
.inline-form input{background:#fff;border:1px solid var(--border);border-radius:6px;color:var(--text);padding:4px 8px;font-family:'DM Sans',sans-serif;font-size:.78rem;min-width:100px;}
.b-refund{background:#fce7f3;color:#9d174d;}
.b-replace{background:#ede9fe;color:#6d28d9;}
.b-cancel{background:#fee2e2;color:#991b1b;}
.section-title{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.1rem;margin-bottom:12px;display:flex;align-items:center;gap:9px;}
.count-pill{background:var(--teal);color:#fff;border-radius:20px;padding:2px 11px;font-size:.75rem;font-family:'DM Sans',sans-serif;}
.order-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(290px,1fr));gap:13px;margin-bottom:32px;}
.order-card{background:var(--card);border:1px solid var(--border);border-radius:12px;padding:16px;box-shadow:0 2px 8px rgba(10,126,116,0.07);}
.oid{font-weight:700;font-size:.92rem;color:var(--teal);margin-bottom:3px;}
.odate{font-size:.75rem;color:var(--muted);margin-bottom:10px;}
.cust{font-size:.86rem;margin-bottom:6px;}
.addr{font-size:.8rem;background:#f4f6f5;border-left:3px solid var(--teal);padding:7px 10px;border-radius:0 6px 6px 0;margin-bottom:12px;line-height:1.5;word-break:break-word;}
.price-block{background:#eef6f4;border:1px solid #b8ddd8;border-radius:8px;padding:10px 13px;margin-bottom:12px;}
.price-row{display:flex;justify-content:space-between;font-size:.82rem;color:var(--muted);margin-bottom:4px;}
.price-row:last-child{margin-bottom:0;}
.price-divider{border:none;border-top:1px dashed #b8ddd8;margin:7px 0;}
.price-grand{display:flex;justify-content:space-between;font-size:.95rem;font-weight:700;color:var(--teal);}
.price-dc-badge{font-size:.75rem;background:#e0f0ee;color:var(--teal);border:1px solid #b8ddd8;padding:2px 8px;border-radius:12px;}
.pay-badge{font-size:.82rem;margin-bottom:12px;font-weight:600;}
.pay-cod{color:var(--warning);}
.pay-online{color:var(--success);}
.btn-pack{background:#c8a000;color:#fff;width:100%;}
.btn-pack:hover:not(:disabled){background:#a07000;}
.btn-ship{background:var(--teal);color:#fff;width:100%;}
.btn-ship:hover:not(:disabled){background:#085c55;}
.btn-view{background:var(--dark);color:var(--text);border:1px solid var(--border);padding:6px 13px;font-size:.78rem;}
.btn-actions{display:flex;gap:7px;align-items:center;}
.empty{text-align:center;padding:30px;color:var(--muted);background:var(--card);border-radius:12px;border:1px solid var(--border);margin-bottom:28px;}

/* ── Check-in gate styles ──────────────────────────────────── */
.checkin-banner{
    display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px;
    padding:13px 18px;border-radius:10px;margin-bottom:18px;font-size:.88rem;font-weight:500;
}
.checkin-banner.not-in{
    background:#fff8e0;border:1.5px solid #e6c200;color:#7a5c00;
}
.checkin-banner.checked-in{
    background:#e6f5ec;border:1.5px solid #a8d5b8;color:#155a30;
}
.checkin-banner .banner-left{display:flex;align-items:center;gap:9px;}
.checkin-banner .banner-icon{font-size:1.3rem;}
.btn-checkin{background:var(--teal);color:#fff;padding:7px 16px;border-radius:7px;font-size:.82rem;font-weight:600;cursor:pointer;border:none;}
.btn-checkin:hover{background:#085c55;}

/* Disabled pack button when not checked in */
button.btn-pack:disabled,button.btn-pack[disabled]{
    background:#ccc;color:#888;cursor:not-allowed;opacity:.7;
}
/* Gate overlay on entire pane */
.gated-pane{position:relative;}
.gate-overlay{
    position:absolute;inset:0;background:rgba(244,246,245,0.82);
    border-radius:12px;z-index:10;
    display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;
    backdrop-filter:blur(2px);
    padding:30px;text-align:center;
}
.gate-overlay .gate-icon{font-size:2.4rem;}
.gate-overlay p{color:var(--text);font-size:.95rem;font-weight:500;max-width:320px;line-height:1.5;}
.gate-overlay .btn-checkin-big{
    background:var(--teal);color:#fff;padding:10px 26px;border-radius:8px;
    font-size:.9rem;font-weight:700;cursor:pointer;border:none;margin-top:4px;
}
.gate-overlay .btn-checkin-big:hover{background:#085c55;}
</style>
</head>
<body>
<header>
    <h1>Orders Management</h1>
    <a href="<%= isAdmin ? "adminDashboard.jsp" : "staffDashboard.jsp" %>">← Dashboard</a>
</header>

<div class="container">
    <% if ("updated".equals(msg)) { %><div class="alert alert-success">✔ Order updated.</div><% } %>
    <% if ("cancelled".equals(msg)) { %><div class="alert alert-success">✔ Order cancelled, stock restored.</div><% } %>
    <% if ("not_checked_in".equals(msg)) { %><div class="alert alert-danger">⚠ You must check in before performing that action.</div><% } %>

    <%-- ── Check-in Banner (staff only) ── --%>
    <% if (isStaff) { %>
    <div class="checkin-banner <%= staffCheckedIn ? "checked-in" : "not-in" %>" id="checkinBanner">
        <div class="banner-left">
            <span class="banner-icon"><%= staffCheckedIn ? "✅" : "⚠️" %></span>
            <span id="bannerText">
                <% if (staffCheckedIn) { %>
                    Checked in for today<% if (!checkinTimeStr.isEmpty()) { %> at <strong><%= checkinTimeStr %></strong><% } %> — you can process orders and requests.
                <% } else { %>
                    You are <strong>not checked in</strong> today. Check in to pack orders and handle customer requests.
                <% } %>
            </span>
        </div>
        <% if (!staffCheckedIn) { %>
        <button class="btn-checkin" onclick="doCheckin()">🕐 Check In Now</button>
        <% } %>
    </div>
    <% } %>

    <div class="stats">
        <div class="stat-card"><div class="stat-val"><%= bills.size() %></div><div class="stat-lbl">Total Orders</div></div>
        <div class="stat-card"><div class="stat-val"><%= confirmed+placed %></div><div class="stat-lbl">In Progress</div></div>
        <div class="stat-card"><div class="stat-val"><%= delivered %></div><div class="stat-lbl">Delivered</div></div>
        <div class="stat-card"><div class="stat-val" style="color:var(--success);">₹<%= revenue.toPlainString() %></div><div class="stat-lbl">Today's Revenue</div></div>
    </div>

    <div class="tabs">
        <div class="tab <%= "orders".equals(activeTab)?"active":"" %>" onclick="switchTab('orders')">
            All Orders (<%= bills.size() %>)
        </div>
        <% if (isStaff) { %>
        <div class="tab <%= "process".equals(activeTab)?"active":"" %>" onclick="switchTab('process')">
            Process Orders
            <% if (toPack.size() > 0) { %><span class="bc"><%= toPack.size() %></span><% } %>
        </div>
        <div class="tab <%= "requests".equals(activeTab)?"active":"" %>" onclick="switchTab('requests')">
            Customer Requests
            <% if (pendingReqCount > 0) { %><span class="bc"><%= pendingReqCount %></span><% } %>
        </div>
        <% } %>
    </div>

    <!-- ═══ ALL ORDERS ═══ -->
    <div id="pane-orders" class="pane <%= "orders".equals(activeTab)?"active":"" %>">
        <div class="filter-bar">
            <input type="text" id="searchInp" placeholder="Search bill ID or customer…" oninput="filterBills()">
            <select id="statusSel" onchange="filterBills()">
                <option value="">All Statuses</option>
                <option>PENDING</option><option>CONFIRMED</option><option>PACKED</option>
                <option>SHIPPED</option><option>OUT_FOR_DELIVERY</option><option>DELIVERED</option><option>CANCELLED</option>
            </select>
        </div>
        <table class="dt" id="billsTable">
            <thead>
                <tr><th>Bill ID</th><th>Customer</th><th>Amount</th><th>Payment</th><th>Order Status</th><th>Date</th><th>Actions</th></tr>
            </thead>
            <tbody>
            <% for (Bill b : bills) {
                String os  = b.getOrderStatus() != null ? b.getOrderStatus() : "PENDING";
                String bc2 = "CONFIRMED".equals(os)||"PROCESSING".equals(os) ? "b-confirmed"
                           : "PACKED".equals(os) ? "b-packed"
                           : "SHIPPED".equals(os)||"OUT_FOR_DELIVERY".equals(os) ? "b-shipped"
                           : "DELIVERED".equals(os) ? "b-delivered"
                           : "CANCELLED".equals(os) ? "b-cancelled" : "b-pending";
                String ps2  = b.getPaymentStatus() != null ? b.getPaymentStatus() : "";
                boolean isCOD2 = "COD".equals(b.getPaymentMethod())||"Cash".equals(b.getPaymentMethod())||"Cash on Delivery".equals(b.getPaymentMethod());
                String pbc2 = "PAID".equals(ps2)||"CONFIRMED".equals(ps2) ? "b-paid" : isCOD2 ? "b-cod" : "b-pending";
            %>
            <tr data-search="<%= b.getBillId() %> <%= b.getCustomerName()!=null?b.getCustomerName().toLowerCase():"" %>"
                data-status="<%= os %>">
                <td><strong>#BILL-<%= b.getBillId() %></strong></td>
                <td><%= b.getCustomerName()!=null?b.getCustomerName():"—" %><br>
                    <span style="font-size:.74rem;color:var(--muted);"><%= b.getCustomerPhone()!=null?b.getCustomerPhone():"" %></span></td>
                <td style="color:var(--gold);font-weight:700;">₹<%= String.format("%.2f",b.getTotalAmount()) %></td>
                <td><%= b.getPaymentMethod()!=null?b.getPaymentMethod():"—" %><br>
                    <span class="badge <%= pbc2 %>" style="font-size:.68rem;margin-top:3px;display:inline-block;"><%= ps2.isEmpty()?"—":ps2 %></span></td>
                <td><span class="badge <%= bc2 %>"><%= os %></span></td>
                <td style="font-size:.78rem;color:var(--muted);"><%= b.getBillDate()!=null?sdf.format(b.getBillDate()):"—" %></td>
                <td>
                    <div style="display:flex;gap:6px;flex-wrap:wrap;align-items:center;">
                        <a href="billing?action=view&billId=<%= b.getBillId() %>" class="btn btn-teal btn-sm">View Bill</a>
                        <a href="invoiceGenerator.jsp?billId=<%= b.getBillId() %>" class="btn btn-sm" style="background:#eee;color:var(--text);">🖨 Invoice</a>
                    </div>
                </td>
            </tr>
            <% } %>
            </tbody>
        </table>
    </div>

    <!-- ═══ PROCESS ORDERS (staff only) — GATED ═══ -->
    <% if (isStaff) { %>
    <div id="pane-process" class="pane <%= "process".equals(activeTab)?"active":"" %>">

        <%-- Gate overlay shown when not checked in --%>
        <% if (!staffCheckedIn) { %>
        <div class="gated-pane" style="min-height:220px;position:relative;">
            <div class="gate-overlay" id="processGate">
                <div class="gate-icon">🔒</div>
                <p>You need to <strong>check in</strong> before you can pack or process orders.</p>
                <button class="btn-checkin-big" onclick="doCheckin()">🕐 Check In Now</button>
            </div>
            <div style="filter:blur(3px);pointer-events:none;opacity:.5;">
        <% } %>

        <h2 class="section-title">📦 To Pack <span class="count-pill"><%= toPack.size() %></span></h2>
        <% if (toPack.isEmpty()) { %>
        <div class="empty">No confirmed orders waiting to be packed.</div>
        <% } else { %>
        <div class="order-grid">
        <% for (Bill b : toPack) {
            boolean isCOD = "COD".equals(b.getPaymentMethod()) || "Cash".equals(b.getPaymentMethod()) || "Cash on Delivery".equals(b.getPaymentMethod());
            double itemsTotal  = b.getTotalAmount();
            double delivCharge = 0;
            try { delivCharge = b.getDeliveryCharge().doubleValue(); } catch(Exception e2) { delivCharge = 0; }
            double grandTotal  = itemsTotal + delivCharge;
        %>
        <div class="order-card">
            <div class="oid">#BILL-<%= b.getBillId() %></div>
            <div class="odate"><%= b.getBillDate()!=null?sdf2.format(b.getBillDate()):"—" %></div>
            <div class="cust"><strong><%= b.getCustomerName()!=null?b.getCustomerName():"—" %></strong>
                &nbsp;·&nbsp; <%= b.getCustomerPhone()!=null?b.getCustomerPhone():"" %></div>
            <% if (b.getShippingAddress()!=null && !b.getShippingAddress().trim().isEmpty()) { %>
            <div class="addr">📍 <%= b.getShippingAddress().replace("\n"," · ") %></div>
            <% } %>
            <div class="price-block">
                <div class="price-row"><span>Items subtotal</span><span>₹<%= String.format("%.2f", itemsTotal) %></span></div>
                <% if (delivCharge > 0) { %>
                <div class="price-row"><span>Delivery charge <span class="price-dc-badge">+DC</span></span><span>₹<%= String.format("%.2f", delivCharge) %></span></div>
                <% } else { %>
                <div class="price-row"><span>Delivery charge</span><span style="color:var(--success);font-weight:600;">FREE</span></div>
                <% } %>
                <hr class="price-divider">
                <div class="price-grand"><span>Grand Total</span><span>₹<%= String.format("%.2f", grandTotal) %></span></div>
            </div>
            <div class="pay-badge <%= isCOD?"pay-cod":"pay-online" %>">
                <%= isCOD ? "💵 COD — Collect ₹"+String.format("%.2f",grandTotal) : "✅ Paid Online — ₹"+String.format("%.2f",grandTotal) %>
            </div>
            <div class="btn-actions">
                <a href="billing?action=view&billId=<%= b.getBillId() %>" class="btn btn-view">View</a>
                <form method="post" action="orderManagement" style="flex:1;">
                    <input type="hidden" name="action"    value="updateStatus">
                    <input type="hidden" name="orderId"   value="<%= b.getBillId() %>">
                    <input type="hidden" name="newStatus" value="PACKED">
                    <input type="hidden" name="remarks"   value="Packed by staff">
                    <%-- Disabled at HTML level if not checked in; servlet also blocks server-side --%>
                    <button type="submit" class="btn btn-pack"
                        <%= !staffCheckedIn ? "disabled title='Check in first to pack orders'" : "" %>>
                        📦 Mark Packed
                    </button>
                </form>
            </div>
        </div>
        <% } %>
        </div>
        <% } %>

        <% if (!staffCheckedIn) { %>
            </div><%-- close blurred div --%>
        </div><%-- close gated-pane --%>
        <% } %>

    </div>
    <% } %>

    <!-- ═══ CUSTOMER REQUESTS (staff only) — GATED ═══ -->
    <% if (isStaff) { %>
    <div id="pane-requests" class="pane <%= "requests".equals(activeTab)?"active":"" %>">

        <% if (!staffCheckedIn) { %>
        <div class="gated-pane" style="min-height:200px;position:relative;">
            <div class="gate-overlay" id="requestsGate">
                <div class="gate-icon">🔒</div>
                <p>You need to <strong>check in</strong> before you can handle customer requests.</p>
                <button class="btn-checkin-big" onclick="doCheckin()">🕐 Check In Now</button>
            </div>
            <div style="filter:blur(3px);pointer-events:none;opacity:.5;">
        <% } %>

        <% if (allRequests.isEmpty()) { %>
        <div style="text-align:center;padding:40px;color:var(--muted);">
            <div style="font-size:2.5rem;margin-bottom:10px;">✅</div>
            <p>No customer requests yet.</p>
        </div>
        <% } else { %>
        <div style="margin-bottom:16px;display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px;">
            <span style="font-size:.88rem;color:var(--muted);"><%= pendingReqCount %> pending action<%= pendingReqCount!=1?"s":"" %></span>
            <% if (staffCheckedIn) { %>
            <a href="orderRequest.jsp" class="btn btn-teal">📨 Open Full Requests Manager →</a>
            <% } else { %>
            <button class="btn btn-teal" disabled style="opacity:.5;cursor:not-allowed;" title="Check in first">📨 Open Full Requests Manager →</button>
            <% } %>
        </div>
        <table class="dt">
            <thead>
                <tr><th>#</th><th>Bill</th><th>Source</th><th>Customer</th><th>Type</th><th>Reason</th><th>Refund</th><th>Status</th><th>Action</th></tr>
            </thead>
            <tbody>
            <% for (java.util.Map<String,String> r : allRequests) {
                String rStatus   = r.get("status");
                String rType     = r.get("requestType");
                String rSource   = r.get("source");
                String rProduct  = r.get("productName");
                String rRefund   = r.get("refundAmount");
                boolean isItem   = "ITEM".equals(rSource);
                double  refAmt   = 0;
                try { refAmt = Double.parseDouble(rRefund); } catch(Exception ignored2) {}
                String rBadge    = "APPROVED".equals(rStatus) ? "b-delivered"
                                 : "REJECTED".equals(rStatus) ? "b-cancelled" : "b-pending";
                String typeBadge = "REFUND".equals(rType)                                  ? "b-refund"
                                 : "REPLACE".equals(rType)||"REPLACEMENT".equals(rType) ? "b-replace" : "b-cancel";
            %>
            <tr>
                <td><strong>#<%= r.get("requestId") %></strong></td>
                <td><a href="billing?action=view&billId=<%= r.get("orderId") %>" style="color:var(--teal);font-weight:700;">#BILL-<%= r.get("orderId") %></a></td>
                <td>
                    <% if (isItem) { %>
                        <span style="background:#ede9fe;color:#6d28d9;border:1px solid #c4b5fd;padding:2px 8px;border-radius:12px;font-size:.72rem;font-weight:700;">Item</span>
                        <% if (!rProduct.isEmpty()) { %><div style="font-size:.74rem;color:var(--muted);margin-top:2px;"><%= rProduct %></div><% } %>
                    <% } else { %>
                        <span style="background:#dbeafe;color:#1e40af;border:1px solid #93c5fd;padding:2px 8px;border-radius:12px;font-size:.72rem;font-weight:700;">Order</span>
                    <% } %>
                </td>
                <td><%= r.get("customerName") %></td>
                <td><span class="badge <%= typeBadge %>"><%= rType %></span></td>
                <td style="max-width:140px;font-size:.8rem;color:var(--muted);word-break:break-word;"><%= r.get("reason").isEmpty() ? "—" : r.get("reason") %></td>
                <td><% if (refAmt > 0) { %><strong style="color:var(--teal);">₹<%= String.format("%.2f", refAmt) %></strong><% } else { %>—<% } %></td>
                <td><span class="badge <%= rBadge %>"><%= rStatus %></span></td>
                <td>
                    <% if ("PENDING".equals(rStatus)) { %>
                        <% if (staffCheckedIn) { %>
                            <a href="orderRequest.jsp" class="btn btn-teal btn-sm">⚡ Process</a>
                        <% } else { %>
                            <button class="btn btn-sm" disabled style="background:#ccc;color:#888;cursor:not-allowed;" title="Check in first">🔒 Locked</button>
                        <% } %>
                    <% } else { %>
                        <span style="font-size:.78rem;color:var(--muted);"><%= r.get("adminRemarks").isEmpty() ? "—" : r.get("adminRemarks") %></span>
                    <% } %>
                </td>
            </tr>
            <% } %>
            </tbody>
        </table>
        <% } %>

        <% if (!staffCheckedIn) { %>
            </div><%-- close blurred div --%>
        </div><%-- close gated-pane --%>
        <% } %>

    </div>
    <% } %>
</div>

<script>
function switchTab(name){
    document.querySelectorAll('.tab').forEach(function(t){
        t.classList.remove('active');
        if(t.getAttribute('onclick')==="switchTab('"+name+"')") t.classList.add('active');
    });
    document.querySelectorAll('.pane').forEach(function(p){p.classList.remove('active');});
    var el=document.getElementById('pane-'+name);
    if(el) el.classList.add('active');
}
function filterBills(){
    var s  = document.getElementById('searchInp').value.toLowerCase();
    var st = document.getElementById('statusSel').value;
    document.querySelectorAll('#billsTable tbody tr').forEach(function(r){
        var ms  = !s  || (r.getAttribute('data-search')||'').indexOf(s)  !== -1;
        var mst = !st || r.getAttribute('data-status') === st;
        r.style.display = (ms && mst) ? '' : 'none';
    });
}

/* ── Check-in redirect ── */
function doCheckin() {
    window.location.href = 'staffDashboard.jsp?tab=attendance';
}
</script>
</body>
</html>
