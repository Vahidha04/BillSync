<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.dao.BillDAO, com.sibs.model.Bill, java.util.List, java.math.BigDecimal" %>
<%@ page import="com.sibs.dao.DBConnection, java.sql.*, java.util.*" %>
<%@ page import="com.sibs.model.BillItem" %>
<%
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equalsIgnoreCase("admin") && !role.equalsIgnoreCase("staff"))) {
        response.sendRedirect("login.jsp?msg=access_denied"); return;
    }

    String successMsg = (String) session.getAttribute("requestSuccess");
    String errorMsg   = (String) session.getAttribute("requestError");
    session.removeAttribute("requestSuccess");
    session.removeAttribute("requestError");

    /* ══════════════════════════════════════════════════════════════════
       SECTION A — ITEM-LEVEL requests  (order_item_requests table)
       ══════════════════════════════════════════════════════════════════ */
    List<Object[]> itemRequests = new ArrayList<>();
    String itemSql =
        "SELECT r.id, r.bill_id, r.bill_item_id, r.product_name, r.quantity, " +
        "       r.request_type, r.refund_dest, r.reason, r.status, " +
        "       r.refund_amount, r.razorpay_refund_id, r.created_at, " +
        "       b.customer_name, b.customer_phone, b.razorpay_payment_id, " +
        "       b.payment_method, b.payment_status, b.order_status, " +
        "       (b.total_amount + COALESCE(b.delivery_charge,0)) AS bill_total, " +
        "       c.email AS customer_email " +
        "FROM order_item_requests r " +
        "JOIN bills b ON b.bill_id = r.bill_id " +
        "LEFT JOIN customers c ON c.id = b.customer_id " +
        "ORDER BY FIELD(r.status,'PENDING','APPROVED','REJECTED','PROCESSED'), r.created_at DESC " +
        "LIMIT 300";
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(itemSql);
         ResultSet rs = ps.executeQuery()) {
        while (rs.next()) {
            itemRequests.add(new Object[]{
                rs.getInt("id"),
                rs.getInt("bill_id"),
                rs.getInt("bill_item_id"),
                rs.getString("product_name"),
                rs.getInt("quantity"),
                rs.getString("request_type"),
                rs.getString("refund_dest"),
                rs.getString("reason"),
                rs.getString("status"),
                rs.getDouble("refund_amount"),
                rs.getString("razorpay_refund_id"),
                rs.getTimestamp("created_at"),
                rs.getString("customer_name"),
                rs.getString("customer_phone"),
                rs.getString("razorpay_payment_id"),
                rs.getString("payment_method"),
                rs.getString("payment_status"),
                rs.getString("order_status"),
                rs.getDouble("bill_total"),
                rs.getString("customer_email")
            });
        }
    } catch (Exception e) { e.printStackTrace(); }

    /* ══════════════════════════════════════════════════════════════════
       SECTION B — WHOLE-ORDER requests  (order_requests table)
       ══════════════════════════════════════════════════════════════════ */
    List<Object[]> requests = new ArrayList<>();
    String sql =
        "SELECT r.request_id, r.order_id, r.request_type, r.reason, r.status, " +
        "       r.requested_at, r.refund_destination, r.admin_remarks, " +
        "       b.customer_name, b.customer_phone, " +
        "       (b.total_amount + COALESCE(b.delivery_charge,0)) AS total_amount, " +
        "       b.payment_method, b.payment_status, b.order_status, " +
        "       b.shipping_address, b.razorpay_payment_id " +
        "FROM order_requests r " +
        "JOIN bills b ON b.bill_id = r.order_id " +
        "ORDER BY FIELD(r.status,'PENDING','APPROVED','REJECTED'), r.requested_at DESC " +
        "LIMIT 200";
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(sql);
         ResultSet rs = ps.executeQuery()) {
        while (rs.next()) {
            requests.add(new Object[]{
                rs.getInt("request_id"),
                rs.getInt("order_id"),
                rs.getString("request_type"),
                rs.getString("reason"),
                rs.getString("status"),
                rs.getTimestamp("requested_at"),
                rs.getString("refund_destination") != null ? rs.getString("refund_destination") : "bank",
                rs.getString("admin_remarks") != null ? rs.getString("admin_remarks") : "",
                rs.getString("customer_name"),
                rs.getString("customer_phone"),
                rs.getDouble("total_amount"),
                rs.getString("payment_method"),
                rs.getString("payment_status"),
                rs.getString("order_status"),
                rs.getString("shipping_address") != null ? rs.getString("shipping_address") : "–",
                rs.getString("razorpay_payment_id") != null ? rs.getString("razorpay_payment_id") : ""
            });
        }
    } catch (Exception e) { e.printStackTrace(); }

    /* ── Delivery staff dropdown ── */
    List<Object[]> deliveryStaff = new ArrayList<>();
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT id, CONCAT(first_name,' ',last_name) AS full_name " +
             "FROM users " +
             "WHERE role = 'delivery_staff' " +
             "AND status IN ('ACTIVE','ONLINE') " +
             "AND is_online = 1 " +
             "ORDER BY first_name");
         ResultSet rs = ps.executeQuery()) {
        while (rs.next())
            deliveryStaff.add(new Object[]{ rs.getInt("id"), rs.getString("full_name") });
    } catch (Exception e) { e.printStackTrace(); }
    BillDAO billDAO = new BillDAO();
    java.text.SimpleDateFormat sdf = new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a");

    long pendingItemCount  = itemRequests.stream().filter(r -> "PENDING".equals(r[8])).count();
    long pendingOrderCount = requests.stream().filter(r -> "PENDING".equals(r[4])).count();
    long totalPending      = pendingItemCount + pendingOrderCount;
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Order Requests</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --teal:#0a7e74;--teal-dk:#085c55;--teal-lt:#e8f5f3;
  --gold:#f0c040;--danger:#dc2626;--success:#16a34a;--warn:#d97706;
  --purple:#7c3aed;--gray:#6b7280;--blue:#1d4ed8;
  --bg:#f4f6f5;--card:#fff;--border:#dde8e6;--r:10px;
  --text:#1a2e2c;--muted:#5a7a77;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);}

/* ── Header ── */
.page-header{background:var(--teal);padding:14px 28px;display:flex;
  align-items:center;justify-content:space-between;}
.page-header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.3rem;}
.page-header a{color:rgba(255,255,255,.85);font-size:.84rem;text-decoration:none;}

.wrap{max-width:1280px;margin:0 auto;padding:24px 18px;}

/* ── Alerts ── */
.alert{padding:12px 18px;border-radius:var(--r);margin-bottom:16px;font-size:.9rem;font-weight:500;}
.alert-success{background:#dcfce7;color:#166534;border:1px solid #bbf7d0;}
.alert-error  {background:#fee2e2;color:#991b1b;border:1px solid #fecaca;}

/* ── Section headers ── */
.sec-head{display:flex;align-items:center;gap:10px;margin:28px 0 14px;
  padding-bottom:10px;border-bottom:2px solid var(--border);}
.sec-head h2{font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--teal);}
.sec-badge{background:var(--danger);color:#fff;border-radius:10px;
  font-size:.7rem;padding:2px 8px;font-weight:700;}

/* ── Tabs ── */
.tabs{display:flex;gap:4px;margin-bottom:18px;border-bottom:2px solid var(--border);flex-wrap:wrap;}
.tab{padding:9px 18px;cursor:pointer;font-size:.86rem;font-weight:600;
  color:var(--muted);border-bottom:2px solid transparent;margin-bottom:-2px;
  transition:.15s;user-select:none;}
.tab.active{color:var(--teal);border-bottom-color:var(--teal);}
.bc{display:inline-block;background:var(--danger);color:#fff;border-radius:10px;
  font-size:.66rem;padding:1px 6px;margin-left:4px;vertical-align:middle;}

/* ── Cards grid ── */
.req-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(370px,1fr));gap:16px;}
.req-card{background:var(--card);border:1px solid var(--border);border-radius:var(--r);
  overflow:hidden;box-shadow:0 2px 8px rgba(10,126,116,.06);display:flex;flex-direction:column;}
.req-card.item-card{border-left:4px solid var(--purple);}
.req-card.order-card{border-left:4px solid var(--teal);}
.req-card.approved-card{opacity:.78;}

/* Card header */
.card-head{padding:12px 16px;display:flex;align-items:center;
  justify-content:space-between;border-bottom:1px solid var(--border);background:var(--teal-lt);}
.card-head h3{font-size:.92rem;font-weight:700;display:flex;align-items:center;gap:7px;flex-wrap:wrap;}

/* Card body */
.card-body{padding:14px 16px;font-size:.83rem;line-height:1.7;flex:1;}
.dsec{background:#f8fafc;border-radius:7px;padding:10px 13px;margin-bottom:10px;}
.dsec h4{font-size:.72rem;font-weight:700;color:var(--muted);
  text-transform:uppercase;letter-spacing:.05em;margin-bottom:7px;}
.rrow{display:flex;gap:6px;margin-bottom:2px;font-size:.82rem;}
.rrow .lbl{min-width:120px;color:var(--gray);font-weight:600;flex-shrink:0;}

/* Card footer */
.card-footer{padding:11px 16px;border-top:1px solid var(--border);
  display:flex;flex-wrap:wrap;gap:8px;align-items:center;background:#fafafa;}

/* Approved banner inside footer */
.approved-banner{display:flex;align-items:center;gap:8px;width:100%;
  background:#dcfce7;border:1px solid #bbf7d0;border-radius:7px;
  padding:8px 12px;font-size:.83rem;font-weight:600;color:#166534;}
.rejected-banner{display:flex;align-items:center;gap:8px;width:100%;
  background:#f1f5f9;border:1px solid #e2e8f0;border-radius:7px;
  padding:8px 12px;font-size:.83rem;font-weight:600;color:#6b7280;}
.approved-banner .remarks{font-size:.76rem;font-weight:400;color:#166534;margin-top:2px;}
.rejected-banner .remarks{font-size:.76rem;font-weight:400;color:#6b7280;margin-top:2px;}

/* Badges */
.badge{display:inline-block;padding:3px 10px;border-radius:20px;
  font-size:.71rem;font-weight:700;text-transform:uppercase;letter-spacing:.04em;}
.b-cancel     {background:#fee2e2;color:#991b1b;}
.b-refund     {background:#fce7f3;color:#9d174d;}
.b-replace    {background:#ede9fe;color:#6d28d9;}
.b-pending    {background:#fef9c3;color:#854d0e;}
.b-approved   {background:#dcfce7;color:#166534;}
.b-rejected   {background:#f1f5f9;color:#6b7280;}

/* Dest pill */
.dest-pill{display:inline-flex;align-items:center;gap:5px;border-radius:20px;
  padding:3px 10px;font-size:.76rem;font-weight:700;}
.dest-wallet{background:#ede9fe;color:#5b21b6;border:1px solid #c4b5fd;}
.dest-bank  {background:#dbeafe;color:#1e40af;border:1px solid #93c5fd;}

/* Amount highlight */
.amount-hl{display:inline-block;font-weight:700;color:var(--teal);
  background:var(--teal-lt);border:1px solid #b2dbd7;border-radius:5px;
  padding:2px 9px;font-size:.9rem;}

/* Buttons */
.btn{display:inline-flex;align-items:center;gap:5px;padding:6px 13px;
  border-radius:7px;font-size:.81rem;font-weight:600;cursor:pointer;
  border:none;text-decoration:none;transition:opacity .15s;}
.btn:hover{opacity:.85;}
.btn-success{background:var(--success);color:#fff;}
.btn-danger {background:var(--danger) ;color:#fff;}
.btn-purple {background:var(--purple) ;color:#fff;}
.btn-gray   {background:#e5e7eb;color:#374151;}
.btn-sm     {padding:5px 10px;font-size:.77rem;}

/* Refund route selector */
.route-box{background:#f0fdf4;border:1px solid #bbf7d0;border-radius:8px;
  padding:10px 13px;margin-bottom:10px;}
.route-box h4{font-size:.72rem;font-weight:700;color:#166534;
  text-transform:uppercase;letter-spacing:.05em;margin-bottom:8px;}
.route-opt{display:flex;align-items:flex-start;gap:8px;padding:5px 0;
  font-size:.82rem;cursor:pointer;}
.route-opt input[type=radio]{accent-color:var(--teal);margin-top:3px;}
.route-lbl{font-weight:600;color:var(--text);}
.route-sub{font-size:.74rem;color:var(--gray);display:block;margin-left:22px;}

/* Items table */
.items-table{width:100%;border-collapse:collapse;font-size:.79rem;margin-top:5px;}
.items-table th{background:#f1f5f9;padding:5px 8px;text-align:left;
  border:1px solid var(--border);font-weight:700;color:var(--gray);}
.items-table td{padding:5px 8px;border:1px solid var(--border);}

/* Empty state */
.empty{text-align:center;padding:50px;color:var(--muted);
  background:var(--card);border-radius:var(--r);border:1px solid var(--border);}

/* Refund AJAX status */
.refund-status{margin-top:12px;padding:10px 13px;border-radius:7px;
  font-size:.87rem;font-weight:600;display:none;}
.refund-status.ok     {background:#dcfce7;color:#166534;display:block;}
.refund-status.err    {background:#fee2e2;color:#991b1b;display:block;}
.refund-status.loading{background:#fef9c3;color:#854d0e;display:block;}

/* Modal */
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(0,0,0,.5);
  z-index:999;align-items:center;justify-content:center;}
.modal-overlay.open{display:flex;}
.modal{background:#fff;border-radius:14px;width:min(500px,95vw);max-height:92vh;
  overflow-y:auto;padding:26px 22px;position:relative;
  box-shadow:0 24px 60px rgba(0,0,0,.25);}
.modal h3{font-size:1.05rem;font-weight:700;margin-bottom:5px;}
.modal .sub{font-size:.86rem;color:var(--gray);margin-bottom:14px;}
.modal label{display:block;font-size:.82rem;font-weight:600;margin-bottom:4px;margin-top:10px;}
.modal select,.modal textarea,.modal input[type=text]{
  width:100%;padding:8px 11px;border:1px solid var(--border);
  border-radius:7px;font-size:.88rem;font-family:'DM Sans',sans-serif;}
.modal textarea{resize:vertical;min-height:75px;}
.modal-actions{display:flex;gap:9px;justify-content:flex-end;margin-top:13px;}
.modal-close{position:absolute;top:12px;right:16px;background:none;
  border:none;font-size:1.5rem;cursor:pointer;color:var(--gray);}
.modal-close:hover{color:#111;}
</style>
</head>
<body>

<div class="page-header">
  <h1>📨 Order Requests</h1>
  <a href="<%= role.equalsIgnoreCase("admin") ? "adminDashboard.jsp" : "staffDashboard.jsp" %>">← Dashboard</a>
</div>

<div class="wrap">
<!-- Search bar -->
<div style="margin-bottom:18px;">
  <div style="display:flex;align-items:center;gap:10px;background:var(--card);
              border:1px solid var(--border);border-radius:var(--r);
              padding:8px 14px;max-width:360px;">
    <span style="font-size:1rem;">🔍</span>
    <input type="text" id="orderSearchInput"
           placeholder="Search by Order ID…"
           oninput="searchByOrderId(this.value)"
           style="border:none;outline:none;font-size:.88rem;
                  font-family:'DM Sans',sans-serif;color:var(--text);
                  background:transparent;width:100%;">
    <button onclick="document.getElementById('orderSearchInput').value='';searchByOrderId('')"
            style="background:none;border:none;cursor:pointer;color:var(--gray);
                   font-size:1.1rem;line-height:1;padding:0;">×</button>
  </div>
</div>
  <% if (successMsg != null) { %>
    <div class="alert alert-success">✅ <%= successMsg %></div>
  <% } %>
  <% if (errorMsg != null) { %>
    <div class="alert alert-error">⚠️ <%= errorMsg %></div>
  <% } %>

  <%-- ══════════════════════════════════════════════════════════════════
       SECTION 1 — ITEM-LEVEL REQUESTS
       ══════════════════════════════════════════════════════════════════ --%>
  <div class="sec-head">
    <h2>📦 Item-Level Requests</h2>
    <% if (pendingItemCount > 0) { %>
      <span class="sec-badge"><%= pendingItemCount %> pending</span>
    <% } %>
  </div>

  <div class="tabs" id="itemTabs">
    <div class="tab active" onclick="filterTab('item','all',this)">
      🗂 All <% if (pendingItemCount > 0) { %><span class="bc"><%= pendingItemCount %></span><% } %>
    </div>
    <div class="tab" onclick="filterTab('item','CANCEL',this)">✕ Cancellations</div>
    <div class="tab" onclick="filterTab('item','REFUND',this)">💰 Refunds</div>
    <div class="tab" onclick="filterTab('item','REPLACEMENT',this)">🔄 Replacements</div>
    <div class="tab" onclick="filterTab('item','PENDING',this)">⏳ Pending only</div>
  </div>

  <div class="req-grid" id="itemGrid">
  <% if (itemRequests.isEmpty()) { %>
    <div class="empty" style="grid-column:1/-1">No item-level requests yet.</div>
  <% } %>

  <% for (Object[] r : itemRequests) {
      int    reqId       = (int)    r[0];
      int    billId      = (int)    r[1];
      String prodName    = (String) r[3];
      int    qty         = (int)    r[4];
      String reqType     = (String) r[5];
      String refundDest  = r[6] != null ? (String) r[6] : "bank";
      String reason      = (String) r[7];
      String status      = (String) r[8];
      double refundAmt   = (double) r[9];
      String rzpRefId    = (String) r[10];
      java.sql.Timestamp createdAt = (java.sql.Timestamp) r[11];
      String custName    = (String) r[12];
      String custPhone   = (String) r[13];
      String rzpPayId    = r[14] != null ? (String) r[14] : "";
      String payMethod   = r[15] != null ? (String) r[15] : "";
      String payStatus   = (String) r[16];
      String orderStatus = (String) r[17];
      double billTotal   = (double) r[18];
      String custEmail   = r[19] != null ? (String) r[19] : "—";

      boolean isPending  = "PENDING".equals(status);
      boolean isApproved = "APPROVED".equals(status);
      boolean isRejected = "REJECTED".equals(status);
      boolean wantsWallet = "wallet".equalsIgnoreCase(refundDest);

      boolean isOnline = rzpPayId != null && !rzpPayId.isBlank()
                      && !rzpPayId.startsWith("COD_")
                      && !payMethod.equalsIgnoreCase("COD")
                      && !payMethod.equalsIgnoreCase("Cash");

      String typeCss = "REFUND".equals(reqType)      ? "b-refund"
                     : "REPLACEMENT".equals(reqType) ? "b-replace"
                     : "b-cancel";
      String statCss = isApproved ? "b-approved" : isRejected ? "b-rejected" : "b-pending";
      String dateStr = createdAt != null ? sdf.format(createdAt) : "—";
  %>
    <div class="req-card item-card <%= (isApproved||isRejected) ? "approved-card" : "" %>"
         data-section="item" data-type="<%= reqType %>" data-status="<%= status %>">

      <div class="card-head">
        <h3>
          <span class="badge <%= typeCss %>"><%= reqType %></span>
          Order #<%= billId %> — <%= prodName != null ? prodName : "Item #"+r[2] %>
        </h3>
        <span class="badge <%= statCss %>"><%= status %></span>
      </div>

      <div class="card-body">

        <div class="dsec">
          <h4>👤 Customer</h4>
          <div class="rrow"><span class="lbl">Name</span><span><%= custName %></span></div>
          <div class="rrow"><span class="lbl">Phone</span><span><%= custPhone %></span></div>
          <div class="rrow"><span class="lbl">Email</span><span><%= custEmail %></span></div>
        </div>

        <div class="dsec">
          <h4>📦 Item Details</h4>
          <div class="rrow"><span class="lbl">Product</span><span><%= prodName %></span></div>
          <div class="rrow"><span class="lbl">Qty</span><span><%= qty %> unit(s)</span></div>
          <% if (refundAmt > 0) { %>
          <div class="rrow">
            <span class="lbl">Refund amount</span>
            <span class="amount-hl">₹<%= String.format("%.2f", refundAmt) %></span>
          </div>
          <% } %>
          <div class="rrow"><span class="lbl">Customer wants</span>
            <span class="dest-pill <%= wantsWallet ? "dest-wallet" : "dest-bank" %>">
              <%= wantsWallet ? "💳 Wallet" : "🏦 Bank refund" %>
            </span>
          </div>
          <div class="rrow"><span class="lbl">Requested</span><span><%= dateStr %></span></div>
        </div>

        <div class="dsec">
          <h4>🧾 Order Info</h4>
          <div class="rrow"><span class="lbl">Bill total</span>
            <span><strong>₹<%= String.format("%.2f", billTotal) %></strong></span></div>
          <div class="rrow"><span class="lbl">Payment</span>
            <span><%= payMethod %> / <%= payStatus %></span></div>
          <div class="rrow"><span class="lbl">Order status</span>
            <span><%= orderStatus %></span></div>
          <% if (rzpRefId != null && !rzpRefId.isBlank()) { %>
          <div class="rrow"><span class="lbl">Refund ID</span>
            <span style="font-size:.75rem;color:var(--success)"><%= rzpRefId %></span></div>
          <% } %>
        </div>

        <div class="dsec">
          <h4>💬 Reason</h4>
          <p style="font-size:.83rem;white-space:pre-wrap;color:#374151"><%= reason != null ? reason : "—" %></p>
        </div>

        <%-- Refund route selector (pending CANCEL or REFUND only) --%>
        <% if (isPending && ("CANCEL".equals(reqType) || "REFUND".equals(reqType))) { %>
          <div class="route-box">
            <h4>💰 Refund Route</h4>
            <label class="route-opt">
              <input type="radio" name="iroute_<%= reqId %>" value="wallet"
                     <%= wantsWallet ? "checked" : "" %>>
              <span>
                <span class="route-lbl">💳 Wallet credit</span>
                <span class="route-sub">Instant — added to customer's store wallet</span>
              </span>
            </label>
            <% if (isOnline) { %>
            <label class="route-opt">
              <input type="radio" name="iroute_<%= reqId %>" value="bank"
                     <%= !wantsWallet ? "checked" : "" %>>
              <span>
                <span class="route-lbl">🏦 Bank / Razorpay</span>
                <span class="route-sub">3–7 business days to original payment method</span>
              </span>
            </label>
            <% } else { %>
            <p style="font-size:.75rem;color:var(--warn);margin-top:4px;">
              ⚠ COD order — wallet credit is the only available option.
            </p>
            <% } %>
          </div>
        <% } %>

      </div><%-- /card-body --%>

      <div class="card-footer">
        <% if (isPending) { %>

          <% if ("CANCEL".equals(reqType)) { %>
            <%-- ITEM CANCEL: approve via orderItemRequest servlet --%>
            <button class="btn btn-success btn-sm"
                    onclick="approveItemCancel(<%= reqId %>, '<%= isOnline ? "online" : "cod" %>')">
              ✅ Approve Cancel
            </button>

          <% } else if ("REFUND".equals(reqType)) { %>
            <%-- ITEM REFUND: approve via AJAX --%>
            <button class="btn btn-success btn-sm"
                    onclick="approveItemCancel(<%= reqId %>, '<%= isOnline ? "online" : "cod" %>')">
              💰 Approve Refund
            </button>

          <% } else if ("REPLACEMENT".equals(reqType)) { %>
            <%-- ITEM REPLACEMENT: needs delivery staff assignment --%>
            <button class="btn btn-purple btn-sm"
                    onclick="openItemReplModal(<%= reqId %>, <%= billId %>)">
              🔄 Approve &amp; Dispatch
            </button>
          <% } %>

          <button class="btn btn-danger btn-sm"
                  onclick="openItemRejectModal(<%= reqId %>)">✗ Reject</button>

        <% } else if (isApproved) { %>
          <div class="approved-banner">
            <span>✅ Approved</span>
            <% if ("CANCEL".equals(reqType)) { %>
              <span>— item cancelled, stock restored</span>
            <% } else if ("REFUND".equals(reqType)) { %>
              <span>— refund processed</span>
            <% } else { %>
              <span>— replacement dispatched</span>
            <% } %>
          </div>

        <% } else if (isRejected) { %>
          <div class="rejected-banner">
            <div>
              <span>✗ Rejected</span>
            </div>
          </div>
        <% } %>

        <a href="billing?action=view&billId=<%= billId %>"
           class="btn btn-gray btn-sm" style="margin-left:auto;">🧾 Bill</a>
      </div>

    </div><%-- /item req-card --%>
  <% } %>
  </div><%-- /itemGrid --%>


  <%-- ══════════════════════════════════════════════════════════════════
       SECTION 2 — WHOLE-ORDER REQUESTS
       ══════════════════════════════════════════════════════════════════ --%>
  <div class="sec-head">
    <h2>📋 Whole-Order Requests</h2>
    <% if (pendingOrderCount > 0) { %>
      <span class="sec-badge"><%= pendingOrderCount %> pending</span>
    <% } %>
  </div>

  <div class="tabs" id="orderTabs">
    <div class="tab active" onclick="filterTab('order','all',this)">
      🗂 All <% if (pendingOrderCount > 0) { %><span class="bc"><%= pendingOrderCount %></span><% } %>
    </div>
    <div class="tab" onclick="filterTab('order','CANCEL',this)">✕ Cancellations</div>
    <div class="tab" onclick="filterTab('order','REFUND',this)">💰 Refunds</div>
    <div class="tab" onclick="filterTab('order','REPLACE',this)">🔄 Replacements</div>
    <div class="tab" onclick="filterTab('order','PENDING',this)">⏳ Pending only</div>
  </div>

  <div class="req-grid" id="orderGrid">
  <% if (requests.isEmpty()) { %>
    <div class="empty" style="grid-column:1/-1">No whole-order requests yet.</div>
  <% } %>

  <% for (Object[] r : requests) {
      int    reqId      = (int)    r[0];
      int    billId     = (int)    r[1];
      String reqType    = (String) r[2];
      String reason     = (String) r[3];
      String status     = (String) r[4];
      java.sql.Timestamp createdAt = (java.sql.Timestamp) r[5];
      String refundDest = (String) r[6];
      String adminRem   = (String) r[7];
      String custName   = (String) r[8];
      String custPhone  = (String) r[9];
      double total      = (double) r[10];
      String payMethod  = (String) r[11];
      String payStatus  = (String) r[12];
      String orderStat  = (String) r[13];
      String address    = (String) r[14];
      String rzpPayId   = (String) r[15];

      Bill bill = billDAO.getBillWithItems(billId);

      boolean isPending  = "PENDING".equals(status);
      boolean isApproved = "APPROVED".equals(status);
      boolean isRejected = "REJECTED".equals(status);
      boolean wantsWallet= "wallet".equalsIgnoreCase(refundDest);
      boolean isCODOrder = payMethod != null && (
          payMethod.equalsIgnoreCase("COD") ||
          payMethod.equalsIgnoreCase("Cash") ||
          payMethod.equalsIgnoreCase("Cash on Delivery"));
      boolean isRealOnline = rzpPayId != null && !rzpPayId.isEmpty()
          && !rzpPayId.startsWith("COD_")
          && !isCODOrder;

      String typeCss = "REFUND".equals(reqType)  ? "b-refund"
          : ("REPLACE".equals(reqType)||"REPLACEMENT".equals(reqType)) ? "b-replace"
          : "b-cancel";
      String statCss = isApproved ? "b-approved" : isRejected ? "b-rejected" : "b-pending";
      String dateStr = createdAt != null ? sdf.format(createdAt) : "–";

      String safeRzp = rzpPayId.replace("'","").replace("\"","");
  %>
    <div class="req-card order-card <%= (isApproved||isRejected) ? "approved-card" : "" %>"
         data-section="order" data-type="<%= reqType %>" data-status="<%= status %>">

      <div class="card-head">
        <h3>
          <span class="badge <%= typeCss %>"><%= reqType %></span>
          Order #<%= billId %>
        </h3>
        <span class="badge <%= statCss %>"><%= status %></span>
      </div>

      <div class="card-body">

        <div class="dsec">
          <h4>👤 Customer</h4>
          <div class="rrow"><span class="lbl">Name</span><span><%= custName %></span></div>
          <div class="rrow"><span class="lbl">Phone</span><span><%= custPhone %></span></div>
          <div class="rrow"><span class="lbl">Address</span>
            <span style="word-break:break-word"><%= address %></span></div>
        </div>

        <div class="dsec">
          <h4>🧾 Bill Info</h4>
          <div class="rrow"><span class="lbl">Total</span>
            <span><strong>₹<%= String.format("%.2f", total) %></strong></span></div>
          <div class="rrow"><span class="lbl">Payment</span>
            <span><%= payMethod %> / <%= payStatus %></span></div>
          <div class="rrow"><span class="lbl">Order status</span>
            <span><%= orderStat %></span></div>
          <div class="rrow"><span class="lbl">Requested</span><span><%= dateStr %></span></div>
        </div>

        <% if ("CANCEL".equals(reqType)) { %>
        <div class="dsec">
          <h4>💰 Refund preference</h4>
          <div class="rrow"><span class="lbl">Customer wants</span>
            <span class="dest-pill <%= wantsWallet ? "dest-wallet" : "dest-bank" %>">
              <%= wantsWallet ? "💳 Wallet" : "🏦 Bank refund" %>
            </span>
          </div>
          <% if (isCODOrder) { %>
          <p style="font-size:.75rem;color:var(--warn);margin-top:5px;">
            ⚠ COD order — no payment to refund, simply cancel.
          </p>
          <% } %>
        </div>
        <% } %>

        <div class="dsec">
          <h4>💬 Reason</h4>
          <p style="font-size:.83rem;white-space:pre-wrap;color:#374151">
            <%= reason != null ? reason : "–" %>
          </p>
        </div>

        <% if (bill != null && bill.getItems() != null && !bill.getItems().isEmpty()) { %>
        <div class="dsec">
          <h4>📦 Products</h4>
          <table class="items-table">
            <thead><tr><th>Product</th><th>Qty</th><th>Unit</th><th>Total</th></tr></thead>
            <tbody>
            <% for (BillItem item : bill.getItems()) { %>
              <tr>
                <td><%= item.getProductName() %></td>
                <td><%= item.getQuantity() %></td>
                <td>₹<%= item.getUnitPrice() != null ? item.getUnitPrice().toPlainString() : "–" %></td>
                <td>₹<%= item.getLineTotal()  != null ? item.getLineTotal().toPlainString()  : "–" %></td>
              </tr>
            <% } %>
            </tbody>
          </table>
        </div>
        <% } %>

        <%-- Refund route for PENDING CANCEL (online orders) --%>
        <% if (isPending && "CANCEL".equals(reqType) && isRealOnline) { %>
        <div class="route-box">
          <h4>💰 Approve With Refund Route</h4>
          <label class="route-opt">
            <input type="radio" name="oroute_<%= reqId %>" value="wallet"
                   <%= wantsWallet ? "checked" : "" %>>
            <span>
              <span class="route-lbl">💳 Wallet credit</span>
              <span class="route-sub">Instant — added to customer's store wallet</span>
            </span>
          </label>
          <label class="route-opt">
            <input type="radio" name="oroute_<%= reqId %>" value="bank"
                   <%= !wantsWallet ? "checked" : "" %>>
            <span>
              <span class="route-lbl">🏦 Bank / Razorpay</span>
              <span class="route-sub">3–7 business days to original payment method</span>
            </span>
          </label>
        </div>
        <% } %>

      </div><%-- /card-body --%>

      <div class="card-footer">
        <% if (isPending) { %>

          <% if ("CANCEL".equals(reqType)) { %>
            <button class="btn btn-success btn-sm"
                    onclick="approveOrderCancel(<%= reqId %>, <%= billId %>, '<%= isCODOrder ? "cod" : "online" %>')">
              ✅ Approve Cancel
            </button>

          <% } else if ("REFUND".equals(reqType)) { %>
            <button class="btn btn-purple btn-sm"
                    data-req="<%= reqId %>"
                    data-bill="<%= billId %>"
                    data-amount="<%= total %>"
                    data-rzp="<%= safeRzp %>"
                    data-dest="<%= refundDest %>"
                    data-isonline="<%= isRealOnline %>"
                    onclick="openRefundFromBtn(this)">
              💰 Process Refund
            </button>

          <% } else if ("REPLACE".equals(reqType) || "REPLACEMENT".equals(reqType)) { %>
            <button class="btn btn-success btn-sm"
                    onclick="openOrderReplModal(<%= reqId %>, <%= billId %>)">
              🔄 Dispatch Replacement
            </button>
          <% } %>

          <button class="btn btn-danger btn-sm"
                  onclick="openOrderRejectModal(<%= reqId %>)">✗ Reject</button>

        <% } else if (isApproved) { %>
          <div class="approved-banner">
            <div>
              <div>✅ Approved
                <% if ("CANCEL".equals(reqType)) { %>— order cancelled, stock restored<% } %>
                <% if ("REFUND".equals(reqType)) { %>— refund processed<% } %>
                <% if ("REPLACE".equals(reqType)||"REPLACEMENT".equals(reqType)) { %>— replacement dispatched<% } %>
              </div>
              <% if (!adminRem.isBlank()) { %>
              <div class="remarks">Staff note: <%= adminRem %></div>
              <% } %>
            </div>
          </div>

        <% } else if (isRejected) { %>
          <div class="rejected-banner">
            <div>
              <div>✗ Rejected</div>
              <% if (!adminRem.isBlank()) { %>
              <div class="remarks">Reason: <%= adminRem %></div>
              <% } %>
            </div>
          </div>
        <% } %>

        <a href="billing?action=view&billId=<%= billId %>"
           class="btn btn-gray btn-sm" style="margin-left:auto;">🧾 Bill</a>
      </div>

    </div><%-- /order req-card --%>
  <% } %>
  </div><%-- /orderGrid --%>

</div><%-- /wrap --%>


<%-- ══ MODALS ══════════════════════════════════════════════════════════ --%>

<!-- Item: Approve cancel/refund (posts to orderItemRequest) -->
<div class="modal-overlay" id="itemApproveModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('itemApproveModal')">×</button>
    <h3>✅ Approve Item Request</h3>
    <p class="sub" id="itemApproveSubtitle">Confirm refund route and approve.</p>
    <div id="itemApproveStatus" class="refund-status"></div>
    <div class="modal-actions">
      <button type="button" class="btn btn-gray btn-sm"
              onclick="closeModal('itemApproveModal')">Cancel</button>
      <button type="button" class="btn btn-success btn-sm"
              id="itemApproveBtn" onclick="submitItemApprove()">✅ Confirm</button>
    </div>
  </div>
</div>

<!-- Item: Reject -->
<div class="modal-overlay" id="itemRejectModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('itemRejectModal')">×</button>
    <h3>✗ Reject Item Request</h3>
    <p class="sub">Provide a reason so the customer understands.</p>
    <form method="post" action="<%= request.getContextPath() %>/orderItemRequest">
      <input type="hidden" name="action"    value="reject">
      <input type="hidden" name="requestId" id="itemRejectId">
      <label>Rejection reason *</label>
      <textarea name="adminRemarks" rows="4" required
        placeholder="e.g. Item was delivered in good condition"></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray btn-sm"
                onclick="closeModal('itemRejectModal')">Cancel</button>
        <button type="submit" class="btn btn-danger btn-sm">Reject</button>
      </div>
    </form>
  </div>
</div>

<!-- Item: Replacement + assign delivery -->
<div class="modal-overlay" id="itemReplModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('itemReplModal')">×</button>
    <h3>🔄 Approve Item Replacement</h3>
    <p class="sub">Assign a delivery partner to re-deliver the replacement item.</p>
    <form method="post" action="<%= request.getContextPath() %>/orderItemRequest">
      <input type="hidden" name="action"    value="approveReplacement">
      <input type="hidden" name="requestId" id="itemReplReqId">
      <input type="hidden" name="billId"    id="itemReplBillId">
      <label>Delivery Partner *</label>
      <select name="deliveryStaffId" required>
        <option value="">— Select —</option>
        <% for (Object[] ds : deliveryStaff) { %>
          <option value="<%= ds[0] %>"><%= ds[1] %></option>
        <% } %>
        <% if (deliveryStaff.isEmpty()) { %>
          <option disabled>No active delivery staff</option>
        <% } %>
      </select>
      <label>Notes (optional)</label>
      <textarea name="adminRemarks" rows="2" placeholder="Replacement delivery instructions…"></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray btn-sm"
                onclick="closeModal('itemReplModal')">Cancel</button>
        <button type="submit" class="btn btn-success btn-sm"
                <%= deliveryStaff.isEmpty() ? "disabled" : "" %>>🚚 Approve &amp; Dispatch</button>
      </div>
    </form>
  </div>
</div>

<!-- Order: Reject -->
<div class="modal-overlay" id="orderRejectModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('orderRejectModal')">×</button>
    <h3>✗ Reject Order Request</h3>
    <p class="sub">Explain to the customer why the request is being rejected.</p>
    <form method="post" action="<%= request.getContextPath() %>/orderRequest">
      <input type="hidden" name="action"     value="resolve">
      <input type="hidden" name="resolution" value="REJECTED">
      <input type="hidden" name="requestId"  id="orderRejectId">
      <label>Rejection reason *</label>
      <textarea name="adminRemarks" rows="4" required
        placeholder="e.g. Order is already out for delivery."></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray btn-sm"
                onclick="closeModal('orderRejectModal')">Cancel</button>
        <button type="submit" class="btn btn-danger btn-sm">Reject</button>
      </div>
    </form>
  </div>
</div>

<!-- Order: Refund -->
<div class="modal-overlay" id="refundModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('refundModal')">×</button>
    <h3>💰 Process Whole-Order Refund</h3>
    <p class="sub">Confirm details and initiate the refund.</p>
    <div class="dsec" id="refundSummary"></div>
    <div id="customerDestBox"></div>
    <label>Refund destination</label>
    <select id="staffRefundMode">
      <option value="bank">🏦 Bank / Original Payment Method</option>
      <option value="wallet">💳 Store Wallet Credit</option>
    </select>
    <small id="modeNote" style="color:var(--gray);font-size:.77rem;display:block;margin-top:3px;"></small>
    <label>Staff remarks (optional)</label>
    <textarea id="staffRefundRemarks" rows="3" placeholder="Internal notes…"></textarea>
    <div class="modal-actions">
      <button type="button" class="btn btn-gray btn-sm"
              onclick="closeModal('refundModal')">Cancel</button>
      <button type="button" class="btn btn-purple btn-sm"
              id="initiateRefundBtn" onclick="processRefund()">💰 Initiate Refund</button>
    </div>
    <div class="refund-status" id="refundStatus"></div>
  </div>
</div>

<!-- Order: Replacement dispatch -->
<div class="modal-overlay" id="orderReplModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('orderReplModal')">×</button>
    <h3>🔄 Dispatch Replacement</h3>
    <p class="sub">Assign a delivery partner to dispatch the replacement order.</p>
    <form method="post" action="<%= request.getContextPath() %>/orderRequest">
      <input type="hidden" name="action"    value="dispatchReplacement">
      <input type="hidden" name="billId"    id="orderReplBillId">
      <input type="hidden" name="requestId" id="orderReplReqId">
      <label>Delivery Partner *</label>
      <select name="deliveryStaffId" required>
        <option value="">— Select —</option>
        <% for (Object[] ds : deliveryStaff) { %>
          <option value="<%= ds[0] %>"><%= ds[1] %></option>
        <% } %>
        <% if (deliveryStaff.isEmpty()) { %>
          <option disabled>No active delivery staff</option>
        <% } %>
      </select>
      <label>Instructions (optional)</label>
      <textarea name="adminRemarks" rows="3" placeholder="Delivery notes…"></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray btn-sm"
                onclick="closeModal('orderReplModal')">Cancel</button>
        <button type="submit" class="btn btn-success btn-sm"
                <%= deliveryStaff.isEmpty() ? "disabled" : "" %>>🚚 Dispatch Now</button>
      </div>
    </form>
  </div>
</div>


<script>
/* ══════════════════════════════════════════════════════════════════════
   Tab filter
   ══════════════════════════════════════════════════════════════════════ */
function filterTab(section, type, el) {
  var tabGroup = section === 'item'
    ? document.getElementById('itemTabs')
    : document.getElementById('orderTabs');
  tabGroup.querySelectorAll('.tab').forEach(function(t){ t.classList.remove('active'); });
  el.classList.add('active');
  var gridId = section === 'item' ? 'itemGrid' : 'orderGrid';
  document.querySelectorAll('#' + gridId + ' .req-card').forEach(function(card) {
    if (type === 'all')     { card.style.display = ''; return; }
    if (type === 'PENDING') { card.style.display = card.dataset.status === 'PENDING' ? '' : 'none'; return; }
    card.style.display = card.dataset.type === type ? '' : 'none';
  });
}

/* ══════════════════════════════════════════════════════════════════════
   Modal helpers
   ══════════════════════════════════════════════════════════════════════ */
function closeModal(id) {
  document.getElementById(id).classList.remove('open');
}
document.querySelectorAll('.modal-overlay').forEach(function(el) {
  el.addEventListener('click', function(e) { if (e.target === el) el.classList.remove('open'); });
});

/* ══════════════════════════════════════════════════════════════════════
   ITEM: Approve cancel or refund (AJAX → orderItemRequest)
   Reads the radio button on the card for refund route
   ══════════════════════════════════════════════════════════════════════ */
var _itemApproveReqId = null;

function approveItemCancel(reqId, payType) {
  _itemApproveReqId = reqId;

  // Read radio selection from the card (default wallet for COD)
  var sel = document.querySelector('input[name="iroute_' + reqId + '"]:checked');
  var route = sel ? sel.value : (payType === 'cod' ? 'wallet' : 'bank');

  document.getElementById('itemApproveSubtitle').textContent =
    'Request #' + reqId + ' — refund will go to: ' +
    (route === 'wallet' ? 'Wallet credit' : 'Bank / Razorpay');

  var statusEl = document.getElementById('itemApproveStatus');
  statusEl.className   = 'refund-status';
  statusEl.textContent = '';
  document.getElementById('itemApproveBtn').disabled = false;

  // Store route for submitItemApprove
  document.getElementById('itemApproveBtn').dataset.route = route;
  document.getElementById('itemApproveModal').classList.add('open');
}

function submitItemApprove() {
  var reqId  = _itemApproveReqId;
  var route  = document.getElementById('itemApproveBtn').dataset.route;
  var btn    = document.getElementById('itemApproveBtn');
  var stEl   = document.getElementById('itemApproveStatus');

  btn.disabled       = true;
  stEl.className     = 'refund-status loading';
  stEl.textContent   = '⏳ Processing…';

  var params = new URLSearchParams();
  params.append('action',          'approve');
  params.append('requestId',       String(reqId));
  params.append('staffRefundDest', route);

  fetch('<%= request.getContextPath() %>/orderItemRequest', {
    method:      'POST',
    credentials: 'same-origin',
    headers:     { 'Content-Type': 'application/x-www-form-urlencoded' },
    body:        params.toString()
  })
  .then(function(r) { return r.text(); })
  .then(function(text) {
    var data;
    try { data = JSON.parse(text); } catch(e) {
      stEl.className   = 'refund-status err';
      stEl.textContent = '❌ Unexpected response — check server logs.';
      btn.disabled = false; return;
    }
    if (data.success) {
      stEl.className   = 'refund-status ok';
      stEl.textContent = '✅ ' + (data.message || 'Approved!') + ' Refreshing…';
      setTimeout(function() { closeModal('itemApproveModal'); location.reload(); }, 1500);
    } else {
      stEl.className   = 'refund-status err';
      stEl.textContent = '❌ ' + (data.error || 'Approval failed.');
      btn.disabled = false;
    }
  })
  .catch(function(e) {
    stEl.className   = 'refund-status err';
    stEl.textContent = '❌ Network error: ' + e.message;
    btn.disabled = false;
  });
}

/* ══════════════════════════════════════════════════════════════════════
   ITEM: Reject
   ══════════════════════════════════════════════════════════════════════ */
function openItemRejectModal(reqId) {
  document.getElementById('itemRejectId').value = reqId;
  document.getElementById('itemRejectModal').classList.add('open');
}

/* ══════════════════════════════════════════════════════════════════════
   ITEM: Replacement + assign
   ══════════════════════════════════════════════════════════════════════ */
function openItemReplModal(reqId, billId) {
  document.getElementById('itemReplReqId').value  = reqId;
  document.getElementById('itemReplBillId').value = billId;
  document.getElementById('itemReplModal').classList.add('open');
}

/* ══════════════════════════════════════════════════════════════════════
   ORDER: Approve cancel (reads radio from card, posts to orderRequest)
   ══════════════════════════════════════════════════════════════════════ */
   function approveOrderCancel(reqId, billId, payType) {
	   var sel   = document.querySelector('input[name="oroute_' + reqId + '"]:checked');
	   var route = sel ? sel.value : (payType === 'cod' ? 'wallet' : 'bank');
	   var label = payType === 'cod'
	     ? 'Approve this cancellation? (COD — no refund needed)'
	     : 'Approve cancellation? Refund → ' + (route === 'wallet' ? 'Wallet' : 'Bank');
	   if (!confirm(label)) return;

	   var params = new URLSearchParams();
	   params.append('action',          'resolve');
	   params.append('requestId',       reqId);
	   params.append('resolution',      'APPROVED');
	   params.append('adminRemarks',    'Cancellation approved by staff');
	   params.append('staffRefundDest', route);

	   fetch('<%= request.getContextPath() %>/orderRequest', {
	     method:      'POST',
	     credentials: 'same-origin',
	     headers: {
	       'Content-Type':     'application/x-www-form-urlencoded',
	       'X-Requested-With': 'XMLHttpRequest'
	     },
	     body: params.toString()
	   })
	   .then(function(r) { return r.text(); })
	   .then(function(text) {
	     var data;
	     try { data = JSON.parse(text); } catch(e) { location.reload(); return; }
	     if (data.success) {
	       location.reload();
	     } else {
	       alert('Error: ' + (data.error || 'Unknown error'));
	     }
	   })
	   .catch(function(e) { alert('Network error: ' + e.message); });
	 }
/* ══════════════════════════════════════════════════════════════════════
   ORDER: Reject
   ══════════════════════════════════════════════════════════════════════ */
function openOrderRejectModal(reqId) {
  document.getElementById('orderRejectId').value = reqId;
  document.getElementById('orderRejectModal').classList.add('open');
}

/* ══════════════════════════════════════════════════════════════════════
   ORDER: Replacement
   ══════════════════════════════════════════════════════════════════════ */
function openOrderReplModal(reqId, billId) {
  document.getElementById('orderReplReqId').value  = reqId;
  document.getElementById('orderReplBillId').value = billId;
  document.getElementById('orderReplModal').classList.add('open');
}

/* ══════════════════════════════════════════════════════════════════════
   ORDER: Refund (AJAX)
   ══════════════════════════════════════════════════════════════════════ */
var _refundReqId = null, _refundBillId = null, _refundAmount = 0,
    _refundRzpId = '', _refundIsOnline = false;

function openRefundFromBtn(btn) {
  _refundReqId    = parseInt(btn.getAttribute('data-req'),   10);
  _refundBillId   = parseInt(btn.getAttribute('data-bill'),  10);
  _refundAmount   = parseFloat(btn.getAttribute('data-amount'));
  _refundRzpId    = btn.getAttribute('data-rzp')      || '';
  var dest        = btn.getAttribute('data-dest')     || 'bank';
  _refundIsOnline = btn.getAttribute('data-isonline') === 'true';

  document.getElementById('refundSummary').innerHTML =
    '<div class="rrow"><span class="lbl">Order #</span><span><strong>' + _refundBillId + '</strong></span></div>' +
    '<div class="rrow"><span class="lbl">Amount</span><span><strong>₹' + _refundAmount.toFixed(2) + '</strong></span></div>' +
    '<div class="rrow"><span class="lbl">Razorpay ID</span><span style="font-size:.76rem">' + (_refundRzpId || 'N/A (COD)') + '</span></div>';

  document.getElementById('customerDestBox').innerHTML =
    '<p style="font-size:.81rem;margin:8px 0 4px;">Customer preferred: ' +
    (dest === 'wallet' ? '💳 Wallet credit' : '🏦 Bank refund') + '</p>';

  var sel = document.getElementById('staffRefundMode');
  var note= document.getElementById('modeNote');
  if (!_refundIsOnline) {
    sel.value = 'wallet'; sel.disabled = true;
    note.textContent = '⚠ COD order — wallet credit only.';
  } else {
    sel.disabled = false; sel.value = dest;
    note.textContent = 'You may override the customer\'s preference.';
  }

  var stEl = document.getElementById('refundStatus');
  stEl.className = 'refund-status'; stEl.textContent = '';
  document.getElementById('staffRefundRemarks').value  = '';
  document.getElementById('initiateRefundBtn').disabled = false;
  document.getElementById('refundModal').classList.add('open');
}


function searchByOrderId(val) {
	  var q = val.trim();
	  document.querySelectorAll('.req-card').forEach(function(card) {
	    if (!q) { card.style.display = ''; return; }
	    var billId = card.querySelector('.card-head h3') &&
	                 card.querySelector('.card-head h3').textContent.match(/Order #(\d+)/);
	    card.style.display = (billId && billId[1].includes(q)) ? '' : 'none';
	  });
	  // Reset all tabs to show "All" as active visually
	  if (q) {
	    document.querySelectorAll('.tabs .tab').forEach(function(t) { t.classList.remove('active'); });
	  }
	}
	
function processRefund() {
  var mode    = document.getElementById('staffRefundMode').value;
  var remarks = document.getElementById('staffRefundRemarks').value;
  var stEl    = document.getElementById('refundStatus');
  var btn     = document.getElementById('initiateRefundBtn');

  stEl.className = 'refund-status loading'; stEl.textContent = '⏳ Processing…';
  btn.disabled = true;

  var params = new URLSearchParams();
  params.append('action',     'initiateRefund');
  params.append('requestId',  _refundReqId);
  params.append('billId',     _refundBillId);
  params.append('amount',     _refundAmount);
  params.append('refundMode', mode);
  params.append('remarks',    remarks);
  params.append('rzpPayId',   _refundRzpId);

  fetch('<%= request.getContextPath() %>/orderRequest', {
    method: 'POST', headers: {'Content-Type':'application/x-www-form-urlencoded',  'X-Requested-With': 'XMLHttpRequest'  },
    body: params.toString()
  })
  .then(function(res) { return res.text(); })
  .then(function(text) {
    var data;
    try { data = JSON.parse(text); } catch(e) {
      stEl.className = 'refund-status err';
      stEl.textContent = '❌ Server error: ' + text.substring(0,120);
      btn.disabled = false; return;
    }
    if (data.success) {
      stEl.className = 'refund-status ok';
      stEl.textContent = '✅ Refund of ₹' + data.amount + ' processed!' +
        (data.warning ? ' ⚠ ' + data.warning : '') + ' Refreshing…';
      setTimeout(function() { closeModal('refundModal'); location.reload(); }, 2500);
    } else {
      stEl.className = 'refund-status err';
      stEl.textContent = '❌ ' + (data.error || 'Refund failed.');
      btn.disabled = false;
    }
  })
  .catch(function(e) {
    stEl.className = 'refund-status err';
    stEl.textContent = '❌ Network error: ' + e.message;
    btn.disabled = false;
  });
}
</script>
</body>
</html>
