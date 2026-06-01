<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="com.sibs.model.Order, com.sibs.model.OrderItem, java.util.List" %>
<%
    Order order = (Order) request.getAttribute("order");
    if (order == null) { response.sendRedirect(request.getContextPath() + "/myOrders.jsp"); return; }
    List<String[]> history = (List<String[]>) request.getAttribute("history");
    int step = order.getTrackingStep();
    boolean cancelled = "CANCELLED".equals(order.getOrderStatus());

    String role       = (String) session.getAttribute("role");         // ADMIN / STAFF / null
    Integer custId    = (Integer) session.getAttribute("customerId");
    boolean isAdmin   = "ADMIN".equals(role);
    boolean isStaff   = "STAFF".equals(role);
    boolean isCust    = (custId != null);
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Track Order #<%= order.getOrderId() %> — SIBS</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{--teal:#0a7e74;--gold:#f0c040;--bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;--text:#1a2e2c;--muted:#6b8f8b;--success:#27a96c;--danger:#e05050;--warning:#e6a817;}
*{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--bg);color:var(--text);font-family:'DM Sans',sans-serif;}
header{background:var(--teal);padding:14px 32px;display:flex;align-items:center;justify-content:space-between;border-bottom:3px solid var(--gold);}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.4rem;}
.container{max-width:900px;margin:32px auto;padding:0 20px;}
.card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:24px;margin-bottom:20px;box-shadow:0 2px 8px rgba(10,126,116,0.06);}
.card h2{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.15rem;margin-bottom:18px;}
.tracker{display:flex;align-items:flex-start;justify-content:space-between;position:relative;margin:28px 0 8px;}
.tracker::before{content:'';position:absolute;top:20px;left:10%;right:10%;height:3px;background:var(--border);z-index:0;}
.tracker-fill{position:absolute;top:20px;left:10%;height:3px;background:var(--teal);z-index:1;transition:width .6s ease;}
.step{flex:1;display:flex;flex-direction:column;align-items:center;position:relative;z-index:2;}
.step-dot{width:40px;height:40px;border-radius:50%;border:3px solid var(--border);background:var(--surface);display:flex;align-items:center;justify-content:center;font-size:1rem;transition:.3s;}
.step-dot.done{border-color:var(--teal);background:var(--teal);}
.step-dot.active{border-color:var(--gold);background:var(--gold);color:#6b4d00;animation:pulse 1.4s infinite;}
@keyframes pulse{0%,100%{box-shadow:0 0 0 0 rgba(240,192,64,.4)}50%{box-shadow:0 0 0 8px rgba(240,192,64,0)}}
.step-dot.cancelled{border-color:var(--danger);background:var(--danger);}
.step-label{font-size:.75rem;margin-top:8px;text-align:center;color:var(--muted);max-width:70px;}
.step-label.active{color:#856404;font-weight:600;}.step-label.done{color:var(--success);}
.badge{display:inline-block;padding:4px 12px;border-radius:20px;font-size:.78rem;font-weight:600;}
.badge-warning{background:#fff3cd;color:#856404;border:1px solid #ffeaa7;}
.badge-info{background:#d1ecf1;color:#0c5460;border:1px solid #b8daff;}
.badge-primary{background:#e8eaf6;color:#3949ab;border:1px solid #9fa8da;}
.badge-teal{background:#e8f5f3;color:#085c55;border:1px solid #b2d8d4;}
.badge-success{background:#d4edda;color:#155724;border:1px solid #b8dfc5;}
.badge-danger{background:#f8d7da;color:#721c24;border:1px solid #f1aeb5;}
.badge-secondary{background:#f4f6f5;color:var(--muted);border:1px solid var(--border);}
.timeline{list-style:none;padding-left:16px;border-left:2px solid var(--border);}
.timeline li{position:relative;padding:0 0 18px 24px;}
.timeline li::before{content:'';position:absolute;left:-9px;top:4px;width:14px;height:14px;border-radius:50%;background:var(--teal);border:2px solid var(--surface);}
.tl-status{font-weight:600;font-size:.9rem;color:var(--text);}
.tl-time{font-size:.78rem;color:var(--muted);margin-top:2px;}
.tl-remark{font-size:.82rem;color:var(--muted);margin-top:3px;}
.info-grid{display:grid;grid-template-columns:1fr 1fr 1fr;gap:14px;}
@media(max-width:600px){.info-grid{grid-template-columns:1fr 1fr;}}
.info-item .lbl{font-size:.75rem;text-transform:uppercase;letter-spacing:.05em;color:var(--muted);margin-bottom:3px;}
.info-item .val{font-size:.95rem;color:var(--text);}
.items-table{width:100%;border-collapse:collapse;font-size:.88rem;}
.items-table th{padding:10px 12px;border-bottom:2px solid var(--teal);color:var(--muted);font-size:.78rem;text-transform:uppercase;text-align:left;background:#e8f5f3;}
.items-table td{padding:10px 12px;border-bottom:1px solid var(--border);color:var(--text);}
.action-panel{background:#f4f6f5;border:1px solid var(--border);border-radius:10px;padding:18px;margin-top:12px;}
.action-panel h3{color:var(--teal);font-size:.95rem;margin-bottom:12px;}
select,textarea{background:var(--surface);border:1px solid var(--border);border-radius:8px;color:var(--text);padding:8px 12px;font-family:'DM Sans',sans-serif;font-size:.9rem;width:100%;margin-bottom:10px;}
select:focus,textarea:focus{outline:none;border-color:var(--teal);}
.btn{padding:10px 22px;border-radius:8px;font-size:.9rem;font-weight:600;cursor:pointer;border:none;text-decoration:none;display:inline-block;}
.btn-teal{background:var(--teal);color:#fff;}.btn-teal:hover{background:#085c55;}
.btn-gold{background:var(--gold);color:#6b4d00;}.btn-gold:hover{background:#c9a020;}
.btn-danger{background:var(--danger);color:#fff;}.btn-sm{padding:7px 16px;font-size:.82rem;}
.btn-outline{background:transparent;border:2px solid var(--teal);color:var(--teal);}
.btn-outline:hover{background:var(--teal);color:#fff;}
label{font-size:.8rem;color:var(--muted);display:block;margin-bottom:4px;}
</style>
</head>
<body>
<header>
    <h1>Order #ORD-<%= String.format("%05d", order.getOrderId()) %></h1>
    <div>
        <% if (isCust) { %>
        <a href="<%= request.getContextPath() %>/myOrders.jsp" class="btn btn-outline btn-sm">← My Orders</a>
        <% } else { %>
        <a href="<%= request.getContextPath() %>/orderManagement?action=listOrders" class="btn btn-outline btn-sm">← Orders List</a>
        <% } %>
    </div>
</header>

<div class="container">

    <!-- STATUS + TRACKER -->
    <div class="card">
        <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:12px;margin-bottom:20px;">
            <div>
                <span style="color:var(--muted);font-size:.85rem;">Current Status</span><br>
                <span class="badge badge-<%= order.getStatusBadgeClass().replace("badge-","") %>" style="margin-top:4px;font-size:.9rem;"><%= order.getOrderStatus() %></span>
            </div>
            <div style="text-align:right;">
                <span style="color:var(--muted);font-size:.82rem;">Ordered on</span><br>
                <span style="font-size:.9rem;"><%= order.getOrderDate() %></span>
            </div>
        </div>

        <% if (!cancelled) { %>
        <!-- Progress steps -->
        <div class="tracker">
            <%
            String[] statuses = {"PLACED","CONFIRMED","PACKED","SHIPPED","DELIVERED"};
            String[] icons    = {"🛒","✅","📦","🚚","🏠"};
            String[] labels   = {"Placed","Confirmed","Packed","Shipped","Delivered"};
            for (int i = 0; i < statuses.length; i++) {
                String dotClass   = i < step ? "done" : (i == step ? "active" : "");
                String labelClass = i < step ? "done" : (i == step ? "active" : "");
            %>
            <div class="step">
                <div class="step-dot <%= dotClass %>"><%= icons[i] %></div>
                <div class="step-label <%= labelClass %>"><%= labels[i] %></div>
            </div>
            <% } %>
            <!-- Dynamic fill bar -->
        </div>
        <script>
        var pct = [0, 25, 50, 75, 100];
        var fill = document.querySelector('.tracker-fill');
        if (!fill) {
            // Inject fill element
            var tracker = document.querySelector('.tracker');
            var f = document.createElement('div');
            f.className = 'tracker-fill';
            f.style.width = pct[<%= step %>] + '%';
            tracker.appendChild(f);
        }
        </script>
        <% } else { %>
        <div style="text-align:center;padding:24px;color:var(--danger);font-size:1rem;">
            ✖ This order has been cancelled.
        </div>
        <% } %>
    </div>

    <!-- ORDER INFO -->
    <div class="card">
        <h2>Order Details</h2>
        <div class="info-grid">
            <div class="info-item"><div class="lbl">Payment</div><div class="val"><%= order.getPaymentMethod() %> — <span style="color:<%= "PAID".equals(order.getPaymentStatus()) ? "var(--success)" : "var(--warning)" %>"><%= order.getPaymentStatus() %></span></div></div>
            <div class="info-item"><div class="lbl">Amount</div><div class="val" style="color:var(--gold);font-weight:600;">₹<%= order.getTotalAmount().toPlainString() %></div></div>
            <div class="info-item"><div class="lbl">Payment ID</div><div class="val" style="font-size:.8rem;word-break:break-all;"><%= order.getRazorpayPaymentId() != null ? order.getRazorpayPaymentId() : "COD" %></div></div>
            <div class="info-item"><div class="lbl">Deliver To</div><div class="val"><%= order.getDeliveryAddress() %>, <%= order.getDeliveryCity() %></div></div>
            <div class="info-item"><div class="lbl">Phone</div><div class="val"><%= order.getDeliveryPhone() %></div></div>
            <% if (order.getNotes() != null && !order.getNotes().isEmpty()) { %>
            <div class="info-item"><div class="lbl">Notes</div><div class="val"><%= order.getNotes() %></div></div>
            <% } %>
        </div>
    </div>

    <!-- ITEMS -->
    <div class="card">
        <h2>Items</h2>
        <table class="items-table">
            <thead><tr><th>Product</th><th>Qty</th><th>Unit Price</th><th>Subtotal</th></tr></thead>
            <tbody>
            <% for (OrderItem item : order.getItems()) { %>
            <tr>
                <td><%= item.getProductName() %></td>
                <td><%= item.getQuantity() %></td>
                <td>₹<%= item.getUnitPrice().toPlainString() %></td>
                <td style="color:var(--gold);font-weight:600;">₹<%= item.getSubtotal().toPlainString() %></td>
            </tr>
            <% } %>
            <tr style="border-top:2px solid var(--teal);">
                <td colspan="3" style="font-weight:700;padding-top:12px;">Items Subtotal</td>
                <td style="color:var(--gold);font-weight:600;font-size:.95rem;padding-top:12px;">₹<%= order.getTotalAmount().toPlainString() %></td>
            </tr>
            <tr>
                <td colspan="3" style="color:var(--muted);">
                    Delivery Charge
                    <% if (order.getDistanceKm() > 0) { %>
                        <span style="font-size:.78rem;">(≈ <%= order.getDistanceKm() %> km from store)</span>
                    <% } %>
                </td>
                <td style="<%= order.getDeliveryCharge().compareTo(java.math.BigDecimal.ZERO) == 0 ? "color:var(--success)" : "color:var(--gold)" %>;font-weight:600;">
                    <%= order.getDeliveryCharge().compareTo(java.math.BigDecimal.ZERO) == 0 ? "FREE" : "₹" + order.getDeliveryCharge().toPlainString() %>
                </td>
            </tr>
            <tr style="border-top:2px solid var(--teal);">
                <td colspan="3" style="font-weight:700;padding-top:12px;">Grand Total</td>
                <td style="color:var(--gold);font-weight:700;font-size:1rem;padding-top:12px;">₹<%= order.getGrandTotal().toPlainString() %></td>
            </tr>
            </tbody>
        </table>
    </div>

    <!-- TRACKING TIMELINE -->
    <div class="card">
        <h2>Tracking History</h2>
        <% if (history != null && !history.isEmpty()) { %>
        <ul class="timeline">
            <% for (String[] entry : history) { %>
            <li>
                <div class="tl-status"><%= entry[0] %></div>
                <div class="tl-time"><%= entry[3] %> &nbsp;·&nbsp; Updated by <%= entry[1] %></div>
                <% if (entry[2] != null && !entry[2].isEmpty()) { %>
                <div class="tl-remark"><%= entry[2] %></div>
                <% } %>
            </li>
            <% } %>
        </ul>
        <% } else { %>
        <p style="color:var(--muted);">No tracking history available yet.</p>
        <% } %>
    </div>

    <!-- ADMIN STATUS UPDATE -->
    <% if (isAdmin) { %>
    <div class="card">
        <h2>Update Order Status (Admin)</h2>
        <form method="post" action="<%= request.getContextPath() %>/orderManagement">
            <input type="hidden" name="action"  value="updateStatus">
            <input type="hidden" name="orderId" value="<%= order.getOrderId() %>">
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
                <div>
                    <label>New Status</label>
                    <select name="newStatus">
                        <option value="CONFIRMED" <%= "CONFIRMED".equals(order.getOrderStatus()) ? "selected" : "" %>>Confirmed</option>
                        <option value="PACKED"    <%= "PACKED".equals(order.getOrderStatus())    ? "selected" : "" %>>Packed</option>
                        <option value="SHIPPED"   <%= "SHIPPED".equals(order.getOrderStatus())   ? "selected" : "" %>>Shipped</option>
                        <option value="DELIVERED" <%= "DELIVERED".equals(order.getOrderStatus()) ? "selected" : "" %>>Delivered</option>
                        <option value="CANCELLED">Cancelled</option>
                    </select>
                </div>
                <div>
                    <label>Remarks (optional)</label>
                    <input type="text" name="remarks" style="background:#0d0d0d;border:1px solid var(--border);border-radius:8px;color:var(--text);padding:8px 12px;width:100%;font-family:'DM Sans',sans-serif;" placeholder="e.g. Dispatched via Delhivery">
                </div>
            </div>
            <button type="submit" class="btn btn-teal" style="margin-top:12px;">Update Status</button>
        </form>
    </div>
    <% } %>

    <!-- STAFF STATUS UPDATE -->
    <% if (isStaff && ("CONFIRMED".equals(order.getOrderStatus()) || "PACKED".equals(order.getOrderStatus()))) { %>
    <div class="card">
        <h2>Update Status (Staff)</h2>
        <form method="post" action="<%= request.getContextPath() %>/orderManagement">
            <input type="hidden" name="action"  value="updateStatus">
            <input type="hidden" name="orderId" value="<%= order.getOrderId() %>">
            <% if ("CONFIRMED".equals(order.getOrderStatus())) { %>
            <input type="hidden" name="newStatus" value="PACKED">
            <button type="submit" class="btn btn-teal">📦 Mark as Packed</button>
            <% } else { %>
            <input type="hidden" name="newStatus" value="SHIPPED">
            <button type="submit" class="btn btn-teal">🚚 Mark as Shipped</button>
            <% } %>
        </form>
    </div>
    <% } %>

    <!-- CUSTOMER REQUEST (cancel / replace / refund) -->
    <% if (isCust && !cancelled) { %>
    <div class="card">
        <h2>Need Help With This Order?</h2>
        <div style="display:flex;gap:12px;flex-wrap:wrap;margin-bottom:16px;">
            <% if (!"SHIPPED".equals(order.getOrderStatus()) && !"DELIVERED".equals(order.getOrderStatus())) { %>
            <button class="btn btn-danger btn-sm" onclick="showRequest('CANCEL')">Cancel Order</button>
            <% } %>
            <% if ("DELIVERED".equals(order.getOrderStatus())) { %>
            <button class="btn btn-outline btn-sm" onclick="showRequest('REPLACE')">🔄 Replace Item</button>
            <button class="btn btn-outline btn-sm" onclick="showRequest('REFUND')">💰 Request Refund</button>
            <% } %>
        </div>
        <div id="requestBox" style="display:none;">
            <form method="post" action="<%= request.getContextPath() %>/orderRequest">
                <input type="hidden" name="action"      value="submit">
                <input type="hidden" name="orderId"     value="<%= order.getOrderId() %>">
                <input type="hidden" name="requestType" id="reqType">
                <label id="reqLabel">Reason for request</label>
                <textarea name="reason" rows="3" placeholder="Describe your issue clearly…" required></textarea>
                <button type="submit" class="btn btn-gold">Submit Request</button>
                <button type="button" class="btn btn-sm" onclick="document.getElementById('requestBox').style.display='none'" style="background:#222;color:var(--muted);margin-left:8px;">Cancel</button>
            </form>
        </div>
    </div><a href="<%= request.getContextPath() %>/invoiceGenerator.jsp?orderId=<%= order.getOrderId() %>">
    🖨 Download Invoice
</a>
    <% } %>
</div>

<script>
function showRequest(type) {
    document.getElementById('reqType').value = type;
    var labels = { CANCEL: 'Reason for cancellation', REPLACE: 'What needs to be replaced and why?', REFUND: 'Describe why you need a refund (attach proof if possible)' };
    document.getElementById('reqLabel').textContent = labels[type] || 'Reason';
    document.getElementById('requestBox').style.display = 'block';
    document.getElementById('requestBox').scrollIntoView({behavior:'smooth'});
}
// Draw tracker fill after load
window.addEventListener('load', function() {
    var pct = [0, 25, 50, 75, 100];
    var step = <%= step %>;
    var tracker = document.querySelector('.tracker');
    if (tracker && step >= 0) {
        var f = document.createElement('div');
        f.className = 'tracker-fill';
        f.style.width = '0%';
        tracker.appendChild(f);
        setTimeout(function() { f.style.width = pct[step] + '%'; }, 100);
    }
});
</script>
</body>
</html>
