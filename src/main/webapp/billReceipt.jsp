<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.BillDAO" %>
<%@ page import="com.sibs.model.Bill" %>
<%@ page import="com.sibs.model.BillItem" %>
<%@ page import="java.util.List" %>
<%
    if (session.getAttribute("customerId") == null &&
        session.getAttribute("userId")     == null) {
        response.sendRedirect("login.jsp");
        return;
    }

    int billId = 0;
    try { billId = Integer.parseInt(request.getParameter("billId")); }
    catch (Exception ignored) {}

    BillDAO dao  = new BillDAO();
    Bill    bill = dao.getBillWithItems(billId);

    if (bill == null) {
        response.sendRedirect("customerDashboard.jsp?tab=bills");
        return;
    }
    List<BillItem> items = bill.getItems();

    // ── Read deliveryCharge from URL param "dc"
    //    (session is already cleared by RazorpayServlet before redirect) ──
    double deliveryCharge = 0.0;
    String dcParam = request.getParameter("dc");
    if (dcParam != null && !dcParam.isEmpty()) {
        try { deliveryCharge = Double.parseDouble(dcParam); } catch (Exception ignored) {}
    }
    // Fallback: try to read from bill model if URL param missing
    if (deliveryCharge == 0.0 && bill.getDeliveryCharge() != null) {
        try { deliveryCharge = bill.getDeliveryCharge().doubleValue(); } catch (Exception ignored) {}
    }

    // ── FIX 5: compute totals correctly ──
    // subtotal  = sum of (unit_price * qty) for each item
    // discount  = sum of discount amounts
    // tax       = sum of GST amounts
    // itemsTotal = subtotal - discount + tax  (what bill.getTotalAmount() should represent)
    // grandTotal = itemsTotal + deliveryCharge

    double billSubtotal    = 0;
    double billDiscount    = 0;
    double billTax         = 0;

    if (items != null) {
        for (BillItem bi : items) {
            double p = bi.getUnitPrice()   != null ? bi.getUnitPrice().doubleValue()   : 0;
            double q = bi.getQuantity();
            double d = bi.getDiscountPct() != null ? bi.getDiscountPct().doubleValue() : 0;
            double g = bi.getGstPct()      != null ? bi.getGstPct().doubleValue()      : 0;
            double base = p * q;
            double disc = base * d / 100;
            double tax  = (base - disc) * g / 100;
            billSubtotal += base;
            billDiscount += disc;
            billTax      += tax;
        }
    }
    double billItemsTotal  = billSubtotal - billDiscount + billTax;
    double billGrandTotal  = billItemsTotal + deliveryCharge;
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Bill #<%= bill.getBillId() %></title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@600;700&family=DM+Sans:wght@400;500;600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{--primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;--gold:#f0c040;--surface:#ffffff;--border:#dde8e6;--text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;--success:#27a96c;--bg:#f4f6f5;--danger:#e05050;}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);min-height:100vh;padding:30px 20px;}
.receipt{max-width:680px;margin:0 auto;background:var(--surface);border:1px solid var(--border);border-radius:16px;overflow:hidden;box-shadow:0 4px 24px rgba(10,126,116,0.10);}
.receipt-head{background:var(--primary);padding:1.8rem 2rem;text-align:center;border-bottom:3px solid var(--gold);}
.brand{font-family:'Playfair Display',serif;font-size:2rem;color:#fff;}
.brand span{color:var(--gold);}
.receipt-head p{color:rgba(255,255,255,0.65);font-size:.78rem;margin-top:.2rem;}
.success-badge{display:inline-block;background:rgba(255,255,255,0.15);border:1px solid rgba(255,255,255,0.3);color:#fff;padding:.35rem .9rem;border-radius:20px;font-size:.8rem;font-weight:600;margin-top:.75rem;}
.receipt-meta{display:grid;grid-template-columns:1fr 1fr;gap:1rem;padding:1.2rem 2rem;border-bottom:1px solid var(--border);background:var(--primary-lt);}
.meta-item label{font-size:.72rem;text-transform:uppercase;letter-spacing:.06em;color:var(--muted);display:block;margin-bottom:.25rem;}
.meta-item span{font-size:.9rem;font-weight:600;color:var(--text);}
.ship-block{padding:.85rem 2rem;background:#eff6ff;border-bottom:1px solid #bfdbfe;}
.ship-block strong{font-size:.72rem;text-transform:uppercase;letter-spacing:.06em;color:#1e40af;display:block;margin-bottom:.3rem;}
.ship-block p{font-size:.85rem;color:#334155;white-space:pre-line;line-height:1.6;margin:0;}
.receipt-body{padding:1.2rem 2rem;}
.items-table{width:100%;border-collapse:collapse;margin-bottom:1.2rem;}
.items-table th{font-size:.72rem;text-transform:uppercase;letter-spacing:.06em;color:var(--primary);padding:.5rem .4rem;text-align:left;border-bottom:2px solid var(--border);font-weight:700;background:var(--primary-lt);}
.items-table td{padding:.65rem .4rem;font-size:.87rem;color:var(--text2);border-bottom:1px solid var(--border);}
.items-table td:last-child,.items-table th:last-child{text-align:right;}
.totals{background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:1rem 1.2rem;}
.tot-row{display:flex;justify-content:space-between;padding:.35rem 0;font-size:.88rem;}
.tot-row .lbl{color:var(--muted);}
.tot-row.discount .val{color:var(--danger);}
.tot-row.gst .val{color:var(--success);}
.tot-row.delivery .lbl,.tot-row.delivery .val{color:var(--primary);font-weight:700;}
.tot-row.delivery-free .lbl,.tot-row.delivery-free .val{color:var(--success);font-weight:700;}
.tot-divider{border:none;border-top:2px solid var(--primary);margin:.55rem 0;}
.tot-row.grand{font-size:1.1rem;font-weight:700;padding-top:.45rem;}
.tot-row.grand .lbl{color:var(--text);}
.tot-row.grand .val{color:var(--primary);}
.receipt-actions{padding:1.2rem 2rem;display:flex;gap:.75rem;border-top:1px solid var(--border);background:var(--bg);}
.btn{padding:.65rem 1.4rem;border-radius:9px;border:none;font-weight:600;font-size:.85rem;cursor:pointer;font-family:'DM Sans',sans-serif;transition:all .2s;text-decoration:none;display:inline-flex;align-items:center;}
.btn-gold{background:var(--gold);color:#6b4d00;}.btn-gold:hover{background:#c9a020;}
.btn-outline{background:transparent;border:1.5px solid var(--border);color:var(--text2);}.btn-outline:hover{border-color:var(--primary);color:var(--primary);}
@media print{body{background:#fff;padding:0;}.receipt{border:none;border-radius:0;box-shadow:none;}.receipt-head{background:var(--primary) !important;-webkit-print-color-adjust:exact;}.receipt-actions{display:none;}}
</style>
</head>
<body>
<div class="receipt">

  <div class="receipt-head">
    <div class="brand">Bill<span>Sync</span></div>
    <p>Smart Inventory &amp; Billing System</p>
    <div class="success-badge">✅ <%= bill.getOrderStatus() %></div>
  </div>

  <div class="receipt-meta">
    <div class="meta-item">
      <label>Bill No.</label>
      <span>#<%= String.format("%04d", bill.getBillId()) %></span>
    </div>
    <div class="meta-item">
      <label>Date &amp; Time</label>
      <span><%= bill.getBillDate() %></span>
    </div>
    <div class="meta-item">
      <label>Customer</label>
      <span><%= bill.getCustomerName() %></span>
    </div>
    <div class="meta-item">
      <label>Payment Mode</label>
      <span><%= bill.getPaymentMethod() %></span>
    </div>
  </div>

  <% if (bill.getShippingAddress() != null && !bill.getShippingAddress().trim().isEmpty()) { %>
  <div class="ship-block">
    <strong>📍 Delivery Address</strong>
    <p><%= bill.getShippingAddress() %></p>
  </div>
  <% } %>

  <div class="receipt-body">
    <table class="items-table">
      <thead>
        <tr><th>#</th><th>Product</th><th>Qty</th><th>Price</th><th>GST %</th><th>Total</th></tr>
      </thead>
      <tbody>
        <% int sno = 1;
           if (items != null) { for (BillItem bi : items) { %>
        <tr>
          <td><%= sno++ %></td>
          <td><%= bi.getProductName() %></td>
          <td><%= bi.getQuantity() %></td>
          <td>₹<%= String.format("%.2f", bi.getUnitPrice() != null ? bi.getUnitPrice().doubleValue() : 0) %></td>
          <td><%= bi.getGstPct() != null ? bi.getGstPct() : 0 %>%</td>
          <td>₹<%= String.format("%.2f", bi.getLineTotal() != null ? bi.getLineTotal().doubleValue() : 0) %></td>
        </tr>
        <% } } %>
      </tbody>
    </table>

    <%-- FIX 5: full breakdown — subtotal → discount → GST → delivery → grand total --%>
    <div class="totals">

      <div class="tot-row">
        <span class="lbl">Items subtotal</span>
        <span class="val">₹<%= String.format("%.2f", billSubtotal) %></span>
      </div>

      <% if (billDiscount > 0) { %>
      <div class="tot-row discount">
        <span class="lbl">Discount</span>
        <span class="val">-₹<%= String.format("%.2f", billDiscount) %></span>
      </div>
      <% } %>

      <div class="tot-row gst">
        <span class="lbl">GST / Tax</span>
        <span class="val">+₹<%= String.format("%.2f", billTax) %></span>
      </div>

      <% if (deliveryCharge > 0) { %>
      <div class="tot-row delivery">
        <span class="lbl">🚚 Delivery Charge</span>
        <span class="val">+₹<%= String.format("%.2f", deliveryCharge) %></span>
      </div>
      <% } else { %>
      <div class="tot-row delivery-free">
        <span class="lbl">🚚 Delivery</span>
        <span class="val">FREE</span>
      </div>
      <% } %>

      <hr class="tot-divider">

      <%-- Grand total = items total (subtotal - discount + tax) + delivery --%>
      <div class="tot-row grand">
        <span class="lbl">Grand Total</span>
        <span class="val">₹<%= String.format("%.2f", billGrandTotal) %></span>
      </div>

    </div>
  </div>

  <div class="receipt-actions">
    <button class="btn btn-gold" onclick="window.print()">🖨 Print Receipt</button>
    <a href="customerDashboard.jsp?tab=bills" class="btn btn-outline">📋 My Bills</a>
    <a href="myOrders.jsp" class="btn btn-outline">📦 My Orders</a>
  </div>

</div>
</body>
</html>
