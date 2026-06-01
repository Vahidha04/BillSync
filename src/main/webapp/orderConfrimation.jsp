<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="com.sibs.dao.OrderDAO, com.sibs.model.Order, com.sibs.model.OrderItem" %>
<%
    Integer customerId = (Integer) session.getAttribute("customerId");
    if (customerId == null) { response.sendRedirect(request.getContextPath() + "/customerLogin.jsp"); return; }

    int orderId = 0;
    try { orderId = Integer.parseInt(request.getParameter("orderId")); } catch (Exception ignored) {}

    Order order = null;
    if (orderId > 0) {
        try { order = new OrderDAO().getOrderById(orderId); } catch (Exception ignored) {}
    }
    if (order == null || order.getCustomerId() != customerId) {
        response.sendRedirect(request.getContextPath() + "/myOrders.jsp"); return;
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Order Confirmed — SIBS</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{--teal:#0a7e74;--gold:#f0c040;--bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;--text:#1a2e2c;--muted:#6b8f8b;--success:#27a96c;}
*{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--bg);color:var(--text);font-family:'DM Sans',sans-serif;min-height:100vh;}
header{background:var(--teal);padding:14px 32px;border-bottom:3px solid var(--gold);}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.5rem;}
.container{max-width:680px;margin:40px auto;padding:0 20px;}
.success-circle{width:80px;height:80px;border-radius:50%;background:var(--success);display:flex;align-items:center;justify-content:center;margin:0 auto 24px;animation:pop .5s cubic-bezier(.36,.07,.19,.97) both;}
@keyframes pop{0%{transform:scale(0)}80%{transform:scale(1.1)}100%{transform:scale(1)}}
.tick{width:36px;height:36px;stroke:#fff;stroke-width:3;fill:none;stroke-dasharray:50;stroke-dashoffset:50;animation:draw .5s .4s ease forwards;}
@keyframes draw{to{stroke-dashoffset:0;}}
.card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:24px;margin-bottom:20px;text-align:center;box-shadow:0 2px 12px rgba(10,126,116,0.07);}
.order-id{font-size:1.5rem;font-family:'Playfair Display',serif;color:var(--teal);margin:8px 0;}
.status-badge{display:inline-block;padding:4px 14px;border-radius:20px;font-size:.82rem;font-weight:600;background:#d4edda;color:#155724;border:1px solid #b8dfc5;margin-bottom:16px;}
.info-grid{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:12px;text-align:left;}
.info-item .lbl{font-size:.78rem;text-transform:uppercase;letter-spacing:.05em;color:var(--muted);margin-bottom:3px;}
.info-item .val{font-size:.95rem;color:var(--text);}
.items-table{width:100%;border-collapse:collapse;font-size:.9rem;text-align:left;}
.items-table th{padding:10px 12px;border-bottom:2px solid var(--teal);color:var(--muted);font-weight:500;font-size:.8rem;text-transform:uppercase;background:#e8f5f3;}
.items-table td{padding:10px 12px;border-bottom:1px solid var(--border);color:var(--text);}
.items-table .subtotal{color:var(--teal);font-weight:600;text-align:right;}
.items-table .total-row td{border-bottom:none;font-weight:700;color:var(--teal);font-size:1rem;}
.actions{display:flex;gap:12px;justify-content:center;flex-wrap:wrap;margin-top:20px;}
.btn{padding:12px 28px;border-radius:8px;font-size:.95rem;font-weight:600;cursor:pointer;border:none;text-decoration:none;display:inline-block;}
.btn-primary{background:var(--teal);color:#fff;}.btn-primary:hover{background:#085c55;}
.btn-outline{background:transparent;color:var(--teal);border:2px solid var(--teal);}.btn-outline:hover{background:var(--teal);color:#fff;}
</style>
</head>
<body>
<header><h1>BillSync — SIBS</h1></header>
<div class="container">
    <div class="card">
        <div class="success-circle">
            <svg class="tick" viewBox="0 0 24 24"><polyline points="20 6 9 17 4 12"/></svg>
        </div>
        <h2 style="color:var(--success);font-size:1.2rem;">Order Placed Successfully!</h2>
        <p class="order-id">#ORD-<%= String.format("%05d", order.getOrderId()) %></p>
        <span class="status-badge">✔ Payment Confirmed</span>
        <p style="color:var(--muted);font-size:.9rem;">
            Your order has been received. You'll receive updates as your order progresses.
        </p>

        <div class="info-grid">
            <div class="info-item">
                <div class="lbl">Payment Method</div>
                <div class="val"><%= order.getPaymentMethod() %></div>
            </div>
            <div class="info-item">
                <div class="lbl">Payment ID</div>
                <div class="val" style="font-size:.8rem;word-break:break-all;">
                    <%= order.getRazorpayPaymentId() != null ? order.getRazorpayPaymentId() : "COD" %>
                </div>
            </div>
            <div class="info-item">
                <div class="lbl">Delivery To</div>
                <div class="val"><%= order.getDeliveryCity() %></div>
            </div>
            <div class="info-item">
                <div class="lbl">Phone</div>
                <div class="val"><%= order.getDeliveryPhone() %></div>
            </div>
        </div>
    </div>

    <div class="card" style="text-align:left;">
        <h2 style="font-family:'Playfair Display',serif;color:var(--gold);margin-bottom:16px;">Items Ordered</h2>
        <table class="items-table">
            <thead>
                <tr><th>Item</th><th>Qty</th><th style="text-align:right;">Price</th><th style="text-align:right;">Subtotal</th></tr>
            </thead>
            <tbody>
                <% for (OrderItem item : order.getItems()) { %>
                <tr>
                    <td><%= item.getProductName() %></td>
                    <td><%= item.getQuantity() %></td>
                    <td style="text-align:right;">₹<%= item.getUnitPrice().toPlainString() %></td>
                    <td class="subtotal">₹<%= item.getSubtotal().toPlainString() %></td>
                </tr>
                <% } %>
                <tr class="total-row">
                    <td colspan="3">Items Subtotal</td>
                    <td style="text-align:right;">₹<%= order.getTotalAmount().toPlainString() %></td>
                </tr>
                <% if (order.getDeliveryCharge().compareTo(java.math.BigDecimal.ZERO) > 0) { %>
                <tr>
                    <td colspan="3" style="color:var(--muted);">Delivery Charge
                        <span style="font-size:.78rem;">(≈ <%= order.getDistanceKm() %> km)</span>
                    </td>
                    <td style="text-align:right;color:var(--gold);">₹<%= order.getDeliveryCharge().toPlainString() %></td>
                </tr>
                <% } else { %>
                <tr>
                    <td colspan="3" style="color:var(--muted);">Delivery Charge</td>
                    <td style="text-align:right;color:var(--success);font-weight:600;">FREE</td>
                </tr>
                <% } %>
                <tr style="border-top:2px solid var(--teal);">
                    <td colspan="3" style="font-weight:700;padding-top:12px;">Grand Total</td>
                    <td style="color:var(--gold);font-weight:700;font-size:1.05rem;padding-top:12px;text-align:right;">₹<%= order.getGrandTotal().toPlainString() %></td>
                </tr>
            </tbody>
        </table>
    </div>
<a href="<%= request.getContextPath() %>/invoiceGenerator.jsp?orderId=<%= order.getOrderId() %>">
    🖨 Download Invoice
</a>
    <div class="actions">
        <a href="<%= request.getContextPath() %>/orderManagement?action=viewOrder&orderId=<%= order.getOrderId() %>" class="btn btn-primary">Track Order</a>
        <a href="<%= request.getContextPath() %>/myOrders.jsp" class="btn btn-outline">My Orders</a>
        <a href="<%= request.getContextPath() %>/customerDashboard.jsp" class="btn btn-outline">Continue Shopping</a>
    </div>
</div>
</body>
</html>
