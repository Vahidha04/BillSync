<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.dao.BillDAO, com.sibs.dao.PaymentDAO, com.sibs.model.Bill, com.sibs.model.BillItem, com.sibs.model.Payment, java.util.List, java.text.SimpleDateFormat" %>
<%
    Object user = session.getAttribute("customerId");
    if (user == null) user = session.getAttribute("userId");
    if (user == null) { response.sendRedirect("login.jsp?msg=session_expired"); return; }

    int billId = 0;
    try { billId = Integer.parseInt(request.getParameter("billId")); }
    catch (Exception e) {}
    if (billId == 0) { response.sendRedirect("myOrders.jsp"); return; }

    BillDAO billDAO = new BillDAO();
    Bill bill = billDAO.getBillWithItems(billId);
    if (bill == null) { response.sendRedirect("myOrders.jsp"); return; }

    Integer customerId = (Integer) session.getAttribute("customerId");
    if (customerId != null && bill.getCustomerId() != customerId) {
        response.sendRedirect("myOrders.jsp"); return;
    }

    Payment payment = null;
    try { payment = new PaymentDAO().getSuccessfulPayment(billId); } catch (Exception ignored) {}

    SimpleDateFormat sdf = new SimpleDateFormat("dd MMM yyyy, hh:mm a");
    String billDateStr = bill.getBillDate() != null ? sdf.format(bill.getBillDate()) : "—";
    String invoiceNum  = "INV-" + String.format("%08d", billId);

    // ── Calculate line totals from items ──────────────────────────────
    List<BillItem> items = bill.getItems();
    double itemsBase = 0, totalDiscount = 0, totalGst = 0;
    if (items != null) {
        for (BillItem item : items) {
            double p = item.getUnitPrice()   != null ? item.getUnitPrice().doubleValue()   : 0;
            double q = item.getQuantity();
            double d = item.getDiscountPct() != null ? item.getDiscountPct().doubleValue() : 0;
            double g = item.getGstPct()      != null ? item.getGstPct().doubleValue()      : 0;
            double base = p * q;
            double disc = base * d / 100;
            double tax  = (base - disc) * g / 100;
            itemsBase     += base;
            totalDiscount += disc;
            totalGst      += tax;
        }
    }
    // Items total after discount + GST
    double itemsTotal = itemsBase - totalDiscount + totalGst;

    // ── Delivery charge from bill record ──────────────────────────────
    // FIX: was silently catching and leaving as 0; now correctly reads from bill object
    double deliveryCharge = 0;
    if (bill.getDeliveryCharge() != null) {
        deliveryCharge = bill.getDeliveryCharge().doubleValue();
    }

    // ── Grand total = items (after disc+gst) + delivery ───────────────
    double grandTotal = itemsTotal + deliveryCharge;

    String sessionRole = (String) session.getAttribute("role");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Invoice <%= invoiceNum %> — BillSync</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;700&family=Playfair+Display:wght@700&display=swap" rel="stylesheet">
<style>
*{box-sizing:border-box;margin:0;padding:0;}
body{background:#f4f6f5;font-family:'DM Sans',sans-serif;color:#1a2e2c;padding:28px 16px;}
.print-bar{max-width:760px;margin:0 auto 14px;display:flex;gap:10px;flex-wrap:wrap;}
.btn-print{padding:9px 22px;background:#0a7e74;color:#fff;border:none;border-radius:8px;font-size:.88rem;font-weight:600;cursor:pointer;}
.btn-back{padding:9px 16px;background:#fff;border:1px solid #dde8e6;color:#6b8f8b;border-radius:8px;font-size:.88rem;text-decoration:none;display:inline-block;}
.btn-back:hover{border-color:#0a7e74;color:#0a7e74;}
.invoice{background:#fff;max-width:760px;margin:0 auto;border-radius:12px;box-shadow:0 4px 20px rgba(10,126,116,0.10);overflow:hidden;}
.inv-header{background:#0a7e74;padding:26px 32px;display:flex;justify-content:space-between;align-items:flex-start;border-bottom:3px solid #f0c040;}
.inv-brand h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.7rem;}
.inv-brand p{color:rgba(255,255,255,.7);font-size:.82rem;margin-top:3px;}
.inv-meta{text-align:right;}
.inv-meta .inv-num{color:#f0c040;font-size:1.05rem;font-weight:700;}
.inv-meta p{color:rgba(255,255,255,.8);font-size:.8rem;margin-top:3px;}
.status-band{padding:9px 32px;font-size:.83rem;font-weight:600;display:flex;align-items:center;gap:7px;}
.status-paid{background:#d4edda;color:#155724;}
.status-cod{background:#fff3cd;color:#856404;}
.status-pending{background:#fff3cd;color:#856404;}
.status-refunded{background:#d1ecf1;color:#0c5460;}
.inv-body{padding:24px 32px;}
.info-cols{display:grid;grid-template-columns:1fr 1fr;gap:18px;margin-bottom:22px;}
.info-block h4{font-size:.7rem;text-transform:uppercase;letter-spacing:.06em;color:#6b8f8b;margin-bottom:8px;font-weight:600;}
.info-block p{font-size:.88rem;line-height:1.7;color:#3d5c58;}
hr{border:none;border-top:1px solid #dde8e6;margin:18px 0;}
.items-table{width:100%;border-collapse:collapse;font-size:.86rem;margin-bottom:18px;}
.items-table th{padding:9px 11px;border-bottom:2px solid #0a7e74;text-align:left;font-size:.74rem;text-transform:uppercase;color:#6b8f8b;font-weight:600;background:#e8f5f3;}
.items-table td{padding:9px 11px;border-bottom:1px solid #dde8e6;color:#1a2e2c;}
.items-table tr:last-child td{border-bottom:none;}
.num{text-align:right;}
.badge-gst{font-size:.7rem;background:#d4edda;color:#155724;border-radius:10px;padding:2px 7px;}
.badge-disc{font-size:.7rem;background:#f8d7da;color:#721c24;border-radius:10px;padding:2px 7px;}
.totals{display:flex;justify-content:flex-end;margin-top:16px;}
.totals-table{width:300px;}
.totals-table td{padding:6px 0;font-size:.88rem;color:#1a2e2c;border:none;}
.totals-table td:last-child{text-align:right;font-weight:600;}
.delivery-row td{color:#0a7e74 !important;font-weight:600;}
.grand-row td{border-top:2px solid #0a7e74 !important;padding-top:10px;font-size:1.05rem;font-weight:700;color:#0a7e74;}
.pay-section{background:#f4f6f5;border-radius:8px;padding:13px 15px;margin-top:18px;border:1px solid #dde8e6;}
.pay-section h4{font-size:.72rem;text-transform:uppercase;letter-spacing:.06em;color:#6b8f8b;margin-bottom:9px;font-weight:600;}
.pay-detail{display:flex;gap:22px;flex-wrap:wrap;}
.pay-item .lbl{font-size:.7rem;color:#6b8f8b;text-transform:uppercase;}
.pay-item .val{font-size:.85rem;font-weight:600;color:#1a2e2c;margin-top:2px;}
.inv-footer{padding:16px 32px;background:#f4f6f5;border-top:1px solid #dde8e6;display:flex;justify-content:space-between;align-items:center;font-size:.76rem;color:#6b8f8b;}
@media print{
    body{background:#fff;padding:0;}
    .print-bar{display:none;}
    .invoice{box-shadow:none;border-radius:0;}
}
</style>
</head>
<body>

<div class="print-bar">
    <button class="btn-print" onclick="window.print()">🖨 Print / Save PDF</button>
    <a href="myOrders.jsp" class="btn-back">← My Orders</a>
    <% if (sessionRole != null) { %>
    <a href="billing?action=list" class="btn-back">← Bills List</a>
    <% } %>
</div>

<div class="invoice">
    <!-- Header -->
    <div class="inv-header">
        <div class="inv-brand">
            <h1>BillSync</h1>
            <p>SIBS — Smart Inventory &amp; Billing System</p>
            <p style="margin-top:5px;font-size:.76rem;color:rgba(255,255,255,.6);">Tax Invoice / Payment Receipt</p>
        </div>
        <div class="inv-meta">
            <div class="inv-num"><%= invoiceNum %></div>
            <p>Bill ID: #<%= billId %></p>
            <p>Date: <%= billDateStr %></p>
        </div>
    </div>

    <!-- Payment status band -->
    <%
    String ps = bill.getPaymentStatus() != null ? bill.getPaymentStatus() : "PENDING";
    String pm = bill.getPaymentMethod()  != null ? bill.getPaymentMethod()  : "—";
    boolean isCOD = "COD".equals(pm) || "Cash on Delivery".equals(pm) || "Cash".equals(pm);
    String bandClass = "PAID".equals(ps) || "CONFIRMED".equals(ps) ? "status-paid"
                     : "REFUNDED".equals(ps) ? "status-refunded"
                     : isCOD ? "status-cod" : "status-pending";
    String bandIcon  = "PAID".equals(ps) || "CONFIRMED".equals(ps) ? "✅"
                     : "REFUNDED".equals(ps) ? "↩" : isCOD ? "💵" : "⏳";
    %>
    <div class="status-band <%= bandClass %>">
        <span><%= bandIcon %></span>
        <span>Payment: <strong><%= ps %></strong>
        <% if (payment != null && payment.getTransactionId() != null
               && !payment.getTransactionId().startsWith("COD_PENDING")) { %>
            &nbsp;·&nbsp; Txn ID: <%= payment.getTransactionId() %>
        <% } %>
        <% if (isCOD && !"PAID".equals(ps)) { %>&nbsp;·&nbsp; Cash collected on delivery<% } %>
        </span>
    </div>

    <div class="inv-body">
        <div class="info-cols">
            <div class="info-block">
                <h4>Billed To</h4>
                <p>
                    <strong><%= bill.getCustomerName() != null ? bill.getCustomerName() : "Customer" %></strong><br>
                    <%= bill.getCustomerPhone() != null ? bill.getCustomerPhone() : "" %>
                </p>
            </div>
            <div class="info-block">
                <h4>Delivery Address</h4>
                <p>
                    <% if (bill.getShippingAddress() != null && !bill.getShippingAddress().isEmpty()) { %>
                        <%= bill.getShippingAddress().replace("\n", "<br>") %>
                    <% } else { %>—<% } %>
                </p>
            </div>
        </div>

        <hr>

        <!-- Items table -->
        <table class="items-table">
            <thead>
                <tr>
                    <th>#</th><th>Product</th>
                    <th class="num">Qty</th><th class="num">Unit Price</th>
                    <th class="num">Disc.</th><th class="num">GST</th><th class="num">Line Total</th>
                </tr>
            </thead>
            <tbody>
            <%
            if (items != null && !items.isEmpty()) {
                int sno = 1;
                for (BillItem item : items) {
                    double p2    = item.getUnitPrice()   != null ? item.getUnitPrice().doubleValue()   : 0;
                    int    qty2  = item.getQuantity();
                    double d2    = item.getDiscountPct() != null ? item.getDiscountPct().doubleValue() : 0;
                    double g2    = item.getGstPct()      != null ? item.getGstPct().doubleValue()      : 0;
                    double base2 = p2 * qty2;
                    double disc2 = base2 * d2 / 100;
                    double tax2  = (base2 - disc2) * g2 / 100;
                    double line2 = base2 - disc2 + tax2;
            %>
            <tr>
                <td style="color:#aaa;"><%= sno++ %></td>
                <td><strong><%= item.getProductName() %></strong></td>
                <td class="num"><%= qty2 %></td>
                <td class="num">₹<%= String.format("%.2f", p2) %></td>
                <td class="num">
                    <span class="badge-disc"><%= d2 > 0 ? "-₹" + String.format("%.2f", disc2) : "—" %></span>
                </td>
                <td class="num">
                    <span class="badge-gst"><%= g2 > 0 ? "+₹" + String.format("%.2f", tax2) : "—" %></span>
                </td>
                <td class="num" style="font-weight:700;">₹<%= String.format("%.2f", line2) %></td>
            </tr>
            <% } } else { %>
            <tr><td colspan="7" style="text-align:center;color:#aaa;padding:20px;">No items found.</td></tr>
            <% } %>
            </tbody>
        </table>

        <!-- Totals breakdown -->
        <div class="totals">
            <table class="totals-table">
                <tr>
                    <td>Items Subtotal:</td>
                    <td>₹<%= String.format("%.2f", itemsBase) %></td>
                </tr>
                <% if (totalDiscount > 0) { %>
                <tr>
                    <td style="color:#e05050;">Discount:</td>
                    <td style="color:#e05050;">-₹<%= String.format("%.2f", totalDiscount) %></td>
                </tr>
                <% } %>
                <% if (totalGst > 0) { %>
                <tr>
                    <td style="color:#27ae60;">GST:</td>
                    <td style="color:#27ae60;">+₹<%= String.format("%.2f", totalGst) %></td>
                </tr>
                <% } %>
                <% if (deliveryCharge > 0) { %>
                <tr class="delivery-row">
                    <td>🚚 Delivery Charge:</td>
                    <td>+₹<%= String.format("%.2f", deliveryCharge) %></td>
                </tr>
                <% } else if (bill.getShippingAddress() != null && !bill.getShippingAddress().isEmpty()) { %>
                <tr class="delivery-row">
                    <td>🚚 Delivery:</td>
                    <td style="color:#27ae60;font-weight:700;">FREE</td>
                </tr>
                <% } %>
                <%-- FIX: grandTotal = itemsBase - discount + gst + deliveryCharge --%>
                <tr class="grand-row">
                    <td>Grand Total:</td>
                    <td>₹<%= String.format("%.2f", grandTotal) %></td>
                </tr>
            </table>
        </div>

        <!-- Payment section -->
        <div class="pay-section">
            <h4>Payment Information</h4>
            <div class="pay-detail">
                <div class="pay-item"><div class="lbl">Method</div><div class="val"><%= pm %></div></div>
                <div class="pay-item"><div class="lbl">Payment Status</div><div class="val"><%= ps %></div></div>
                <div class="pay-item">
                    <div class="lbl">Order Status</div>
                    <div class="val"><%= bill.getOrderStatus() != null ? bill.getOrderStatus() : "PLACED" %></div>
                </div>
                <% if (deliveryCharge > 0) { %>
                <div class="pay-item">
                    <div class="lbl">Delivery Charge</div>
                    <div class="val">₹<%= String.format("%.2f", deliveryCharge) %></div>
                </div>
                <% } %>
                <% if (payment != null && payment.getTransactionId() != null
                       && !payment.getTransactionId().startsWith("COD_PENDING")) { %>
                <div class="pay-item">
                    <div class="lbl">Transaction ID</div>
                    <div class="val" style="font-family:monospace;font-size:.82rem;">
                        <%= payment.getTransactionId() %>
                    </div>
                </div>
                <% } %>
            </div>
        </div>
    </div>

    <div class="inv-footer">
        <span>Thank you for your order! &nbsp;·&nbsp; Support: support@sibs.com</span>
        <span>Computer-generated invoice · No signature required</span>
    </div>
</div>
</body>
</html>
