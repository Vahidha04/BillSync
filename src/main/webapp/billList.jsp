<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.util.List" %>
<%@ page import="com.sibs.model.Bill" %>

<%-- ROLE CHECK: only staff/admin allowed --%>
<%
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equalsIgnoreCase("staff") && !role.equalsIgnoreCase("admin"))) {
        response.sendRedirect("login.jsp");
        return;
    }
%>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Billing Management</title>
    <link href="https://fonts.googleapis.com/css2?family=Syne:wght@400;600;700;800&family=DM+Sans:wght@300;400;500;600&display=swap" rel="stylesheet">
<style>
:root{--bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;--accent:#0a7e74;--accent-light:#e8f5f3;--text:#1a2e2c;--text-dim:#6b8f8b;--success:#27a96c;--warning:#e6a817;--danger:#e05050;--gold:#f0c040;--shadow:0 1px 3px rgba(10,126,116,0.06);--shadow-md:0 4px 12px rgba(10,126,116,0.10);}
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--bg);color:var(--text);font-family:'DM Sans',sans-serif;min-height:100vh;padding:2rem;}
.header{display:flex;align-items:center;justify-content:space-between;margin-bottom:2rem;}
.header h1{font-family:'Playfair Display',serif;font-size:1.8rem;font-weight:700;color:var(--text);}
.header p{font-size:.82rem;color:var(--text-dim);margin-top:3px;}
.header-right{display:flex;gap:.75rem;align-items:center;}
.back-btn,.create-btn{padding:.5rem 1.1rem;border-radius:8px;font-size:.82rem;text-decoration:none;box-shadow:var(--shadow);transition:all .2s;border:none;cursor:pointer;font-family:'DM Sans',sans-serif;}
.back-btn{background:var(--surface);border:1.5px solid var(--border);color:var(--text-dim);}.back-btn:hover{color:var(--accent);border-color:var(--accent);}
.create-btn{background:var(--accent);color:#fff;font-weight:600;}.create-btn:hover{background:#085c55;}
.toast{display:flex;align-items:center;gap:.6rem;background:#d4edda;border:1px solid #b8dfc5;color:#155724;padding:.75rem 1.2rem;border-radius:8px;font-size:.82rem;margin-bottom:1.5rem;animation:slideIn .3s ease;}
@keyframes slideIn{from{opacity:0;transform:translateY(-6px);}to{opacity:1;transform:translateY(0);}}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:1rem;margin-bottom:1.5rem;}
.stat-card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:1.2rem 1.4rem;box-shadow:var(--shadow);}
.stat-label{font-size:.7rem;color:var(--text-dim);text-transform:uppercase;letter-spacing:.08em;margin-bottom:.4rem;}
.stat-value{font-family:'Playfair Display',serif;font-size:1.9rem;font-weight:700;}
.c-blue{color:var(--accent);}.c-yellow{color:var(--warning);}.c-green{color:var(--success);}.c-dark{color:var(--text);}
.table-wrap{background:var(--surface);border:1px solid var(--border);border-radius:12px;box-shadow:var(--shadow-md);overflow:hidden;}
.table-title{padding:1rem 1.4rem;font-family:'Playfair Display',serif;font-weight:700;border-bottom:1px solid var(--border);color:var(--text);}
table{width:100%;border-collapse:collapse;}
thead{background:var(--accent-light);}
th{padding:.7rem 1rem;text-align:left;font-size:.68rem;letter-spacing:.1em;text-transform:uppercase;color:var(--accent);border-bottom:1px solid var(--border);font-weight:700;}
tbody tr{border-bottom:1px solid var(--border);transition:background .15s;}
tbody tr:last-child{border-bottom:none;}
tbody tr:hover{background:#f8fffe;}
td{padding:.85rem 1rem;font-size:.84rem;vertical-align:middle;color:var(--text);}
.bill-id{font-weight:700;color:var(--accent);}
.cust-name{font-weight:600;color:var(--text);}
.amount{font-weight:700;color:#085c55;}
.date-cell{color:var(--text-dim);font-size:.78rem;}
.view-btn{background:var(--accent-light);color:var(--accent);border:1px solid #b2d8d4;padding:.3rem .85rem;border-radius:6px;font-size:.76rem;font-weight:600;cursor:pointer;transition:all .2s;}
.view-btn:hover{background:var(--accent);color:#fff;}
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(10,30,28,0.45);z-index:999;align-items:center;justify-content:center;}
.modal-overlay.open{display:flex;}
.modal{background:var(--surface);border-radius:14px;width:90%;max-width:680px;max-height:88vh;overflow-y:auto;box-shadow:0 24px 60px rgba(10,126,116,0.15);animation:popIn .22s ease;border:1px solid var(--border);}
@keyframes popIn{from{opacity:0;transform:scale(0.95);}to{opacity:1;transform:scale(1);}}
.modal-head{display:flex;align-items:center;justify-content:space-between;padding:1.2rem 1.5rem;border-bottom:1px solid var(--border);background:var(--accent-light);}
.modal-head-title{font-family:'Playfair Display',serif;font-weight:700;font-size:1rem;color:var(--text);}
.modal-close{background:none;border:none;font-size:1.5rem;line-height:1;cursor:pointer;color:var(--text-dim);}.modal-close:hover{color:var(--danger);}
.modal-body{padding:1.4rem 1.5rem;}
.cust-card{background:var(--accent-light);border:1px solid var(--border);border-radius:10px;padding:1rem 1.2rem;margin-bottom:1.2rem;}
.cust-card-title{font-size:.68rem;text-transform:uppercase;letter-spacing:.08em;color:var(--accent);font-weight:700;margin-bottom:.7rem;}
.cust-grid{display:grid;grid-template-columns:1fr 1fr;gap:.6rem 1.2rem;}
.cust-field label{font-size:.68rem;color:var(--text-dim);display:block;margin-bottom:.15rem;}
.cust-field span{font-size:.88rem;font-weight:600;color:var(--text);}
.section-title{font-size:.68rem;text-transform:uppercase;letter-spacing:.1em;color:var(--text-dim);font-weight:700;margin-bottom:.75rem;}
.bill-summary-row{display:flex;gap:1.2rem;margin-bottom:1.2rem;flex-wrap:wrap;}
.bs-item{background:var(--bg);border:1px solid var(--border);border-radius:8px;padding:.6rem 1rem;flex:1;min-width:100px;}
.bs-label{font-size:.67rem;color:var(--text-dim);text-transform:uppercase;margin-bottom:.2rem;}
.bs-val{font-weight:700;font-size:.95rem;color:var(--text);}
.prod-table{width:100%;border-collapse:collapse;font-size:.82rem;}
.prod-table th{background:var(--accent-light);padding:.55rem .8rem;text-align:left;font-size:.67rem;text-transform:uppercase;color:var(--accent);border:1px solid var(--border);letter-spacing:.06em;font-weight:700;}
.prod-table td{padding:.6rem .8rem;border:1px solid var(--border);color:var(--text);}
.prod-table td:last-child,.prod-table th:last-child{text-align:right;}
.modal-loading{text-align:center;padding:2rem;color:var(--text-dim);}
.spinner{display:inline-block;width:28px;height:28px;border:3px solid var(--border);border-top-color:var(--accent);border-radius:50%;animation:spin .7s linear infinite;margin-bottom:.5rem;}
@keyframes spin{to{transform:rotate(360deg);}}
.empty{text-align:center;padding:4rem 2rem;color:var(--text-dim);}
.empty-icon{font-size:3rem;margin-bottom:1rem;}
.empty-text{font-family:'Playfair Display',serif;font-size:1.1rem;}
@media(max-width:900px){.stats{grid-template-columns:repeat(2,1fr);}body{padding:1rem;}.header{flex-direction:column;align-items:flex-start;gap:1rem;}.cust-grid{grid-template-columns:1fr;}}
</style>
</head>
<body>

<%
    List<Bill> bills = (List<Bill>) request.getAttribute("bills");
    String msg = request.getParameter("msg");
    int totalBills = (bills != null) ? bills.size() : 0;
    int pendingCount = 0, paidCount = 0;
    double totalRevenue = 0;
    if (bills != null) {
        for (Bill b : bills) {
            if ("PENDING".equalsIgnoreCase(b.getPaymentStatus()))  pendingCount++;
            if ("PAID".equalsIgnoreCase(b.getPaymentStatus()))     paidCount++;
            if (!"CANCELLED".equalsIgnoreCase(b.getOrderStatus())) totalRevenue += b.getTotalAmount();
        }
    }
%>

<!-- HEADER -->
<div class="header">
    <div>
        <h1>🧾 Billing Management</h1>
        <p>Staff &amp; Admin Panel &nbsp;·&nbsp; <%= totalBills %> records</p>
    </div>
    <div class="header-right">
        <a href="staffDashboard.jsp" class="back-btn">← Dashboard</a>
    </div>
</div>

<!-- TOAST -->
<% if ("updated".equals(msg) || "created".equals(msg)) { %>
    <div class="toast">✓ &nbsp;<%= "created".equals(msg) ? "Bill created successfully." : "Status updated successfully." %></div>
<% } %>

<!-- STATS -->
<div class="stats">
    <div class="stat-card"><div class="stat-label">Total Bills</div><div class="stat-value c-dark"><%= totalBills %></div></div>
    <div class="stat-card"><div class="stat-label">Pending Payment</div><div class="stat-value c-yellow"><%= pendingCount %></div></div>
    <div class="stat-card"><div class="stat-label">Paid</div><div class="stat-value c-green"><%= paidCount %></div></div>
    <div class="stat-card"><div class="stat-label">Revenue</div><div class="stat-value c-blue">₹<%= String.format("%.0f", totalRevenue) %></div></div>
</div>

<!-- TABLE -->
<div class="table-wrap">
    <div class="table-title">All Bills</div>
<% if (bills == null || bills.isEmpty()) { %>
    <div class="empty"><div class="empty-icon">🧾</div><div class="empty-text">No bills found.</div></div>
<% } else { %>
    <table>
        <thead>
            <tr>
                <th>#ID</th><th>Customer</th><th>Amount</th>
                <th>Date</th><th>Action</th>
            </tr>
        </thead>
        <tbody>
        <% for (Bill b : bills) {
            String safeDate = (b.getBillDate() != null) ? b.getBillDate().toString().substring(0,10) : "—";

            // ── FIX 5: compute grand total per row = items total + delivery charge ──
            double delivCharge = 0;
            try {
                if (b.getDeliveryCharge() != null) delivCharge = b.getDeliveryCharge().doubleValue();
            } catch (Exception ignored) {}
            double rowGrandTotal = b.getTotalAmount() + delivCharge;
        %>
            <tr>
                <td><span class="bill-id">#<%= b.getBillId() %></span></td>
                <td><span class="cust-name"><%= b.getCustomerName() != null ? b.getCustomerName() : "Walk-in" %></span></td>
                <%-- FIX 5: show grand total (items + delivery) in the table row --%>
                <td><span class="amount">₹<%= String.format("%.2f", rowGrandTotal) %></span></td>
                <td class="date-cell"><%= safeDate %></td>
                <!-- VIEW -->
                <td>
                    <button class="view-btn" onclick="openModal(<%= b.getBillId() %>)">👁 View</button>
                </td>
            </tr>
        <% } %>
        </tbody>
    </table>
<% } %>
</div>

<!-- ── MODAL ── -->
<div class="modal-overlay" id="modalOverlay" onclick="closeOutside(event)">
    <div class="modal">
        <div class="modal-head">
            <span class="modal-head-title">🧾 Bill Details — <span id="mId"></span></span>
            <button class="modal-close" onclick="closeModal()">×</button>
        </div>
        <div class="modal-body" id="modalBody">
            <div class="modal-loading">
                <div class="spinner"></div>
                <div>Loading bill details...</div>
            </div>
        </div>
    </div>
</div>

<script>
    const toast = document.querySelector('.toast');
    if (toast) setTimeout(() => toast.style.display = 'none', 3000);

    function openModal(billId) {
        document.getElementById('mId').textContent = '#' + billId;
        document.getElementById('modalBody').innerHTML =
            '<div class="modal-loading"><div class="spinner"></div><div>Loading bill details...</div></div>';
        document.getElementById('modalOverlay').classList.add('open');

        fetch('billing?action=viewJson&billId=' + billId)
            .then(r => r.json())
            .then(data => renderModal(data))
            .catch(err => {
                document.getElementById('modalBody').innerHTML =
                    '<p style="color:red;padding:1rem;">Failed to load details. Please try again.</p>';
            });
    }

    function renderModal(d) {
        const bill     = d.bill;
        const customer = d.customer; // may be null for walk-in
        const items    = d.items || [];

        // ── Customer Section ──
        let custHtml = '<div class="cust-card"><div class="cust-card-title">👤 Customer Information</div>';
        if (customer) {
            custHtml += '<div class="cust-grid">';
            custHtml += field('Full Name',  (customer.firstName || '') + ' ' + (customer.lastName || ''));
            custHtml += field('Username',   customer.username  || '—');
            custHtml += field('Email',      customer.email     || '—');
            custHtml += field('Phone',      customer.phone     || '—');
            custHtml += field('Gender',     customer.gender    || '—');
            custHtml += field('City',       customer.city      || '—');
            custHtml += field('Address',    customer.address   || '—');
            custHtml += field('Status',     customer.status    || '—');
            custHtml += '</div>';
        } else {
            custHtml += '<div class="cust-grid">';
            custHtml += field('Name',  bill.customerName || 'Walk-in Customer');
            custHtml += field('Phone', bill.customerPhone || '—');
            custHtml += '</div><p style="font-size:0.78rem;color:var(--text-dim);margin-top:0.5rem;">⚠ Walk-in customer — not registered in system.</p>';
        }
        custHtml += '</div>';

        // ── Bill Summary Row ──
        let summaryHtml = '<div class="bill-summary-row">';
        summaryHtml += bsItem('Date',           bill.billDate ? bill.billDate.substring(0,10) : '—');
        summaryHtml += bsItem('Payment',        bill.paymentMethod || '—');
        summaryHtml += bsItem('Order',          badge(bill.orderStatus));
        summaryHtml += bsItem('Payment Status', badge(bill.paymentStatus));
        summaryHtml += '</div>';

        // Shipping address block
        if (bill.shippingAddress && bill.shippingAddress.trim() !== '') {
            summaryHtml += '<div style="background:var(--accent-light);border:1px solid #bfdbfe;border-radius:8px;padding:.75rem 1rem;margin-bottom:1.2rem;">' +
                '<div style="font-size:.67rem;text-transform:uppercase;letter-spacing:.08em;color:var(--text-dim);font-weight:700;margin-bottom:.35rem;">Delivery Address</div>' +
                '<div style="font-size:.88rem;font-weight:600;color:var(--text);white-space:pre-line;">' + bill.shippingAddress + '</div>' +
                '</div>';
        }

        // ── Products Table ──
        let prodHtml = '<div class="section-title">🛒 Products Purchased</div>';
        if (items.length === 0) {
            prodHtml += '<p style="color:var(--text-dim);font-size:0.83rem;padding:0.5rem 0;">No items found.</p>';
        } else {
            prodHtml += '<table class="prod-table"><thead><tr>' +
                '<th>#</th><th>Product</th><th>Qty</th><th>Unit Price</th>' +
                '<th>Disc</th><th>GST</th><th>Line Total</th>' +
                '</tr></thead><tbody>';
            items.forEach((item, i) => {
                prodHtml += '<tr>' +
                    '<td style="color:var(--text-dim);">' + (i+1) + '</td>' +
                    '<td><strong>' + (item.productName || '—') + '</strong></td>' +
                    '<td style="text-align:center;">' + item.quantity + '</td>' +
                    '<td>₹' + fmt(item.unitPrice) + '</td>' +
                    '<td style="color:#e05050;">-₹' + fmt(item.discountAmount) + '</td>' +
                    '<td style="color:#16a34a;">+₹' + fmt(item.taxAmount) + '</td>' +
                    '<td style="font-weight:700;">₹' + fmt(item.lineTotal) + '</td>' +
                    '</tr>';
            });
            prodHtml += '</tbody></table>';

            // ── FIX 5: Grand total breakdown — subtotal + discount + GST + delivery = grand total ──
            const delivCharge  = parseFloat(bill.deliveryCharge) || 0;
            const itemsTotal   = parseFloat(bill.totalAmount)    || 0;
            const grandTotal   = itemsTotal + delivCharge;

            prodHtml += '<div style="display:flex;justify-content:flex-end;margin-top:1rem;">' +
                '<table style="font-size:0.85rem;border-collapse:collapse;min-width:260px;">' +

                // Items subtotal row
                '<tr>' +
                    '<td style="padding:4px 8px;color:var(--text-dim);">Subtotal (items)</td>' +
                    '<td style="padding:4px 8px;text-align:right;">₹' + fmt(bill.subtotal) + '</td>' +
                '</tr>' +

                // Discount row (only if present)
                (parseFloat(bill.totalDiscount) > 0 ?
                '<tr>' +
                    '<td style="padding:4px 8px;color:#e05050;">Discount</td>' +
                    '<td style="padding:4px 8px;text-align:right;color:#e05050;">-₹' + fmt(bill.totalDiscount) + '</td>' +
                '</tr>' : '') +

                // GST / Tax row
                '<tr>' +
                    '<td style="padding:4px 8px;color:#16a34a;">GST / Tax</td>' +
                    '<td style="padding:4px 8px;text-align:right;color:#16a34a;">+₹' + fmt(bill.totalTax) + '</td>' +
                '</tr>' +

                // Delivery charge row
                '<tr>' +
                    '<td style="padding:4px 8px;color:var(--accent);">🚚 Delivery Charge</td>' +
                    '<td style="padding:4px 8px;text-align:right;color:var(--accent);">' +
                        (delivCharge > 0 ? '+₹' + fmt(delivCharge) : '<span style="color:#27a96c;font-weight:700;">FREE</span>') +
                    '</td>' +
                '</tr>' +

                // Grand total row — items total + delivery
                '<tr style="border-top:2px solid var(--accent);font-weight:700;font-size:1rem;">' +
                    '<td style="padding:8px 8px 4px;">Grand Total</td>' +
                    '<td style="padding:8px 8px 4px;text-align:right;color:var(--accent);">₹' + fmt(grandTotal) + '</td>' +
                '</tr>' +

                '</table></div>';
        }

        document.getElementById('modalBody').innerHTML = custHtml + summaryHtml + prodHtml;
    }

    function field(label, val) {
        return '<div class="cust-field"><label>' + label + '</label><span>' + val + '</span></div>';
    }
    function bsItem(label, val) {
        return '<div class="bs-item"><div class="bs-label">' + label + '</div><div class="bs-val">' + val + '</div></div>';
    }
    function fmt(n) {
        return (parseFloat(n) || 0).toFixed(2);
    }
    function badge(status) {
        const map = {
            PENDING:    ['#fef3c7','#92400e'],
            CONFIRMED:  ['#dbeafe','#1e40af'],
            PROCESSING: ['#ede9fe','#5b21b6'],
            DELIVERED:  ['#dcfce7','#166534'],
            CANCELLED:  ['#fee2e2','#991b1b'],
            PAID:       ['#dcfce7','#166534'],
            REFUNDED:   ['#ede9fe','#5b21b6'],
            SHIPPED:    ['#e8f5f3','#0a7e74'],
            PACKED:     ['#fff3cd','#856404']
        };
        const c = map[status] || ['#f1f5f9','#475569'];
        return '<span style="background:'+c[0]+';color:'+c[1]+';padding:3px 10px;border-radius:20px;font-size:0.75rem;font-weight:600;">' + (status || '—') + '</span>';
    }

    function closeModal()    { document.getElementById('modalOverlay').classList.remove('open'); }
    function closeOutside(e) { if (e.target === document.getElementById('modalOverlay')) closeModal(); }
</script>
</body>
</html>
