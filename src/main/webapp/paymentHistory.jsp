<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.dao.BillDAO, com.sibs.dao.PaymentDAO, com.sibs.model.Bill, com.sibs.model.Payment, java.util.List, java.text.SimpleDateFormat, java.sql.*, com.sibs.dao.DBConnection" %>
<%
    Integer customerId = (Integer) session.getAttribute("customerId");
    if (customerId == null) { response.sendRedirect("login.jsp?msg=session_expired"); return; }

    List<Payment> payments = new PaymentDAO().getPaymentsByCustomer(customerId);

    // Stats
    java.math.BigDecimal totalSpent = java.math.BigDecimal.ZERO;
    int successCount = 0, failedCount = 0, pendingCount = 0;
    for (Payment p : payments) {
        if ("SUCCESS".equals(p.getStatus()))       { totalSpent = totalSpent.add(p.getAmount()); successCount++; }
        else if ("FAILED".equals(p.getStatus()))   failedCount++;
        else if ("PENDING".equals(p.getStatus()))  pendingCount++;
    }

    // Load COD pending bills so customer can switch to online payment
    java.util.Map<Integer, java.math.BigDecimal> codPendingBills = new java.util.LinkedHashMap<>();
    try (Connection rc = DBConnection.getConnection();
         PreparedStatement rp = rc.prepareStatement(
             "SELECT b.bill_id, b.total_amount, COALESCE(b.delivery_charge,0) AS delivery_charge " +
             "FROM bills b " +
             "WHERE b.customer_id = ? " +
             "AND b.payment_method = 'COD' " +
             "AND (b.payment_status IS NULL OR b.payment_status = 'PENDING') " +
             "AND b.order_status NOT IN ('DELIVERED','CANCELLED') " +
             "ORDER BY b.bill_date DESC")) {
        rp.setInt(1, customerId);
        ResultSet rrs = rp.executeQuery();
        while (rrs.next()) {
            java.math.BigDecimal items = rrs.getBigDecimal("total_amount");
            java.math.BigDecimal dc    = rrs.getBigDecimal("delivery_charge");
            codPendingBills.put(rrs.getInt("bill_id"), items.add(dc));
        }
    } catch (Exception ignored) {}

    // Load attempt counts per bill for failed payments
    java.util.Map<Integer, Integer> billAttemptMap = new java.util.HashMap<>();
    try (Connection rc = DBConnection.getConnection();
         PreparedStatement rp = rc.prepareStatement(
             "SELECT bill_id, COALESCE(payment_attempts,0) FROM bills WHERE customer_id=?")) {
        rp.setInt(1, customerId);
        ResultSet rrs = rp.executeQuery();
        while (rrs.next()) billAttemptMap.put(rrs.getInt(1), rrs.getInt(2));
    } catch (Exception ignored) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Payment History — SIBS</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{
    --teal:#0a7e74;--gold:#f0c040;--bg:#f4f6f5;--surface:#ffffff;
    --border:#dde8e6;--text:#1a2e2c;--muted:#6b8f8b;
    --success:#27a96c;--danger:#e05050;--warning:#e6a817;--info:#185fa5;
}
*{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--bg);color:var(--text);font-family:'DM Sans',sans-serif;}
header{background:var(--teal);padding:14px 32px;display:flex;align-items:center;justify-content:space-between;border-bottom:3px solid var(--gold);}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.4rem;}
header a{color:rgba(255,255,255,0.85);font-size:.85rem;text-decoration:none;}
header a:hover{color:#fff;}
.container{max-width:900px;margin:28px auto;padding:0 20px;}
.section-title{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.2rem;margin-bottom:16px;}

/* Stats */
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:24px;}
@media(max-width:600px){.stats{grid-template-columns:1fr 1fr;}}
.stat-card{background:var(--surface);border:1px solid var(--border);border-radius:10px;padding:16px;text-align:center;box-shadow:0 2px 6px rgba(10,126,116,0.06);}
.stat-val{font-size:1.5rem;font-weight:700;}
.stat-lbl{font-size:.72rem;color:var(--muted);text-transform:uppercase;margin-top:4px;}

/* Payment cards */
.pay-card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:18px;margin-bottom:12px;display:flex;gap:16px;align-items:flex-start;box-shadow:0 1px 4px rgba(10,126,116,0.05);}
.pay-card.failed-card{border-color:#f1aeb5;border-width:1.5px;background:#fff8f8;}
.pay-card.cod-pending-card{border-color:#ffeaa7;border-width:1.5px;background:#fffdf0;}
.pay-icon{font-size:1.8rem;flex-shrink:0;margin-top:2px;}
.pay-body{flex:1;}
.pay-header{display:flex;justify-content:space-between;align-items:flex-start;flex-wrap:wrap;gap:8px;margin-bottom:8px;}
.pay-order{font-weight:700;font-size:.95rem;color:var(--text);}
.pay-amount{font-size:1.1rem;font-weight:700;}
.amount-success{color:var(--success);}
.amount-failed{color:var(--danger);}
.amount-pending{color:var(--warning);}
.amount-refunded{color:var(--info);}
.pay-meta{display:flex;gap:16px;flex-wrap:wrap;font-size:.82rem;color:var(--muted);margin-bottom:6px;}
.pay-txn{font-size:.75rem;color:var(--muted);word-break:break-all;font-family:monospace;background:#f4f6f5;padding:4px 8px;border-radius:4px;display:inline-block;margin-top:4px;}

/* Badges */
.badge{display:inline-block;padding:3px 10px;border-radius:20px;font-size:.74rem;font-weight:600;}
.badge-success{background:#d4edda;color:#155724;border:1px solid #b8dfc5;}
.badge-danger {background:#f8d7da;color:#721c24;border:1px solid #f1aeb5;}
.badge-warning{background:#fff3cd;color:#856404;border:1px solid #ffeaa7;}
.badge-info   {background:#d1ecf1;color:#0c5460;border:1px solid #b8daff;}

/* Method icons */
.method-icon{display:inline-block;width:34px;height:34px;border-radius:8px;text-align:center;line-height:34px;font-size:1rem;flex-shrink:0;}
.m-upi      {background:#fff3cd;border:1px solid var(--gold);}
.m-card     {background:#d1ecf1;border:1px solid #b8daff;}
.m-netbanking{background:#e8eaf6;border:1px solid #9fa8da;}
.m-cod      {background:#d4edda;border:1px solid #b8dfc5;}
.m-wallet   {background:#f3e5f5;border:1px solid #ce93d8;}

/* ── FAILED CARD ── */
.failed-banner{
    display:flex;align-items:flex-start;gap:10px;
    background:#fdf2f2;border:1px solid #f1aeb5;
    border-radius:8px;padding:12px 14px;margin-bottom:12px;
}
.failed-banner-icon{font-size:1.4rem;flex-shrink:0;}
.failed-banner-text{flex:1;}
.failed-banner-title{font-weight:700;font-size:.88rem;color:var(--danger);}
.failed-banner-sub{font-size:.78rem;color:#a33;margin-top:2px;}

/* ── Card payment field display ── */
.card-detail-box{
    background:#f9fbfa;border:1px solid var(--border);
    border-radius:10px;padding:14px 16px;margin-bottom:12px;
}
.card-detail-title{font-size:.74rem;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.05em;margin-bottom:10px;}
.card-visual{
    background:linear-gradient(135deg,#1a2e2c 0%,#0a7e74 100%);
    border-radius:10px;padding:16px;color:#fff;position:relative;overflow:hidden;margin-bottom:10px;
}
.card-visual::before{
    content:'';position:absolute;top:-30px;right:-30px;width:120px;height:120px;
    border-radius:50%;background:rgba(255,255,255,0.06);
}
.card-visual::after{
    content:'';position:absolute;bottom:-40px;left:20px;width:160px;height:100px;
    border-radius:50%;background:rgba(255,255,255,0.04);
}
.card-chip{width:34px;height:26px;background:linear-gradient(135deg,#e8c84a,#c8a820);border-radius:5px;margin-bottom:12px;position:relative;z-index:1;}
.card-number-row{font-size:.95rem;font-family:monospace;letter-spacing:.18em;color:rgba(255,255,255,0.9);margin-bottom:10px;position:relative;z-index:1;}
.card-bottom-row{display:flex;justify-content:space-between;align-items:flex-end;position:relative;z-index:1;}
.card-label-sm{font-size:.6rem;text-transform:uppercase;color:rgba(255,255,255,0.6);margin-bottom:2px;}
.card-value-sm{font-size:.82rem;font-weight:600;color:#fff;}
.card-network{font-size:1.2rem;font-weight:900;font-style:italic;color:rgba(255,255,255,0.85);}

/* Attempts counter */
.attempts-bar{margin-bottom:12px;}
.attempts-label{font-size:.74rem;color:var(--muted);margin-bottom:6px;display:flex;justify-content:space-between;}
.attempts-dots{display:flex;gap:6px;}
.attempt-dot{width:24px;height:8px;border-radius:4px;background:var(--border);}
.attempt-dot.used{background:var(--danger);}
.attempt-dot.left{background:#d4edda;border:1px solid #b8dfc5;}

.btn-retry-big{
    display:inline-flex;align-items:center;gap:7px;
    padding:10px 22px;background:var(--teal);color:#fff;
    border:none;border-radius:8px;font-size:.88rem;font-weight:700;
    cursor:pointer;text-decoration:none;margin-top:4px;
    box-shadow:0 2px 8px rgba(10,126,116,0.25);transition:background .2s;
}
.btn-retry-big:hover{background:#085c55;}
.btn-retry-big:disabled{background:#aaa;cursor:not-allowed;box-shadow:none;}
.btn-retry-outline{
    display:inline-flex;align-items:center;gap:6px;
    padding:8px 16px;background:transparent;color:var(--teal);
    border:1.5px solid var(--teal);border-radius:8px;font-size:.82rem;font-weight:600;
    cursor:pointer;text-decoration:none;transition:.2s;
}
.btn-retry-outline:hover{background:var(--teal);color:#fff;}
.max-attempts-note{
    display:inline-flex;align-items:center;gap:6px;
    padding:9px 16px;background:#f8d7da;color:#721c24;
    border:1px solid #f1aeb5;border-radius:8px;font-size:.82rem;font-weight:600;margin-top:4px;
}

/* ── COD PAY ONLINE banner ── */
.cod-switch-banner{background:#fffbe6;border:1.5px solid var(--gold);border-radius:10px;padding:14px 16px;margin-top:12px;}
.cod-switch-title{font-weight:700;font-size:.9rem;color:#856404;margin-bottom:4px;}
.cod-switch-sub{font-size:.78rem;color:#a07800;margin-bottom:10px;}
.cod-switch-total{font-size:1rem;font-weight:700;color:#6b4d00;margin-bottom:10px;}
.btn-pay-online{
    display:inline-flex;align-items:center;gap:7px;
    padding:10px 22px;background:#185fa5;color:#fff;
    border:none;border-radius:8px;font-size:.88rem;font-weight:700;
    cursor:pointer;box-shadow:0 2px 8px rgba(24,95,165,0.25);transition:background .2s;
}
.btn-pay-online:hover{background:#0c447c;}
.rzp-secure-note{font-size:.72rem;color:var(--muted);margin-top:6px;display:flex;align-items:center;gap:4px;}

/* Filter */
.filter-bar{display:flex;gap:10px;margin-bottom:16px;flex-wrap:wrap;}
.filter-btn{padding:7px 16px;border-radius:20px;border:1px solid var(--border);background:var(--surface);color:var(--muted);font-size:.82rem;cursor:pointer;transition:.2s;}
.filter-btn.active,.filter-btn:hover{border-color:var(--teal);color:var(--teal);background:#e8f5f3;}
.filter-btn.danger-filter.active,.filter-btn.danger-filter:hover{border-color:var(--danger);color:var(--danger);background:#fff0f0;}

.empty-state{text-align:center;padding:60px 20px;color:var(--muted);}
.empty-state .icon{font-size:3rem;margin-bottom:12px;}

/* Razorpay modal */
.rzp-overlay{display:none;position:fixed;inset:0;background:rgba(0,0,0,0.55);z-index:999;align-items:center;justify-content:center;}
.rzp-overlay.open{display:flex;}
.rzp-modal{background:#fff;border-radius:16px;padding:28px;width:340px;border:1px solid var(--border);box-shadow:0 20px 60px rgba(0,0,0,0.2);}
.rzp-modal-title{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.1rem;margin-bottom:4px;}
.rzp-modal-sub{font-size:.78rem;color:var(--muted);margin-bottom:16px;}
.rzp-amount-display{font-size:1.6rem;font-weight:700;color:var(--text);margin-bottom:4px;}
.rzp-tabs{display:flex;gap:8px;margin-bottom:14px;}
.rzp-tab{flex:1;padding:8px;text-align:center;font-size:.8rem;font-weight:600;border-radius:8px;border:1px solid var(--border);cursor:pointer;color:var(--muted);background:transparent;}
.rzp-tab.active{border-color:#185fa5;color:#185fa5;background:#e6f1fb;}
.rzp-input{width:100%;box-sizing:border-box;margin-bottom:10px;padding:10px 12px;border-radius:8px;border:1px solid var(--border);font-size:.86rem;background:#f9fbfa;color:var(--text);}
.rzp-pay-btn{width:100%;padding:11px;border-radius:8px;background:#185fa5;color:#fff;font-size:.92rem;font-weight:700;border:none;cursor:pointer;margin-top:4px;transition:background .2s;}
.rzp-pay-btn:hover{background:#0c447c;}
.rzp-close{float:right;background:none;border:none;font-size:1.2rem;cursor:pointer;color:var(--muted);line-height:1;}
.rzp-success{text-align:center;padding:1rem 0;}
.rzp-success-icon{width:56px;height:56px;border-radius:50%;background:#d4edda;display:flex;align-items:center;justify-content:center;margin:0 auto 12px;font-size:1.6rem;}
</style>
</head>
<body>
<header>
    <h1>Payment History</h1>
    <a href="<%= request.getContextPath() %>/myOrders.jsp">← My Orders</a>
</header>

<div class="container">

    <!-- Stats summary -->
    <div class="stats">
        <div class="stat-card">
            <div class="stat-val" style="color:var(--gold);">₹<%= totalSpent.toPlainString() %></div>
            <div class="stat-lbl">Total Spent</div>
        </div>
        <div class="stat-card">
            <div class="stat-val" style="color:var(--success);"><%= successCount %></div>
            <div class="stat-lbl">Successful</div>
        </div>
        <div class="stat-card">
            <div class="stat-val" style="color:var(--warning);"><%= pendingCount %></div>
            <div class="stat-lbl">Pending (COD)</div>
        </div>
        <div class="stat-card" style="<%= failedCount > 0 ? "border-color:#f1aeb5;background:#fff8f8;" : "" %>">
            <div class="stat-val" style="color:var(--danger);"><%= failedCount %></div>
            <div class="stat-lbl">Failed</div>
            <% if (failedCount > 0) { %>
            <div style="font-size:.68rem;color:var(--danger);margin-top:3px;">⚠ Action needed</div>
            <% } %>
        </div>
    </div>

    <h2 class="section-title">All Transactions (<%= payments.size() %>)</h2>

    <% if (payments.isEmpty()) { %>
    <div class="empty-state">
        <div class="icon">💳</div>
        <p>No payment records found.</p>
        <a href="<%= request.getContextPath() %>/customerDashboard.jsp?tab=products"
           style="display:inline-block;margin-top:14px;padding:10px 24px;background:var(--teal);color:#fff;border-radius:8px;text-decoration:none;font-weight:600;">Shop Now</a>
    </div>
    <% } else { %>

    <!-- Filter buttons -->
    <div class="filter-bar">
        <button class="filter-btn active" onclick="filterPayments('ALL',this)">All (<%= payments.size() %>)</button>
        <button class="filter-btn" onclick="filterPayments('SUCCESS',this)">Paid (<%= successCount %>)</button>
        <button class="filter-btn" onclick="filterPayments('PENDING',this)">Pending (<%= pendingCount %>)</button>
        <button class="filter-btn danger-filter" onclick="filterPayments('FAILED',this)">
            Failed (<%= failedCount %>)<%= failedCount > 0 ? " ⚠" : "" %>
        </button>
    </div>

    <div id="paymentList">
    <% for (Payment p : payments) {

        String methodIcon = "💳";
        String methodCss  = "m-card";
        if ("UPI".equals(p.getPaymentMethod()))             { methodIcon = "📱"; methodCss = "m-upi"; }
        else if ("NETBANKING".equals(p.getPaymentMethod())) { methodIcon = "🏦"; methodCss = "m-netbanking"; }
        else if ("COD".equals(p.getPaymentMethod()))        { methodIcon = "💵"; methodCss = "m-cod"; }
        else if ("WALLET".equals(p.getPaymentMethod()))     { methodIcon = "👛"; methodCss = "m-wallet"; }

        String amtClass = "amount-" + p.getStatus().toLowerCase();

        String badgeCls;
        if      ("SUCCESS".equals(p.getStatus()))  badgeCls = "badge-success";
        else if ("FAILED".equals(p.getStatus()))   badgeCls = "badge-danger";
        else if ("PENDING".equals(p.getStatus()))  badgeCls = "badge-warning";
        else if ("REFUNDED".equals(p.getStatus())) badgeCls = "badge-info";
        else                                        badgeCls = "badge-warning";

        String amountStr = (p.getAmount() != null) ? p.getAmount().toPlainString() : "0.00";

        boolean isFailed  = "FAILED".equals(p.getStatus());
        boolean isCODPend = "PENDING".equals(p.getStatus()) && "COD".equals(p.getPaymentMethod());

        java.math.BigDecimal codGrandTotal = isCODPend ? codPendingBills.get(p.getOrderId()) : null;
        if (codGrandTotal == null && isCODPend) codGrandTotal = p.getAmount();

        // For failed: attempt count
        int usedAttempts = isFailed ? billAttemptMap.getOrDefault(p.getOrderId(), 1) : 0;
        int maxAttempts  = 3;
        int leftAttempts = Math.max(maxAttempts - usedAttempts, 0);
        boolean canRetry = isFailed && p.getOrderId() > 0 && leftAttempts > 0;
    %>

    <%-- ══════════════════════════════════════════
         FAILED PAYMENT — rich card with card fields + retry
         ══════════════════════════════════════════ --%>
    <% if (isFailed) { %>
    <div class="pay-card failed-card" data-status="FAILED">
        <div class="method-icon m-card" style="background:#f8d7da;border-color:#f1aeb5;">❌</div>
        <div class="pay-body">

            <div class="pay-header">
                <div>
                    <div class="pay-order">
                        <% if (p.getOrderId() > 0) { %>
                        <a href="<%= request.getContextPath() %>/billing?action=view&billId=<%= p.getOrderId() %>"
                           style="color:var(--danger);">#BILL-<%= p.getOrderId() %></a>
                        <% } else { %>
                        <span style="color:var(--muted);">Failed Attempt</span>
                        <% } %>
                    </div>
                    <div style="font-size:.74rem;color:var(--muted);margin-top:2px;">
                        <%= p.getPaymentDate() != null ? p.getPaymentDate().toString() : "—" %>
                    </div>
                </div>
                <div style="text-align:right;">
                    <div class="pay-amount amount-failed">₹<%= amountStr %></div>
                    <span class="badge badge-danger" style="margin-top:4px;display:inline-block;">FAILED</span>
                </div>
            </div>

            <!-- Failed reason banner -->
            <div class="failed-banner">
                <div class="failed-banner-icon">⚠️</div>
                <div class="failed-banner-text">
                    <div class="failed-banner-title">Payment could not be processed</div>
                    <div class="failed-banner-sub">
                        <% if (p.getFailureReason() != null && !p.getFailureReason().isEmpty()) { %>
                            <%= p.getFailureReason() %>
                        <% } else { %>
                            The transaction was declined. Your order is still saved — you can retry below.
                        <% } %>
                    </div>
                </div>
            </div>

            <!-- Card visual display -->
            <div class="card-detail-box">
                <div class="card-detail-title">💳 Payment Details</div>
                <div class="card-visual">
                    <div class="card-chip"></div>
                    <div class="card-number-row">•••• •••• •••• ••••</div>
                    <div class="card-bottom-row">
                        <div>
                            <div class="card-label-sm">Method</div>
                            <div class="card-value-sm"><%= p.getPaymentMethod() != null ? p.getPaymentMethod() : "Card" %></div>
                        </div>
                        <div>
                            <div class="card-label-sm">Amount</div>
                            <div class="card-value-sm">₹<%= amountStr %></div>
                        </div>
                        <div>
                            <div class="card-label-sm">Status</div>
                            <div class="card-value-sm" style="color:#f9a8a8;">✗ Failed</div>
                        </div>
                        <div class="card-network">VISA</div>
                    </div>
                </div>

                <% if (p.getTransactionId() != null && !p.getTransactionId().startsWith("COD_PENDING")) { %>
                <div style="font-size:.78rem;color:var(--muted);">
                    Transaction Ref: <span class="pay-txn"><%= p.getTransactionId() %></span>
                </div>
                <% } %>

                <!-- Payment method detail row -->
                <div style="display:flex;gap:16px;flex-wrap:wrap;margin-top:10px;padding-top:10px;border-top:1px solid var(--border);">
                    <div>
                        <div style="font-size:.68rem;text-transform:uppercase;color:var(--muted);">Method</div>
                        <div style="font-size:.86rem;font-weight:600;"><%= p.getPaymentMethod() != null ? p.getPaymentMethod() : "Card" %></div>
                    </div>
                    <div>
                        <div style="font-size:.68rem;text-transform:uppercase;color:var(--muted);">Amount</div>
                        <div style="font-size:.86rem;font-weight:600;color:var(--danger);">₹<%= amountStr %></div>
                    </div>
                    <div>
                        <div style="font-size:.68rem;text-transform:uppercase;color:var(--muted);">Date</div>
                        <div style="font-size:.86rem;font-weight:600;"><%= p.getPaymentDate() != null ? p.getPaymentDate().toString().substring(0,10) : "—" %></div>
                    </div>
                </div>
            </div>

            <!-- Attempt counter -->
            <% if (p.getOrderId() > 0) { %>
            <div class="attempts-bar">
                <div class="attempts-label">
                    <span>Retry attempts</span>
                    <span style="color:<%= leftAttempts == 0 ? "var(--danger)" : "var(--teal)" %>;">
                        <%= usedAttempts %> used · <%= leftAttempts %> left of <%= maxAttempts %>
                    </span>
                </div>
                <div class="attempts-dots">
                    <% for (int i = 0; i < maxAttempts; i++) {
                        if (i < usedAttempts) { %><div class="attempt-dot used"></div>
                        <% } else { %><div class="attempt-dot left"></div>
                        <% } %>
                    <% } %>
                </div>
            </div>

            <!-- Retry / max reached -->
            <div style="display:flex;align-items:center;gap:10px;flex-wrap:wrap;">
                <% if (canRetry) { %>
                <a href="<%= request.getContextPath() %>/razorpay?action=retrySetup&billId=<%= p.getOrderId() %>"
                   class="btn-retry-big">🔄 Retry Payment</a>
                <a href="<%= request.getContextPath() %>/billing?action=view&billId=<%= p.getOrderId() %>"
                   class="btn-retry-outline">📄 View Order</a>
                <% } else { %>
                <span class="max-attempts-note">🚫 Max retry attempts reached</span>
                <a href="<%= request.getContextPath() %>/billing?action=view&billId=<%= p.getOrderId() %>"
                   class="btn-retry-outline">📄 View Order</a>
                <% } %>
            </div>
            <div style="font-size:.74rem;color:var(--muted);margin-top:8px;">
                <% if (canRetry) { %>
                Your order items are still saved — retry to complete the purchase.
                <% } else { %>
                Please contact support to resolve this order.
                <% } %>
            </div>
            <% } %>
        </div>
    </div>

    <%-- ══════════════════════════════════════════
         COD PENDING — option to switch to online
         ══════════════════════════════════════════ --%>
    <% } else if (isCODPend) { %>
    <div class="pay-card cod-pending-card" data-status="PENDING">
        <div class="method-icon <%= methodCss %>"><%= methodIcon %></div>
        <div class="pay-body">
            <div class="pay-header">
                <div>
                    <div class="pay-order">
                        <% if (p.getOrderId() > 0) { %>
                        <a href="<%= request.getContextPath() %>/billing?action=view&billId=<%= p.getOrderId() %>"
                           style="color:var(--teal);">#BILL-<%= p.getOrderId() %></a>
                        <% } %>
                    </div>
                    <div style="font-size:.74rem;color:var(--muted);margin-top:2px;">
                        <%= p.getPaymentDate() != null ? p.getPaymentDate().toString() : "—" %>
                    </div>
                </div>
                <div style="text-align:right;">
                    <div class="pay-amount amount-pending">₹<%= amountStr %></div>
                    <span class="badge badge-warning" style="margin-top:4px;display:inline-block;">COD PENDING</span>
                </div>
            </div>

            <div class="pay-meta">
                <span>Method: <strong style="color:var(--text);">Cash on Delivery</strong></span>
            </div>

            <!-- COD switch to online banner -->
            <div class="cod-switch-banner">
                <div class="cod-switch-title">💡 Want to pay online instead?</div>
                <div class="cod-switch-sub">Skip cash — pay now via UPI, card, or wallet before delivery</div>
                <div class="cod-switch-total">
                    Grand Total: ₹<%= codGrandTotal != null ? codGrandTotal.toPlainString() : amountStr %>
                </div>
                <button class="btn-pay-online"
                    onclick="openRzpModal(<%= p.getOrderId() %>, '<%= codGrandTotal != null ? codGrandTotal.toPlainString() : amountStr %>')">
                    💳 Pay Online Now
                </button>
                <div class="rzp-secure-note">🔒 Secured by Razorpay · 256-bit encryption</div>
            </div>
        </div>
    </div>

    <%-- ══════════════════════════════════════════
         NORMAL card (success / refunded etc.)
         ══════════════════════════════════════════ --%>
    <% } else { %>
    <div class="pay-card" data-status="<%= p.getStatus() %>">
        <div class="method-icon <%= methodCss %>"><%= methodIcon %></div>
        <div class="pay-body">
            <div class="pay-header">
                <div>
                    <div class="pay-order">
                        <% if (p.getOrderId() > 0) { %>
                        <a href="<%= request.getContextPath() %>/billing?action=view&billId=<%= p.getOrderId() %>"
                           style="color:var(--teal);">#BILL-<%= p.getOrderId() %></a>
                        <% } else { %><span style="color:var(--muted);">Failed Attempt</span><% } %>
                    </div>
                    <div style="font-size:.78rem;color:var(--muted);margin-top:2px;">
                        <%= p.getPaymentDate() != null ? p.getPaymentDate().toString() : "—" %>
                    </div>
                </div>
                <div style="text-align:right;">
                    <div class="pay-amount <%= amtClass %>">₹<%= amountStr %></div>
                    <span class="badge <%= badgeCls %>" style="margin-top:4px;display:inline-block;"><%= p.getStatus() %></span>
                </div>
            </div>

            <div class="pay-meta">
                <span>Method: <strong style="color:var(--text);"><%= p.getPaymentMethod() %></strong></span>
                <% if (p.getTransactionId() != null && !p.getTransactionId().startsWith("COD_PENDING")) { %>
                <span>Txn: <span class="pay-txn"><%= p.getTransactionId() %></span></span>
                <% } %>
            </div>

            <% if ("REFUNDED".equals(p.getStatus())) { %>
            <div style="font-size:.8rem;color:var(--info);margin-top:4px;">
                ↩ Refund processed — will reflect in 5–7 business days
            </div>
            <% } %>
        </div>
    </div>
    <% } %>

    <% } /* end for */ %>
    </div>
    <% } /* end if payments not empty */ %>
</div>

<!-- ══════════════════════════════════════════
     Razorpay Modal for COD → Online payment
     ══════════════════════════════════════════ -->
<div class="rzp-overlay" id="rzpOverlay">
    <div class="rzp-modal">
        <div id="rzpFormState">
            <div style="display:flex;justify-content:space-between;align-items:flex-start;margin-bottom:4px;">
                <div class="rzp-modal-title">Pay Online</div>
                <button class="rzp-close" onclick="closeRzpModal()">✕</button>
            </div>
            <div class="rzp-modal-sub" id="rzpOrderLabel">Order #BILL-</div>
            <div class="rzp-amount-display" id="rzpAmountDisplay">₹0</div>
            <div style="font-size:.74rem;color:var(--muted);margin-bottom:14px;">Total payable (items + delivery)</div>

            <div class="rzp-tabs">
                <button class="rzp-tab active" onclick="setRzpTab(this,'upi')">UPI</button>
                <button class="rzp-tab" onclick="setRzpTab(this,'card')">Card</button>
                <button class="rzp-tab" onclick="setRzpTab(this,'wallet')">Wallet</button>
            </div>

            <div id="rzp-tab-upi">
                <input class="rzp-input" type="text" placeholder="UPI ID (e.g. name@upi)" id="upiId" />
            </div>
            <div id="rzp-tab-card" style="display:none;">
                <input class="rzp-input" type="text" placeholder="Card number" maxlength="19"
                    oninput="this.value=this.value.replace(/[^0-9]/g,'').replace(/(.{4})/g,'$1 ').trim()" />
                <div style="display:flex;gap:8px;">
                    <input class="rzp-input" type="text" placeholder="MM / YY" style="flex:1;" maxlength="7"
                        oninput="formatExpiry(this)" />
                    <input class="rzp-input" type="password" placeholder="CVV" style="flex:1;" maxlength="4" />
                </div>
                <input class="rzp-input" type="text" placeholder="Name on card" />
            </div>
            <div id="rzp-tab-wallet" style="display:none;">
                <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:12px;">
                    <button style="padding:10px;border-radius:8px;border:1px solid var(--border);background:var(--bg);cursor:pointer;font-size:.84rem;font-weight:600;">PhonePe</button>
                    <button style="padding:10px;border-radius:8px;border:1px solid var(--border);background:var(--bg);cursor:pointer;font-size:.84rem;font-weight:600;">Paytm</button>
                    <button style="padding:10px;border-radius:8px;border:1px solid var(--border);background:var(--bg);cursor:pointer;font-size:.84rem;font-weight:600;">Amazon Pay</button>
                    <button style="padding:10px;border-radius:8px;border:1px solid var(--border);background:var(--bg);cursor:pointer;font-size:.84rem;font-weight:600;">Mobikwik</button>
                </div>
            </div>

            <button class="rzp-pay-btn" id="rzpPayBtn" onclick="launchRazorpay()">Pay Now</button>
            <div style="text-align:center;font-size:.72rem;color:var(--muted);margin-top:10px;">🔒 Secured by Razorpay</div>
        </div>

        <div id="rzpSuccessState" style="display:none;">
            <div class="rzp-success">
                <div class="rzp-success-icon">✅</div>
                <div style="font-size:1.1rem;font-weight:700;color:var(--text);margin-bottom:6px;">Payment Successful!</div>
                <div style="font-size:.84rem;color:var(--muted);margin-bottom:16px;" id="rzpSuccessSub">Your order is now paid.</div>
                <button onclick="window.location.reload()" style="padding:10px 24px;background:var(--teal);color:#fff;border:none;border-radius:8px;font-weight:700;cursor:pointer;font-size:.9rem;">Done</button>
            </div>
        </div>
    </div>
</div>

<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
<script>
var _rzpBillId = 0, _rzpAmount = '0';

function openRzpModal(billId, amount) {
    _rzpBillId = billId;
    _rzpAmount = amount;
    document.getElementById('rzpFormState').style.display    = '';
    document.getElementById('rzpSuccessState').style.display = 'none';
    document.getElementById('rzpOrderLabel').textContent     = 'Order #BILL-' + billId;
    document.getElementById('rzpAmountDisplay').textContent  = '₹' + amount;
    document.getElementById('rzpPayBtn').textContent         = 'Pay ₹' + amount + ' Now';
    document.getElementById('rzpOverlay').classList.add('open');
}

function closeRzpModal() {
    document.getElementById('rzpOverlay').classList.remove('open');
}

function setRzpTab(btn, tab) {
    document.querySelectorAll('.rzp-tab').forEach(function(t){ t.classList.remove('active'); });
    btn.classList.add('active');
    ['upi','card','wallet'].forEach(function(t){
        document.getElementById('rzp-tab-' + t).style.display = (t === tab) ? '' : 'none';
    });
}

function formatExpiry(input) {
    var v = input.value.replace(/\D/g,'');
    if (v.length >= 2) v = v.substring(0,2) + ' / ' + v.substring(2,4);
    input.value = v;
}

function launchRazorpay() {
    var btn = document.getElementById('rzpPayBtn');
    btn.textContent = 'Processing…';
    btn.disabled = true;

    fetch('<%= request.getContextPath() %>/razorpay?action=codOnlinePay', {
        method: 'POST',
        headers: {'Content-Type':'application/x-www-form-urlencoded'},
        body: 'action=codOnlinePay&billId=' + _rzpBillId
    })
    .then(function(r){ return r.json(); })
    .then(function(data) {
        if (data.error) {
            alert('Error: ' + data.error);
            btn.textContent = 'Pay ₹' + _rzpAmount + ' Now';
            btn.disabled = false;
            return;
        }
        var options = {
            key:         data.key_id,
            amount:      data.amount,
            currency:    data.currency,
            order_id:    data.rzp_order_id,
            name:        'SIBS',
            description: 'COD → Online Payment for #BILL-' + _rzpBillId,
            handler: function(response) {
                var form = new URLSearchParams();
                form.append('action',                'verify');
                form.append('razorpay_payment_id',   response.razorpay_payment_id);
                form.append('razorpay_order_id',     response.razorpay_order_id);
                form.append('razorpay_signature',    response.razorpay_signature);
                form.append('payment_method',        'ONLINE');
                form.append('cod_bill_id',           _rzpBillId);
                fetch('<%= request.getContextPath() %>/razorpay', {
                    method:'POST', body: form
                }).then(function() {
                    document.getElementById('rzpFormState').style.display    = 'none';
                    document.getElementById('rzpSuccessState').style.display = '';
                    document.getElementById('rzpSuccessSub').textContent     =
                        '₹' + _rzpAmount + ' paid for #BILL-' + _rzpBillId;
                });
            },
            prefill: { name: '<%= session.getAttribute("fullName") != null ? session.getAttribute("fullName") : "" %>' },
            theme: { color: '#0a7e74' },
            modal: {
                ondismiss: function() {
                    btn.textContent = 'Pay ₹' + _rzpAmount + ' Now';
                    btn.disabled = false;
                }
            }
        };
        var rzp = new Razorpay(options);
        rzp.on('payment.failed', function(r) {
            alert('Payment failed: ' + r.error.description);
            btn.textContent = 'Pay ₹' + _rzpAmount + ' Now';
            btn.disabled = false;
        });
        rzp.open();
    })
    .catch(function() {
        alert('Could not reach payment server. Please try again.');
        btn.textContent = 'Pay ₹' + _rzpAmount + ' Now';
        btn.disabled = false;
    });
}

document.getElementById('rzpOverlay').addEventListener('click', function(e) {
    if (e.target === this) closeRzpModal();
});

function filterPayments(status, btn) {
    document.querySelectorAll('.filter-btn').forEach(function(b){ b.classList.remove('active'); });
    btn.classList.add('active');
    document.querySelectorAll('.pay-card').forEach(function(card) {
        card.style.display = (status === 'ALL' || card.dataset.status === status) ? '' : 'none';
    });
}
</script>
</body>
</html>
