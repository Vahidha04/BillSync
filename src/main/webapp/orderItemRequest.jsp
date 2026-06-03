<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.dao.DBConnection, java.sql.*, java.util.*" %>
<%
    /* ── Auth ── */
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equalsIgnoreCase("admin") && !role.equalsIgnoreCase("staff"))) {
        response.sendRedirect("login.jsp?msg=access_denied"); return;
    }

    String successMsg = (String) session.getAttribute("requestSuccess");
    String errorMsg   = (String) session.getAttribute("requestError");
    session.removeAttribute("requestSuccess");
    session.removeAttribute("requestError");

    /* ── Load item-level requests ── */
    List<Object[]> itemRequests = new ArrayList<>();
    String sql =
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
        "ORDER BY FIELD(r.status,'PENDING','APPROVED','REJECTED','PROCESSED'), " +
        "         r.created_at DESC " +
        "LIMIT 300";

    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(sql);
         ResultSet rs = ps.executeQuery()) {
        while (rs.next()) {
            itemRequests.add(new Object[]{
                rs.getInt("id"),                       // 0  requestId
                rs.getInt("bill_id"),                  // 1
                rs.getInt("bill_item_id"),             // 2
                rs.getString("product_name"),          // 3
                rs.getInt("quantity"),                 // 4
                rs.getString("request_type"),          // 5  CANCEL|REFUND|REPLACEMENT
                rs.getString("refund_dest"),           // 6  bank|wallet
                rs.getString("reason"),                // 7
                rs.getString("status"),                // 8  PENDING|APPROVED|REJECTED
                rs.getDouble("refund_amount"),         // 9
                rs.getString("razorpay_refund_id"),    // 10
                rs.getTimestamp("created_at"),         // 11
                rs.getString("customer_name"),         // 12
                rs.getString("customer_phone"),        // 13
                rs.getString("razorpay_payment_id"),   // 14 bill's rzp payment id
                rs.getString("payment_method"),        // 15
                rs.getString("payment_status"),        // 16
                rs.getString("order_status"),          // 17
                rs.getDouble("bill_total"),            // 18
                rs.getString("customer_email")         // 19
            });
        }
    } catch (Exception e) { e.printStackTrace(); }

    long pendingCount = itemRequests.stream().filter(r -> "PENDING".equals(r[8])).count();
    java.text.SimpleDateFormat sdf = new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Item Requests – Staff Portal</title>
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --danger:#dc2626;--success:#16a34a;--warn:#d97706;
  --purple:#7c3aed;--gray:#6b7280;--amber:#f0c040;
  --bg:#f1f5f9;--card:#fff;--border:#e2e8f0;--r:10px;
  --text:#1a2e2c;--muted:#6b8f8b;
}
body{font-family:'Segoe UI',system-ui,sans-serif;background:var(--bg);color:var(--text);}
.wrap{max-width:1200px;margin:0 auto;padding:28px 20px;}
h1{font-size:1.5rem;font-weight:700;margin-bottom:4px;}
.subtext{color:var(--gray);font-size:.88rem;margin-bottom:20px;}
.alert{padding:12px 18px;border-radius:var(--r);margin-bottom:16px;font-size:.9rem;}
.alert-success{background:#dcfce7;color:#166534;border:1px solid #bbf7d0;}
.alert-error  {background:#fee2e2;color:#991b1b;border:1px solid #fecaca;}

/* Tabs */
.tabs{display:flex;gap:4px;margin-bottom:20px;border-bottom:2px solid var(--border);flex-wrap:wrap;}
.tab{padding:9px 18px;cursor:pointer;font-size:.88rem;font-weight:600;
  color:var(--gray);border-bottom:2px solid transparent;margin-bottom:-2px;transition:.15s;user-select:none;}
.tab.active{color:var(--primary);border-bottom-color:var(--primary);}
.bc{display:inline-block;background:var(--danger);color:#fff;border-radius:10px;
  font-size:.68rem;padding:1px 6px;margin-left:4px;vertical-align:middle;}

/* Grid */
.req-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(380px,1fr));gap:18px;}

/* Card */
.req-card{background:var(--card);border:1px solid var(--border);border-radius:var(--r);
  overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,.05);display:flex;flex-direction:column;}
.card-head{padding:13px 16px;display:flex;align-items:center;justify-content:space-between;
  border-bottom:1px solid var(--border);background:var(--primary-lt);}
.card-head h3{font-size:.95rem;font-weight:700;display:flex;align-items:center;gap:8px;}
.card-body{padding:14px 16px;font-size:.84rem;line-height:1.7;flex:1;}
.card-footer{padding:12px 16px;border-top:1px solid var(--border);
  display:flex;flex-wrap:wrap;gap:8px;background:#fafafa;}

/* Detail sections */
.dsec{background:#f8fafc;border-radius:7px;padding:11px 14px;margin-bottom:10px;}
.dsec h4{font-size:.75rem;font-weight:700;color:var(--muted);
  text-transform:uppercase;letter-spacing:.05em;margin-bottom:8px;}
.rrow{display:flex;gap:6px;margin-bottom:3px;font-size:.83rem;}
.rrow .lbl{min-width:120px;color:var(--gray);font-weight:600;flex-shrink:0;}

/* Badges */
.badge{display:inline-block;padding:3px 10px;border-radius:20px;
  font-size:.73rem;font-weight:700;text-transform:uppercase;letter-spacing:.04em;}
.b-cancel     {background:#fee2e2;color:#991b1b;}
.b-refund     {background:#fce7f3;color:#9d174d;}
.b-replacement{background:#ede9fe;color:#6d28d9;}
.b-pending    {background:#fef9c3;color:#854d0e;}
.b-approved   {background:#dcfce7;color:#166534;}
.b-rejected   {background:#f1f5f9;color:#6b7280;}

/* Dest pill */
.dest-pill{display:inline-flex;align-items:center;gap:5px;
  border-radius:20px;padding:3px 11px;font-size:.78rem;font-weight:700;}
.dest-wallet{background:#ede9fe;color:#5b21b6;border:1px solid #c4b5fd;}
.dest-bank  {background:#dbeafe;color:#1e40af;border:1px solid #93c5fd;}

/* Buttons */
.btn{display:inline-flex;align-items:center;gap:5px;padding:6px 14px;
  border-radius:7px;font-size:.82rem;font-weight:600;cursor:pointer;border:none;
  text-decoration:none;transition:opacity .15s;}
.btn:hover{opacity:.85;}
.btn-success{background:var(--success);color:#fff;}
.btn-danger {background:var(--danger) ;color:#fff;}
.btn-gray   {background:#e5e7eb;color:#374151;}
.btn-sm     {padding:5px 10px;font-size:.78rem;}
.action-done{font-size:.8rem;color:var(--gray);font-style:italic;padding:4px 0;}

/* Modal */
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(0,0,0,.5);
  z-index:999;align-items:center;justify-content:center;}
.modal-overlay.open{display:flex;}
.modal{background:#fff;border-radius:14px;width:min(480px,95vw);max-height:92vh;
  overflow-y:auto;padding:28px 24px;position:relative;
  box-shadow:0 24px 60px rgba(0,0,0,.25);}
.modal h3{font-size:1.05rem;font-weight:700;margin-bottom:6px;}
.modal .sub{font-size:.88rem;color:var(--gray);margin-bottom:16px;}
.modal label{display:block;font-size:.83rem;font-weight:600;margin-bottom:4px;margin-top:10px;}
.modal textarea{width:100%;padding:9px 12px;border:1px solid var(--border);
  border-radius:7px;font-size:.88rem;resize:vertical;min-height:80px;}
.modal-actions{display:flex;gap:10px;justify-content:flex-end;margin-top:14px;}
.modal-close{position:absolute;top:13px;right:17px;background:none;
  border:none;font-size:1.5rem;cursor:pointer;color:var(--gray);}
.modal-close:hover{color:#111;}

.empty{text-align:center;padding:52px;color:var(--gray);
  background:var(--card);border-radius:var(--r);}

/* Refund amount highlight */
.amount-highlight{display:inline-block;font-weight:700;color:var(--primary);
  background:var(--primary-lt);border:1px solid #b2dbd7;border-radius:6px;
  padding:2px 10px;font-size:.92rem;}
</style>
</head>
<body>
<div class="wrap">
  <h1>📦 Item-Level Requests</h1>
  <p class="subtext">Review and process customer item cancel · refund · replacement requests</p>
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
                  font-family:inherit;color:var(--text);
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

  <div class="tabs">
    <div class="tab active" onclick="filterTab('all',this)">
      🗂 All <% if (pendingCount > 0) { %><span class="bc"><%= pendingCount %></span><% } %>
    </div>
    <div class="tab" onclick="filterTab('CANCEL',this)">✕ Cancellations</div>
    <div class="tab" onclick="filterTab('REFUND',this)">💰 Refunds</div>
    <div class="tab" onclick="filterTab('REPLACEMENT',this)">🔄 Replacements</div>
    <div class="tab" onclick="filterTab('PENDING',this)">⏳ Pending</div>
  </div>

  <div class="req-grid" id="reqGrid">
  <% if (itemRequests.isEmpty()) { %>
    <div class="empty" style="grid-column:1/-1">No item requests found.</div>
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
      String rzpRefundId = (String) r[10];
      java.sql.Timestamp createdAt = (java.sql.Timestamp) r[11];
      String custName    = (String) r[12];
      String custPhone   = (String) r[13];
      String rzpPayId    = r[14] != null ? (String) r[14] : "";
      String payMethod   = (String) r[15];
      String payStatus   = (String) r[16];
      String orderStatus = (String) r[17];
      double billTotal   = (double) r[18];
      String custEmail   = r[19] != null ? (String) r[19] : "—";

      boolean isPending  = "PENDING".equals(status);

      // Badge CSS classes
      String typeCss   = "REFUND".equals(reqType)      ? "b-refund"
                       : "REPLACEMENT".equals(reqType) ? "b-replacement"
                       : "b-cancel";
      String statCss   = "APPROVED".equals(status) ? "b-approved"
                       : "REJECTED".equals(status) ? "b-rejected" : "b-pending";
      boolean wantsWallet = "wallet".equalsIgnoreCase(refundDest);
      String dateStr   = createdAt != null ? sdf.format(createdAt) : "—";

      // Is this an online-paid order that can use Razorpay?
      boolean isOnline = rzpPayId != null && !rzpPayId.isBlank()
                      && !rzpPayId.startsWith("COD_")
                      && payMethod != null
                      && !payMethod.equalsIgnoreCase("COD");

      String refundRoute = wantsWallet  ? "💳 Wallet credit"
                         : isOnline     ? "🏦 Bank (Razorpay)"
                         : "💳 Wallet credit (COD — only option)";
  %>
    <div class="req-card"
         data-type="<%= reqType %>"
         data-status="<%= status %>">

      <div class="card-head">
        <h3>
          <span class="badge <%= typeCss %>"><%= reqType %></span>
          Order #<%= billId %> — <%= prodName != null ? prodName : "Item #" + r[2] %>
        </h3>
        <span class="badge <%= statCss %>"><%= status %></span>
      </div>

      <div class="card-body">

        <!-- Customer -->
        <div class="dsec">
          <h4>👤 Customer</h4>
          <div class="rrow"><span class="lbl">Name</span><span><%= custName %></span></div>
          <div class="rrow"><span class="lbl">Phone</span><span><%= custPhone %></span></div>
          <div class="rrow"><span class="lbl">Email</span><span><%= custEmail %></span></div>
        </div>

        <!-- Item & Refund Info -->
        <div class="dsec">
          <h4>📦 Item Details</h4>
          <div class="rrow"><span class="lbl">Product</span><span><%= prodName %></span></div>
          <div class="rrow"><span class="lbl">Qty Requested</span><span><%= qty %> unit(s)</span></div>
          <% if (refundAmt > 0) { %>
          <div class="rrow">
            <span class="lbl">Refund Amount</span>
            <span class="amount-highlight">₹<%= String.format("%.2f", refundAmt) %></span>
          </div>
          <% } %>
          <div class="rrow"><span class="lbl">Refund Route</span>
            <span class="dest-pill <%= wantsWallet ? "dest-wallet" : "dest-bank" %>">
              <%= refundRoute %>
            </span>
          </div>
          <div class="rrow"><span class="lbl">Requested</span><span><%= dateStr %></span></div>
        </div>

        <!-- Bill Info -->
        <div class="dsec">
          <h4>🧾 Order Info</h4>
          <div class="rrow"><span class="lbl">Bill Total</span>
            <span><strong>₹<%= String.format("%.2f", billTotal) %></strong></span></div>
          <div class="rrow"><span class="lbl">Payment</span>
            <span><%= payMethod %> / <%= payStatus %></span></div>
          <div class="rrow"><span class="lbl">Order Status</span>
            <span><%= orderStatus %></span></div>
          <% if (!rzpPayId.isBlank()) { %>
          <div class="rrow"><span class="lbl">Razorpay ID</span>
            <span style="font-size:.76rem;word-break:break-all"><%= rzpPayId %></span></div>
          <% } %>
          <% if (rzpRefundId != null && !rzpRefundId.isBlank()) { %>
          <div class="rrow"><span class="lbl">Refund ID</span>
            <span style="font-size:.76rem;color:var(--success)"><%= rzpRefundId %></span></div>
          <% } %>
        </div>

        <!-- Reason -->
        <div class="dsec">
          <h4>💬 Customer's Reason</h4>
          <p style="font-size:.84rem;white-space:pre-wrap;color:#374151">
            <%= reason != null ? reason : "—" %>
          </p>
        </div>

      </div><!-- /card-body -->

      <!-- Actions -->
      <div class="card-footer">
        <% if (isPending) { %>

          <!-- Approve — single action, DAO decides wallet vs Razorpay based on refund_dest -->
          <%
              String confirmMsg;
              if ("REFUND".equals(reqType) || "CANCEL".equals(reqType)) {
                  if (wantsWallet)   confirmMsg = "Wallet will be credited.";
                  else if (isOnline) confirmMsg = "Razorpay bank refund will be triggered.";
                  else               confirmMsg = "Wallet credit (COD order — only option).";
              } else {
                  confirmMsg = "Replacement will be marked approved.";
              }
              String confirmFull = "Approve request #" + reqId + "? " + confirmMsg;
          %>
          <form method="post" action="orderItemRequest" style="display:inline">
            <input type="hidden" name="action"    value="approve">
            <input type="hidden" name="requestId" value="<%= reqId %>">
            <button type="submit" class="btn btn-success btn-sm"
                    onclick="return confirm('<%= confirmFull %>')">
              ✅ Approve
            </button>
          </form>

          <!-- Reject -->
          <button class="btn btn-danger btn-sm"
                  onclick="openRejectModal(<%= reqId %>)">
            ✗ Reject
          </button>

        <% } else { %>
          <span class="action-done">
            <%= "APPROVED".equals(status) ? "✅ Processed" : "✗ Rejected" %>
          </span>
        <% } %>

        <a href="billReceipt.jsp?billId=<%= billId %>"
           class="btn btn-gray btn-sm" target="_blank">🧾 Receipt</a>
      </div>
 <%-- Show Assign Delivery button for PARTIAL_CANCEL orders --%>
        <% if ("APPROVED".equals(status) && "PARTIAL_CANCEL".equals(orderStatus)) { %>
        <button class="btn btn-sm"
                style="background:#0a7e74;color:#fff;"
                onclick="openAssignDeliveryModal(<%= billId %>)">
          🚚 Assign Delivery
        </button>
        <% } %>
    </div><!-- /req-card -->
  <% } %>
  </div><!-- /req-grid -->
</div>


<!-- REJECT MODAL -->
<div class="modal-overlay" id="rejectModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal()">×</button>
    <h3>✗ Reject Item Request</h3>
    <p class="sub">Let the customer know why their request is being rejected.</p>
    <form method="post" action="orderItemRequest">
      <input type="hidden" name="action"    value="reject">
      <input type="hidden" name="requestId" id="rejectReqId">
      <label>Rejection reason *</label>
      <textarea name="adminRemarks" rows="4" required
        placeholder="e.g. Item was not returned / request outside policy window"></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray btn-sm" onclick="closeModal()">Cancel</button>
        <button type="submit" class="btn btn-danger btn-sm">Reject Request</button>
      </div>
    </form>
  </div>
</div>

<!-- ASSIGN DELIVERY MODAL (for partial cancel orders) -->
<div class="modal-overlay" id="assignDeliveryModal">
  <div class="modal">
    <button class="modal-close" onclick="closeAssignModal()">×</button>
    <h3>🚚 Assign Delivery for Remaining Items</h3>
    <p class="sub">
      This order had a partial cancellation. Assign a delivery partner
      to deliver the remaining item(s) to the customer.
    </p>
    <form method="post" action="orderRequest">
      <input type="hidden" name="action"    value="assignReplacementStaff"/>
      <input type="hidden" name="billId"    id="assignBillId"/>
      <label>Select Delivery Partner *</label>
      <select name="deliveryStaffId" required>
        <option value="">— Choose delivery partner —</option>
        <%
          // Load active delivery staff for the dropdown
          try (Connection dsConn = DBConnection.getConnection();
               PreparedStatement dsPs = dsConn.prepareStatement(
            		   "SELECT u.id, CONCAT(u.first_name,' ',u.last_name) AS full_name, " +
                               "  (SELECT COUNT(*) FROM delivery_assignments da " +
                               "   WHERE da.delivery_staff_id=u.id " +
                               "   AND da.delivery_status NOT IN ('DELIVERED','CANCELLED')) AS active_count " +
                               "FROM users u WHERE u.role='delivery_staff' " +
                               "AND u.status IN ('ACTIVE','ONLINE') " +
                               "AND u.is_online = 1 " +
                               "ORDER BY active_count ASC, full_name ASC");
               ResultSet dsRs = dsPs.executeQuery()) {
            while (dsRs.next()) {
        %>
        <option value="<%= dsRs.getInt("id") %>">
          <%= dsRs.getString("full_name") %>
          (<%= dsRs.getInt("active_count") %> active deliveries)
        </option>
        <%
            }
          } catch (Exception dsEx) { /* ignore if table/column names differ */ }
        %>
      </select>
      <label style="margin-top:12px;">Notes (optional)</label>
      <textarea name="notes" rows="2"
                placeholder="e.g. Deliver only remaining 2 items — kiwi was cancelled"
                style="width:100%;padding:8px 10px;border:1px solid #e2e8f0;
                       border-radius:7px;font-size:.88rem;resize:vertical;
                       min-height:60px;font-family:inherit;"></textarea>
      <div class="modal-actions" style="margin-top:14px;">
        <button type="button" class="btn btn-gray btn-sm"
                onclick="closeAssignModal()">Cancel</button>
        <button type="submit" class="btn btn-success btn-sm">Assign &amp; Dispatch</button>
      </div>
    </form>
  </div>
</div>

<script>
/* Assign delivery modal helpers */
function openAssignDeliveryModal(billId) {
  document.getElementById('assignBillId').value = billId;
  document.getElementById('assignDeliveryModal').classList.add('open');
}
function closeAssignModal() {
  document.getElementById('assignDeliveryModal').classList.remove('open');
}
document.getElementById('assignDeliveryModal').addEventListener('click', function(e) {
  if (e.target === this) closeAssignModal();
});

/* Tab filter */
function filterTab(type, el) {
  document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
  el.classList.add('active');
  document.querySelectorAll('.req-card').forEach(card => {
    if      (type === 'all')     card.style.display = '';
    else if (type === 'PENDING') card.style.display = card.dataset.status === 'PENDING' ? '' : 'none';
    else                         card.style.display = card.dataset.type   === type      ? '' : 'none';
  });
}


function searchByOrderId(val) {
	  var q = val.trim();
	  document.querySelectorAll('.req-card').forEach(function(card) {
	    if (!q) { card.style.display = ''; return; }
	    var h3 = card.querySelector('.card-head h3');
	    var billId = h3 && h3.textContent.match(/Order #(\d+)/);
	    card.style.display = (billId && billId[1].includes(q)) ? '' : 'none';
	  });
	  if (q) {
	    document.querySelectorAll('.tab').forEach(function(t) { t.classList.remove('active'); });
	  }
	}
/* Modal */
function openRejectModal(id) {
  document.getElementById('rejectReqId').value = id;
  document.getElementById('rejectModal').classList.add('open');
}
function closeModal() {
  document.getElementById('rejectModal').classList.remove('open');
}
document.getElementById('rejectModal').addEventListener('click', function(e) {
  if (e.target === this) closeModal();
});
</script>
</body>
</html>
