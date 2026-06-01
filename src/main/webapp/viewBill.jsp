<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.model.Bill, com.sibs.model.BillItem, com.sibs.dao.PaymentDAO, com.sibs.model.Payment, java.util.List, java.text.SimpleDateFormat, java.math.BigDecimal" %>
<%
    // Auth guard
    Object user = session.getAttribute("customerId");
    if (user == null) user = session.getAttribute("userId");
    if (user == null) { response.sendRedirect("login.jsp?msg=session_expired"); return; }

    Bill bill = (Bill) request.getAttribute("bill");
    if (bill == null) { response.sendRedirect("billing?action=list&msg=no_data"); return; }

    // Get payment record
    Payment payment = null;
    try { payment = new PaymentDAO().getSuccessfulPayment(bill.getBillId()); } catch (Exception ignored) {}

    SimpleDateFormat sdf = new SimpleDateFormat("dd MMM yyyy, hh:mm a");
    String billDateStr = bill.getBillDate() != null ? sdf.format(bill.getBillDate()) : "—";

    // ── FIX 5: Get delivery charge from bill model ──
    double deliveryCharge = 0;
    try {
        if (bill.getDeliveryCharge() != null)
            deliveryCharge = bill.getDeliveryCharge().doubleValue();
    } catch (Exception ignored) {}

    // ── FIX 5: Calculate all totals correctly from items ──
    List<BillItem> items = bill.getItems();
    double subtotal      = 0;
    double totalDiscount = 0;
    double totalTax      = 0;

    if (items != null) {
        for (BillItem item : items) {
            double p  = item.getUnitPrice()   != null ? item.getUnitPrice().doubleValue()   : 0;
            double q  = item.getQuantity();
            double d  = item.getDiscountPct() != null ? item.getDiscountPct().doubleValue() : 0;
            double g  = item.getGstPct()      != null ? item.getGstPct().doubleValue()      : 0;
            double base = p * q;
            double disc = base * d / 100;
            double tax  = (base - disc) * g / 100;
            subtotal      += base;
            totalDiscount += disc;
            totalTax      += tax;
        }
    }
    // itemsTotal = what customer pays for products (after discount, with tax)
    double itemsTotal = subtotal - totalDiscount + totalTax;
    // grandTotal = itemsTotal + delivery — this is the full amount charged
    double grandTotal = itemsTotal + deliveryCharge;

    String sessionRole = (String) session.getAttribute("role");
    boolean isCustomer = (session.getAttribute("customerId") != null);
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Invoice #<%= bill.getBillId() %></title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;700&family=Playfair+Display:wght@700&display=swap" rel="stylesheet">
<style>
*{box-sizing:border-box;margin:0;padding:0;}
body{font-family:'DM Sans',sans-serif;background:#f4f6f5;color:#1a2e2c;padding:32px 16px;}
.print-bar{max-width:820px;margin:0 auto 14px;display:flex;gap:10px;flex-wrap:wrap;}
.btn{padding:9px 20px;border-radius:8px;font-size:.88rem;font-weight:600;cursor:pointer;border:none;text-decoration:none;display:inline-block;}
.btn-print{background:#0a7e74;color:#fff;}
.btn-back{background:transparent;border:1px solid #ccc;color:#555;}
.invoice{background:#fff;max-width:820px;margin:0 auto;border-radius:12px;
    box-shadow:0 4px 20px rgba(10,126,116,0.10);overflow:hidden;}
.inv-header{background:#0a7e74;padding:24px 32px;display:flex;justify-content:space-between;align-items:flex-start;}
.inv-brand h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.65rem;}
.inv-brand p{color:rgba(255,255,255,.7);font-size:.8rem;margin-top:3px;}
.inv-meta{text-align:right;}
.inv-num{color:#f0c040;font-size:1rem;font-weight:700;}
.inv-meta p{color:rgba(255,255,255,.8);font-size:.78rem;margin-top:3px;}
/* Status band */
.status-band{padding:8px 32px;font-size:.83rem;font-weight:600;display:flex;align-items:center;gap:7px;}
.s-paid    {background:#e8f5e9;color:#2e7d32;}
.s-cod     {background:#fff8e1;color:#f57f17;}
.s-pending {background:#fff8e1;color:#f57f17;}
.s-refunded{background:#e3f2fd;color:#1565c0;}
/* Body */
.inv-body{padding:24px 32px;}
.info-cols{display:grid;grid-template-columns:1fr 1fr;gap:18px;margin-bottom:20px;}
.info-block h4{font-size:.7rem;text-transform:uppercase;letter-spacing:.06em;color:#888;margin-bottom:7px;font-weight:600;}
.info-block p{font-size:.88rem;line-height:1.7;color:#333;}
hr{border:none;border-top:1px solid #e8e8e8;margin:16px 0;}
/* Table */
table{width:100%;border-collapse:collapse;margin-bottom:16px;}
thead th{padding:9px 11px;border-bottom:2px solid #0a7e74;text-align:left;font-size:.73rem;
    text-transform:uppercase;color:#555;font-weight:600;}
tbody td{padding:9px 11px;border-bottom:1px solid #f0f0f0;font-size:.86rem;color:#3d5c58;}
tbody tr:last-child td{border-bottom:none;}
.num{text-align:right;}
.badge{padding:2px 8px;border-radius:12px;font-size:.7rem;font-weight:bold;}
.badge-gst {background:#d4edda;color:#155724;}
.badge-disc{background:#f8d7da;color:#721c24;}
/* Totals */
.totals-wrap{display:flex;justify-content:flex-end;margin-top:16px;}
.totals-table{width:320px;}
.totals-table td{padding:6px 0;font-size:.88rem;border:none;color:#333;}
.totals-table td:last-child{text-align:right;font-weight:600;}
.totals-table .discount-row td{color:#e05050;}
.totals-table .tax-row      td{color:#27ae60;}
.totals-table .delivery-row td{color:#0a7e74;}
.totals-table .free-row     td{color:#27ae60;}
.totals-table .grand-row    td{border-top:2px solid #0a7e74;padding-top:10px;
    font-size:1rem;font-weight:700;color:#0a7e74;}
/* Payment info */
.pay-info{background:#f8f9fa;border-radius:8px;padding:12px 14px;margin-top:16px;}
.pay-info h4{font-size:.7rem;text-transform:uppercase;letter-spacing:.06em;color:#888;margin-bottom:8px;font-weight:600;}
.pay-detail{display:flex;gap:20px;flex-wrap:wrap;}
.pay-item .lbl{font-size:.7rem;color:#888;text-transform:uppercase;}
.pay-item .val{font-size:.86rem;font-weight:600;color:#1a2e2c;font-family:monospace;}
/* Footer */
.inv-footer{padding:14px 32px;background:#f8f9fa;border-top:1px solid #e8e8e8;
    display:flex;justify-content:space-between;font-size:.75rem;color:#888;}
/* Actions (admin/staff only) */
.inv-actions{background:#fff3cd;border:1px solid #f0c040;border-radius:8px;padding:14px;margin-top:18px;}
.inv-actions h4{font-size:.8rem;font-weight:700;color:#856404;margin-bottom:10px;text-transform:uppercase;}
.action-row{display:flex;gap:10px;align-items:center;flex-wrap:wrap;}
.action-row select,.action-row input{background:#fff;border:1px solid #ccc;border-radius:6px;
    padding:7px 10px;font-family:'DM Sans',sans-serif;font-size:.84rem;}
.btn-action{padding:8px 18px;background:#0a7e74;color:#fff;border:none;border-radius:7px;
    font-weight:600;cursor:pointer;font-size:.84rem;}
@media print{
    body{background:#fff;padding:0;}
    .print-bar,.inv-actions{display:none;}
    .invoice{box-shadow:none;border-radius:0;}
}
</style>
</head>
<body>

<div class="print-bar">
    <button class="btn btn-print" onclick="window.print()">🖨 Print Invoice</button>
    <% if (sessionRole != null) { %>
    <a href="billing?action=list" class="btn btn-back">← Bills List</a>
    <% } %>
    <% if (isCustomer) { %>
    <a href="myOrders.jsp" class="btn btn-back">← My Orders</a>
    <% } %>
</div>

<div class="invoice">

    <!-- Header -->
    <div class="inv-header">
        <div class="inv-brand">
            <h1>BillSync</h1>
            <p>SIBS — Smart Inventory &amp; Billing System</p>
        </div>
        <div class="inv-meta">
            <div class="inv-num">INV-<%= String.format("%08d", bill.getBillId()) %></div>
            <p>Bill #<%= bill.getBillId() %></p>
            <p><%= billDateStr %></p>
        </div>
    </div>

    <!-- Payment status band -->
    <%
    String ps2 = bill.getPaymentStatus() != null ? bill.getPaymentStatus() : "PENDING";
    String pm2 = bill.getPaymentMethod()  != null ? bill.getPaymentMethod()  : "—";
    boolean isCOD = "COD".equals(pm2) || "Cash".equals(pm2) || "Cash on Delivery".equals(pm2);
    String bandCls  = "PAID".equals(ps2)||"CONFIRMED".equals(ps2) ? "s-paid"
                    : "REFUNDED".equals(ps2) ? "s-refunded"
                    : isCOD ? "s-cod" : "s-pending";
    String bandIcon = "PAID".equals(ps2)||"CONFIRMED".equals(ps2) ? "✅"
                    : "REFUNDED".equals(ps2) ? "↩" : isCOD ? "💵" : "⏳";
    %>
    <div class="status-band <%= bandCls %>">
        <span><%= bandIcon %></span>
        <span>Payment: <strong><%= ps2 %></strong>
        <% if (payment != null && payment.getTransactionId() != null
               && !payment.getTransactionId().startsWith("COD_PENDING")) { %>
        &nbsp;·&nbsp; Txn: <%= payment.getTransactionId() %>
        <% } %>
        <% if (isCOD && !"PAID".equals(ps2)) { %>&nbsp;·&nbsp; Cash to be collected on delivery<% } %>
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
        <table>
            <thead>
                <tr>
                    <th>#</th><th>Product</th><th class="num">Qty</th>
                    <th class="num">Unit Price</th><th class="num">Disc.</th>
                    <th class="num">GST</th><th class="num">Line Total</th>
                </tr>
            </thead>
            <tbody>
            <%
            if (items != null && !items.isEmpty()) {
                int sno = 1;
                for (BillItem item : items) {
                    double p2  = item.getUnitPrice()   != null ? item.getUnitPrice().doubleValue()   : 0;
                    double q2  = item.getQuantity();
                    double d2  = item.getDiscountPct() != null ? item.getDiscountPct().doubleValue() : 0;
                    double g2  = item.getGstPct()      != null ? item.getGstPct().doubleValue()      : 0;
                    double base2 = p2 * q2;
                    double disc2 = base2 * d2 / 100;
                    double tax2  = (base2 - disc2) * g2 / 100;
                    double line2 = base2 - disc2 + tax2;
            %>
            <tr>
                <td style="color:#aaa;"><%= sno++ %></td>
                <td><strong><%= item.getProductName() %></strong></td>
                <td class="num"><%= (int)q2 %></td>
                <td class="num">₹<%= String.format("%.2f", p2) %></td>
                <td class="num"><span class="badge badge-disc"><%= d2 > 0 ? "-₹"+String.format("%.2f",disc2) : "—" %></span></td>
                <td class="num"><span class="badge badge-gst"><%= g2 > 0 ? "+₹"+String.format("%.2f",tax2) : "—" %></span></td>
                <td class="num" style="font-weight:700;">₹<%= String.format("%.2f", line2) %></td>
            </tr>
            <% } } else { %>
            <tr><td colspan="7" style="text-align:center;color:#aaa;padding:20px;">No items.</td></tr>
            <% } %>
            </tbody>
        </table>

        <%-- FIX 5: Full totals breakdown — subtotal → discount → GST → delivery → grand total --%>
        <div class="totals-wrap">
            <table class="totals-table">

                <tr>
                    <td>Items Subtotal:</td>
                    <td>₹<%= String.format("%.2f", subtotal) %></td>
                </tr>

                <% if (totalDiscount > 0) { %>
                <tr class="discount-row">
                    <td>Discount:</td>
                    <td>-₹<%= String.format("%.2f", totalDiscount) %></td>
                </tr>
                <% } %>

                <% if (totalTax > 0) { %>
                <tr class="tax-row">
                    <td>GST / Tax:</td>
                    <td>+₹<%= String.format("%.2f", totalTax) %></td>
                </tr>
                <% } %>

                <% if (deliveryCharge > 0) { %>
                <tr class="delivery-row">
                    <td>🚚 Delivery Charge:</td>
                    <td>+₹<%= String.format("%.2f", deliveryCharge) %></td>
                </tr>
                <% } else if (bill.getShippingAddress() != null && !bill.getShippingAddress().isEmpty()) { %>
                <tr class="free-row">
                    <td>🚚 Delivery:</td>
                    <td>FREE</td>
                </tr>
                <% } %>

                <%-- Grand total = items (subtotal - discount + tax) + delivery --%>
                <tr class="grand-row">
                    <td>Grand Total:</td>
                    <td>₹<%= String.format("%.2f", grandTotal) %></td>
                </tr>

            </table>
        </div>

        <!-- Payment info -->
        <div class="pay-info">
            <h4>Payment Details</h4>
            <div class="pay-detail">
                <div class="pay-item">
                    <div class="lbl">Method</div>
                    <div class="val"><%= pm2 %></div>
                </div>
                <div class="pay-item">
                    <div class="lbl">Status</div>
                    <div class="val"><%= ps2 %></div>
                </div>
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
                    <div class="val"><%= payment.getTransactionId() %></div>
                </div>
                <% } %>
            </div>
        </div>

    
        

    </div><!-- /inv-body -->

    <div class="inv-footer">
        <span>Thank you! · Support: support@sibs.com</span>
        <span>Computer-generated · No signature required</span>
    </div>
</div>

</body>
</html>
