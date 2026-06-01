<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.CartDAO" %>
<%@ page import="com.sibs.model.CartItem" %>
<%@ page import="com.sibs.dao.AddressDAO" %>
<%@ page import="com.sibs.model.CustomerAddress" %>
<%@ page import="com.sibs.servlet.WalletServlet" %>
<%@ page import="com.sibs.dao.DeliveryChargeUtil" %>
<%@ page import="java.util.List" %>
<%@ page import="java.math.BigDecimal" %>
<%
    boolean loggedIn = session.getAttribute("customerId") != null;
    if (!loggedIn) { response.sendRedirect("login.jsp"); return; }

    int    customerId = (Integer) session.getAttribute("customerId");
    String fullName   = session.getAttribute("fullName") != null ? (String) session.getAttribute("fullName") : "Customer";
    String custPhone  = session.getAttribute("phone")    != null ? (String) session.getAttribute("phone")    : "";
    String custEmail  = session.getAttribute("email")    != null ? (String) session.getAttribute("email")    : "";
    String custCity   = session.getAttribute("city")     != null ? (String) session.getAttribute("city")     : "";

    CartDAO cartDAO = new CartDAO();
    List<CartItem> cartItems = cartDAO.getCartItems(customerId);

    if ("buynow".equals(request.getParameter("msg")) && cartItems.isEmpty()) {
        try { Thread.sleep(400); } catch (Exception ignored) {}
        cartItems = cartDAO.getCartItems(customerId);
    }

    double subtotal = 0, totalGst = 0, grandTotal = 0;
    for (CartItem ci : cartItems) {
        double lineBase = ci.getPrice() * ci.getQty();
        double lineGst  = lineBase * ci.getGstPercent() / 100.0;
        subtotal   += lineBase;
        totalGst   += lineGst;
        grandTotal += (lineBase + lineGst);
    }

    AddressDAO addressDAO = new AddressDAO();
    List<CustomerAddress> savedAddresses = addressDAO.getAddresses(customerId);

    String defaultAddrText = savedAddresses.stream()
        .filter(CustomerAddress::isDefault)
        .map(CustomerAddress::getAddressText)
        .findFirst()
        .orElse(savedAddresses.isEmpty() ? "" : savedAddresses.get(0).getAddressText());

    double walletBalance = WalletServlet.getBalance(customerId);
    String walletBalStr  = String.format("%.2f", walletBalance);
    String tierJson      = DeliveryChargeUtil.getTierTableJson();
    String subtotalStr   = String.format("%.2f", grandTotal); // includes GST

    String jsAddr = defaultAddrText.replace("\\","\\\\").replace("'","\\'").replace("\n","\\n").replace("\r","");
    String jsCity = custCity.replace("\\","\\\\").replace("'","\\'");

    String paymentError = (String) session.getAttribute("paymentError");
    if (paymentError != null) session.removeAttribute("paymentError");

    // ── CRITICAL: pre-populate session so razorpay?action=create works ──
    // RazorpayServlet reads cartTotal + deliveryCharge from session.
    // Without this it returns HTML instead of JSON, causing "Unexpected token" error.
   if (!cartItems.isEmpty()) {
    java.math.BigDecimal cartTotalBD = new java.math.BigDecimal(
        String.format("%.2f", grandTotal));
    session.setAttribute("checkoutItems",  cartItems);
    session.setAttribute("cartTotal",      cartTotalBD);
    session.setAttribute("deliveryCharge", java.math.BigDecimal.ZERO);
    session.removeAttribute("retryBillId");

    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Cart & Checkout</title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@600;700&family=DM+Sans:wght@400;500;600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f0f4f3;--primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;--surface:#fff;
  --red:#e05050;--green:#1a8a45;--border:#dde8e6;
  --text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;
  --gold:#a07000;--purple:#5b21b6;--purple-lt:#f5f3ff;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);min-height:100vh}

/* ── TOP BAR ── */
.topbar{background:var(--primary);padding:.9rem 2rem;display:flex;align-items:center;
  justify-content:space-between;border-bottom:3px solid var(--accent);
  box-shadow:0 2px 12px rgba(10,126,116,0.18)}
.tb-brand{font-family:'Playfair Display',serif;font-size:1.45rem;color:#fff;letter-spacing:.01em}
.tb-brand span{color:var(--accent)}
.tb-back{color:rgba(255,255,255,0.85);text-decoration:none;font-size:.85rem;font-weight:600;
  display:flex;align-items:center;gap:.4rem;transition:color .15s}
.tb-back:hover{color:#fff}

/* ── LAYOUT ── */
.page{max-width:1200px;margin:2rem auto;padding:0 1.5rem;display:grid;
  grid-template-columns:1fr 380px;gap:1.75rem;align-items:start}
@media(max-width:900px){.page{grid-template-columns:1fr}}

/* ── SECTION CARD ── */
.card{background:var(--surface);border-radius:14px;padding:1.5rem;
  box-shadow:0 2px 14px rgba(10,126,116,0.07);border:1px solid var(--border);margin-bottom:1.25rem}
.card:last-child{margin-bottom:0}
.sec-title{font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--text);
  margin-bottom:1.1rem;padding-bottom:.5rem;border-bottom:2px solid var(--accent);
  display:flex;align-items:center;gap:.5rem}

/* ── CART TABLE ── */
.cart-table{width:100%;border-collapse:collapse}
.cart-table th{font-size:.72rem;text-transform:uppercase;letter-spacing:.06em;
  color:var(--primary);padding:.6rem .75rem;text-align:left;
  border-bottom:2px solid var(--border);background:var(--primary-lt);font-weight:700}
.cart-table td{padding:.75rem;border-bottom:1px solid var(--border);font-size:.86rem;
  vertical-align:middle;color:var(--text2)}
.cart-table tr:last-child td{border-bottom:none}
.cart-table tr:hover td{background:#f7faf9}
.prod-cell{display:flex;align-items:center;gap:.7rem}
.prod-img{width:46px;height:46px;object-fit:contain;border-radius:8px;
  background:var(--primary-lt);border:1px solid var(--border)}
.prod-name{font-weight:600;color:var(--primary);font-size:.86rem}
.qty-ctrl{display:flex;align-items:center;gap:5px}
.qty-ctrl form{display:inline}
.qty-btn-sm{width:24px;height:24px;border:1.5px solid var(--border);background:#fff;
  border-radius:5px;cursor:pointer;font-size:13px;font-weight:700;
  display:inline-flex;align-items:center;justify-content:center;color:var(--text);transition:.15s}
.qty-btn-sm:hover{background:var(--primary);color:#fff;border-color:var(--primary)}
.qty-val-sm{width:28px;text-align:center;font-weight:700;font-size:.86rem;color:var(--text)}
.gst-badge{font-size:.7rem;color:var(--green);font-weight:600;
  background:#d4edda;border-radius:9px;padding:.12rem .38rem;border:1px solid #b8dfc5}
.remove-btn{color:var(--red);background:none;border:none;cursor:pointer;font-size:.95rem;
  padding:3px;border-radius:4px;transition:.15s}
.remove-btn:hover{background:#fdf0ee}

/* ── EMPTY CART ── */
.empty-cart{text-align:center;padding:3.5rem 1rem;color:var(--muted)}
.empty-cart .ec-icon{font-size:2.8rem;margin-bottom:.75rem}

/* ── DELIVERY FORM FIELDS ── */
.fg{margin-bottom:.9rem}
.fg label{display:block;font-size:.7rem;color:var(--muted);margin-bottom:.28rem;
  text-transform:uppercase;letter-spacing:.05em;font-weight:600}
.fg input,.fg textarea,.fg select{
  width:100%;background:#f8faf9;border:1.5px solid var(--border);border-radius:8px;
  color:var(--text);padding:8px 11px;font-family:'DM Sans',sans-serif;font-size:.87rem;
  transition:border-color .2s,box-shadow .2s;outline:none}
.fg input:focus,.fg textarea:focus,.fg select:focus{
  border-color:var(--primary);box-shadow:0 0 0 3px rgba(10,126,116,0.1)}
.row2{display:grid;grid-template-columns:1fr 1fr;gap:.75rem}

/* ── CHOSEN ADDRESS BOX ── */
.chosen-addr-box{background:var(--primary-lt);border:1.5px solid var(--primary);
  border-radius:10px;padding:12px 14px;margin-bottom:1rem;position:relative}
.chosen-addr-label{font-size:.66rem;text-transform:uppercase;letter-spacing:.07em;
  color:var(--primary);font-weight:700;margin-bottom:4px}
.chosen-addr-text{font-size:.83rem;color:var(--text);line-height:1.6;
  white-space:pre-line;padding-right:75px}
.chosen-addr-change{position:absolute;top:11px;right:11px;background:transparent;
  border:1px solid var(--primary);color:var(--primary);border-radius:6px;
  padding:4px 10px;font-size:.71rem;font-weight:700;cursor:pointer;transition:.2s}
.chosen-addr-change:hover{background:var(--primary);color:#fff}

/* ── DELIVERY BANNER ── */
.dbanner{border-radius:9px;padding:11px 12px;margin:10px 0;display:flex;
  align-items:flex-start;gap:9px;border:1px solid var(--border);transition:all .3s}
.dbanner.free{background:#e6f5ec;border-color:#a8d5b5}
.dbanner.paid{background:#fdf8e6;border-color:#d4b800}
.dbanner.loading{background:#f4f6f5}
.dbanner.error{background:#fdf0ee;border-color:#e8b4ad}
.d-amount{font-size:.93rem;font-weight:700;color:var(--text)}
.d-dist{font-size:.72rem;color:var(--muted);margin-top:2px}
.tier-toggle{color:var(--primary);font-size:.74rem;cursor:pointer;background:none;
  border:none;padding:3px 0;text-decoration:underline;display:block;margin-top:4px}
.tier-table{width:100%;border-collapse:collapse;font-size:.76rem;margin-top:5px}
.tier-table th{padding:4px 7px;border-bottom:1px solid var(--border);
  color:var(--muted);text-align:left;font-size:.66rem;text-transform:uppercase}
.tier-table td{padding:4px 7px;border-bottom:1px solid #e8eeec;color:var(--text)}
.tier-table tr.active-tier td{background:#e0f0ee;color:var(--primary);font-weight:600}
.tier-table td:last-child{text-align:right;font-weight:600}
.free-tag{background:#e6f5ec;color:var(--green);font-size:.66rem;
  padding:2px 6px;border-radius:8px;margin-left:3px}

/* ── WALLET BANNER ── */
.wallet-banner{background:linear-gradient(135deg,#7c3aed,#5b21b6);border-radius:10px;
  padding:13px 15px;margin-bottom:13px;display:flex;align-items:center;
  gap:11px;cursor:pointer}
.wallet-use-section{display:none;background:var(--purple-lt);border:1.5px solid #c4b5fd;
  border-radius:10px;padding:13px 15px;margin-bottom:13px}

/* ── PAYMENT OPTIONS ── */
.pay-opts{display:grid;grid-template-columns:1fr 1fr;gap:7px;margin-bottom:13px}
.pay-opt{background:#f8faf9;border:2px solid var(--border);border-radius:9px;
  padding:10px 7px;cursor:pointer;text-align:center;transition:.2s}
.pay-opt:hover{border-color:var(--primary)}
.pay-opt.sel{border-color:var(--primary);background:var(--primary-lt)}
.pay-opt .icon{font-size:1.2rem;display:block;margin-bottom:2px}
.pay-opt .lbl{font-size:.74rem;font-weight:500;color:var(--text)}

/* ── PROCEED / PAY BUTTON ── */
.btn-pay{display:block;width:100%;padding:13px;background:var(--primary);color:#fff;
  font-size:.93rem;font-weight:700;border:none;border-radius:10px;cursor:pointer;
  font-family:'Playfair Display',serif;transition:background .2s;text-align:center}
.btn-pay:hover{background:var(--primary-dk)}
.btn-pay:disabled{background:#ccc;color:#888;cursor:not-allowed}
.clear-btn{display:block;width:100%;margin-top:.6rem;padding:.55rem;
  background:#fdf0ee;color:var(--red);border:1px solid #f1aeb5;
  border-radius:8px;font-size:.8rem;font-weight:600;cursor:pointer;text-align:center;transition:.2s}
.clear-btn:hover{background:#f8d7da}

/* ── PRICE ROWS ── */
.price-row{display:flex;justify-content:space-between;padding:6px 0;
  border-bottom:1px solid var(--border);font-size:.86rem;color:var(--text)}
.price-row:last-of-type{border-bottom:none}
.price-row.grand{padding-top:10px;border-top:2px solid var(--accent);
  border-bottom:none;margin-top:3px}
.price-row.grand .gl{font-size:.9rem;font-weight:700}
.price-row.grand .gv{font-size:1.1rem;font-weight:800;color:var(--primary)}
.item-row{display:flex;justify-content:space-between;align-items:flex-start;
  padding:7px 0;border-bottom:1px solid var(--border);font-size:.84rem}
.item-row:last-of-type{border-bottom:none}
.iqty{color:var(--muted);margin:0 8px;font-size:.78rem}
.isub{font-weight:600;color:var(--primary);white-space:nowrap}

/* ── SPINNER ── */
.spinner{display:inline-block;width:12px;height:12px;border:2px solid var(--primary);
  border-top-color:transparent;border-radius:50%;
  animation:spin .7s linear infinite;vertical-align:middle;margin-right:4px}
.sp-sm{width:10px;height:10px;border-color:var(--muted);border-top-color:var(--primary)}
@keyframes spin{to{transform:rotate(360deg)}}

/* ── ALERT ── */
.alert{padding:10px 13px;border-radius:8px;margin-bottom:11px;font-size:.84rem}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}

/* ── TOAST ── */
#toast{position:fixed;bottom:20px;right:20px;padding:11px 17px;border-radius:8px;
  font-size:.86rem;font-weight:500;color:#fff;opacity:0;transform:translateY(20px);
  transition:all .35s;z-index:9999}
#toast.show{opacity:1;transform:translateY(0)}
.toast-success{background:var(--green)}.toast-error{background:var(--red)}.toast-info{background:var(--primary)}

/* ── ADDRESS MODAL — identical to checkout.jsp ── */
.addr-modal-bg{display:none;position:fixed;inset:0;background:rgba(0,0,0,0.45);
  z-index:9000;align-items:center;justify-content:center}
.addr-modal-bg.open{display:flex}
.addr-modal{background:#fff;border:1px solid var(--border);border-radius:14px;
  width:92%;max-width:520px;max-height:88vh;overflow-y:auto;
  box-shadow:0 24px 60px rgba(0,0,0,0.15);animation:addrPop .2s ease}
@keyframes addrPop{from{opacity:0;transform:scale(0.96)}to{opacity:1;transform:scale(1)}}
.addr-modal-head{display:flex;align-items:center;justify-content:space-between;
  padding:15px 18px;border-bottom:1px solid var(--border);
  font-family:'Playfair Display',serif;color:var(--primary);font-size:.98rem}
.addr-modal-close{background:none;border:none;color:var(--muted);font-size:1.5rem;
  cursor:pointer;line-height:1}
.addr-modal-close:hover{color:var(--red)}
.addr-modal-body{padding:15px 18px}
.addr-list{list-style:none;display:flex;flex-direction:column;gap:9px;margin-bottom:14px}
.addr-item{display:flex;align-items:flex-start;gap:10px;
  border:2px solid var(--border);border-radius:10px;padding:12px;
  cursor:pointer;transition:.15s;background:#fff}
.addr-item:hover{border-color:var(--primary)}
.addr-item.sel{border-color:var(--primary);background:var(--primary-lt)}
.addr-radio{width:16px;height:16px;border:2px solid var(--muted);border-radius:50%;
  flex-shrink:0;margin-top:3px;display:flex;align-items:center;justify-content:center}
.addr-item.sel .addr-radio{border-color:var(--primary)}
.addr-item.sel .addr-radio::after{content:'';width:8px;height:8px;
  background:var(--primary);border-radius:50%}
.addr-info-lbl{font-size:.72rem;font-weight:700;color:var(--text);
  text-transform:uppercase;letter-spacing:.04em;margin-bottom:3px}
.addr-info-txt{font-size:.82rem;color:var(--muted);line-height:1.5}
.addr-default-badge{font-size:.63rem;font-weight:700;background:#e6f5ec;color:var(--green);
  border:1px solid #a8d5b5;border-radius:8px;padding:.1rem .45rem;
  margin-left:.35rem;vertical-align:middle}
.addr-remove-btn{margin-left:auto;flex-shrink:0;background:none;border:1px solid #f1aeb5;
  border-radius:6px;color:var(--red);font-size:.7rem;padding:.22rem .45rem;
  cursor:pointer;transition:background .15s}
.addr-remove-btn:hover{background:#f8d7da}
.no-addr-msg{color:var(--muted);font-size:.83rem;font-style:italic;padding:.4rem 0 .8rem}
.addr-add-sec{background:#f4f6f5;border:1.5px dashed var(--border);
  border-radius:10px;padding:14px;margin-top:4px}
.addr-add-title{font-size:.72rem;font-weight:700;color:var(--muted);
  text-transform:uppercase;letter-spacing:.05em;margin-bottom:10px}
.addr-form-grid{display:grid;grid-template-columns:1fr 1fr;gap:9px}
.aff{margin-bottom:0}
.aff.full{grid-column:1/-1}
.aff label{font-size:.69rem;color:var(--muted);display:block;margin-bottom:3px;
  text-transform:uppercase;letter-spacing:.04em}
.aff input,.aff select{width:100%;background:#fff;border:1px solid var(--border);
  border-radius:7px;color:var(--text);padding:7px 10px;
  font-family:'DM Sans',sans-serif;font-size:.83rem}
.aff input:focus,.aff select:focus{outline:none;border-color:var(--primary)}
.addr-save-btn{margin-top:11px;width:100%;padding:9px;background:var(--primary);
  color:#fff;border:none;border-radius:8px;font-weight:700;font-size:.84rem;
  cursor:pointer;transition:opacity .2s}
.addr-save-btn:hover{opacity:.88}
.addr-modal-footer{padding:13px 18px;border-top:1px solid var(--border);
  display:flex;gap:9px;justify-content:flex-end}
.addr-btn-confirm{padding:9px 20px;background:var(--primary);color:#fff;
  border:none;border-radius:9px;font-weight:700;font-size:.88rem;
  cursor:pointer;transition:opacity .2s}
.addr-btn-confirm:hover{opacity:.88}
.addr-btn-cancel{padding:9px 16px;background:transparent;
  border:1.5px solid var(--border);border-radius:9px;color:var(--muted);
  cursor:pointer;font-size:.88rem;transition:border-color .2s}
.addr-btn-cancel:hover{border-color:var(--primary);color:var(--text)}

/* ── REFUND / REPLACEMENT MODAL ── */
.refund-modal-bg{display:none;position:fixed;inset:0;background:rgba(10,30,28,0.52);
  z-index:9100;align-items:center;justify-content:center}
.refund-modal-bg.open{display:flex}
.refund-modal{background:#fff;border-radius:16px;width:92%;max-width:600px;
  max-height:90vh;overflow-y:auto;
  box-shadow:0 24px 60px rgba(10,126,116,0.18);animation:addrPop .2s ease;
  border:1px solid var(--border)}
.refund-modal-head{display:flex;align-items:center;justify-content:space-between;
  padding:1rem 1.3rem;border-bottom:1px solid var(--border);
  font-family:'Playfair Display',serif;font-size:.96rem;color:var(--primary);
  background:#fdf8e6}
.refund-modal-body{padding:1.1rem 1.3rem}
.refund-type-opts{display:grid;grid-template-columns:1fr 1fr;gap:.6rem;margin-bottom:1rem}
.refund-type-opt{border:2px solid var(--border);border-radius:9px;padding:.8rem;
  cursor:pointer;text-align:center;transition:.2s}
.refund-type-opt:hover{border-color:var(--accent)}
.refund-type-opt.sel{border-color:var(--primary);background:var(--primary-lt)}
.refund-type-opt .rt-icon{font-size:1.3rem;display:block;margin-bottom:.25rem}
.refund-type-opt .rt-lbl{font-size:.78rem;font-weight:700;color:var(--text)}
.refund-type-opt .rt-sub{font-size:.68rem;color:var(--muted);margin-top:.15rem}
.item-check-list{list-style:none;display:flex;flex-direction:column;gap:.5rem;margin:.7rem 0}
.item-check-row{display:flex;align-items:center;gap:.7rem;
  border:1.5px solid var(--border);border-radius:9px;padding:.7rem .8rem;
  cursor:pointer;transition:.15s}
.item-check-row:hover{border-color:var(--accent);background:#fffdf5}
.item-check-row.sel{border-color:var(--primary);background:var(--primary-lt)}
.item-check-row input[type=checkbox]{width:16px;height:16px;
  accent-color:var(--primary);flex-shrink:0}
.item-check-info{flex:1}
.item-check-name{font-size:.84rem;font-weight:600;color:var(--text)}
.item-check-meta{font-size:.74rem;color:var(--muted);margin-top:.15rem}
.qty-partial-row{display:flex;align-items:center;gap:.5rem;margin-top:.35rem}
.qty-partial-input{width:60px;padding:4px 8px;border:1.5px solid var(--border);
  border-radius:6px;font-size:.83rem;text-align:center;outline:none}
.qty-partial-input:focus{border-color:var(--primary)}
.refund-dest-opts{display:flex;gap:.6rem;margin:.6rem 0}
.dest-opt{flex:1;border:2px solid var(--border);border-radius:8px;padding:.65rem;
  cursor:pointer;text-align:center;transition:.2s;font-size:.8rem;font-weight:600}
.dest-opt:hover{border-color:var(--primary)}
.dest-opt.sel{border-color:var(--purple);background:var(--purple-lt);color:var(--purple)}
.reason-field textarea{width:100%;padding:.6rem .8rem;border:1.5px solid var(--border);
  border-radius:8px;font-family:'DM Sans',sans-serif;font-size:.84rem;
  color:var(--text);outline:none;resize:vertical;min-height:70px}
.reason-field textarea:focus{border-color:var(--primary)}
.refund-submit-btn{width:100%;padding:.8rem;background:var(--primary);color:#fff;
  border:none;border-radius:9px;font-weight:700;font-size:.88rem;
  cursor:pointer;margin-top:.8rem;transition:background .2s}
.refund-submit-btn:hover{background:var(--primary-dk)}
.sub-label{font-size:.72rem;text-transform:uppercase;letter-spacing:.05em;
  color:var(--muted);font-weight:700;margin:.8rem 0 .35rem}
</style>
</head>
<body>

<div class="topbar">
  <div class="tb-brand">Bill<span>Sync</span></div>
  <a class="tb-back" href="customerDashboard.jsp?tab=products">← Continue Shopping</a>
</div>

<% if (paymentError != null) { %>
<div style="max-width:1200px;margin:1rem auto;padding:0 1.5rem">
  <div class="alert alert-danger"><%= paymentError %></div>
</div>
<% } %>

<div class="page">
<!-- ═══════════════════════════════════════════════ LEFT COLUMN ═══ -->
<div>

  <!-- ── CART ITEMS ── -->
  <div class="card">
    <div class="sec-title">🛒 My Cart
      <span style="font-size:.8rem;font-weight:400;color:var(--muted);font-family:'DM Sans',sans-serif;">
        (<%= cartItems.size() %> item<%= cartItems.size()!=1?"s":"" %>)
      </span>
    </div>

    <% if (cartItems.isEmpty()) { %>
    <div class="empty-cart">
      <div class="ec-icon">🛒</div>
      <p style="margin-bottom:.75rem">Your cart is empty!</p>
      <a href="customerDashboard.jsp?tab=products"
         style="color:var(--primary);font-weight:600;text-decoration:none;">Browse Products →</a>
    </div>
    <% } else { %>
    <table class="cart-table">
      <thead>
        <tr><th>Product</th><th>Price</th><th>GST</th><th>Qty</th><th>Total</th><th></th></tr>
      </thead>
      <tbody>
      <% for (CartItem ci : cartItems) {
           double lineBase  = ci.getPrice() * ci.getQty();
           double lineGst   = lineBase * ci.getGstPercent() / 100.0;
           double lineTotal = lineBase + lineGst;
      %>
      <tr>
        <td>
          <div class="prod-cell">
            <img class="prod-img"
                 src="<%= request.getContextPath() %>/uploads/food/<%= ci.getImagePath() %>"
                 alt="<%= ci.getProductName() %>">
            <span class="prod-name"><%= ci.getProductName() %></span>
          </div>
        </td>
        <td>₹<%= String.format("%.2f", ci.getPrice()) %></td>
        <td>
          <span class="gst-badge"><%= String.format("%.0f", ci.getGstPercent()) %>%</span><br>
          <span style="font-size:.72rem;color:var(--muted)">+₹<%= String.format("%.2f", ci.getGstPercent()==0?0:ci.getPrice()*ci.getGstPercent()/100) %>/u</span>
        </td>
        <td>
          <div class="qty-ctrl">
            <% if (ci.getQty()>1) { %>
            <form action="CartServlet" method="post">
              <input type="hidden" name="action" value="update">
              <input type="hidden" name="productId" value="<%= ci.getProductId() %>">
              <input type="hidden" name="qty" value="<%= ci.getQty()-1 %>">
              <button type="submit" class="qty-btn-sm">−</button>
            </form>
            <% } else { %>
            <form action="CartServlet" method="post">
              <input type="hidden" name="action" value="remove">
              <input type="hidden" name="productId" value="<%= ci.getProductId() %>">
              <button type="submit" class="qty-btn-sm">−</button>
            </form>
            <% } %>
            <span class="qty-val-sm"><%= ci.getQty() %></span>
            <form action="CartServlet" method="post">
              <input type="hidden" name="action" value="update">
              <input type="hidden" name="productId" value="<%= ci.getProductId() %>">
              <input type="hidden" name="qty" value="<%= ci.getQty()+1 %>">
              <button type="submit" class="qty-btn-sm">+</button>
            </form>
          </div>
        </td>
        <td style="font-weight:700;color:var(--primary)">₹<%= String.format("%.2f", lineTotal) %></td>
        <td>
          <form action="CartServlet" method="post" style="display:inline">
            <input type="hidden" name="action" value="remove">
            <input type="hidden" name="productId" value="<%= ci.getProductId() %>">
            <button type="submit" class="remove-btn" title="Remove">🗑</button>
          </form>
        </td>
      </tr>
      <% } %>
      </tbody>
    </table>
    <% } %>
  </div>

  <% if (!cartItems.isEmpty()) { %>
  <!-- ── DELIVERY DETAILS ── -->
  <div class="card">
    <div class="sec-title">📍 Delivery Details</div>

    <div class="chosen-addr-box">
      <div class="chosen-addr-label">Delivering to</div>
      <div class="chosen-addr-text" id="chosenAddrDisplay">
        <%= defaultAddrText.isEmpty() ? "No address selected yet — choose below" : defaultAddrText %>
      </div>
      <button class="chosen-addr-change" onclick="openAddrModal()">✏️ Change</button>
    </div>

    <div class="fg">
      <label>Full Name</label>
      <input type="text" id="cust_name" value="<%= fullName %>" placeholder="Your full name">
    </div>
    <div class="row2">
      <div class="fg">
        <label>Phone</label>
        <input type="text" id="cust_phone" value="<%= custPhone %>" placeholder="10-digit mobile">
      </div>
      <div class="fg">
        <label>City &nbsp;<span id="citySpinner" style="display:none"><span class="spinner sp-sm"></span></span></label>
        <input type="text" id="cust_city" value="<%= custCity %>" placeholder="Your city"
          oninput="clearTimeout(ft);ft=setTimeout(fetchCharge,800)" onblur="fetchCharge()">
      </div>
    </div>
    <div class="fg">
      <label>Full Address</label>
      <textarea id="cust_addr" rows="3" placeholder="House/Flat no, Street, Area" onblur="fetchCharge()"><%= defaultAddrText %></textarea>
    </div>
    <div class="fg">
      <label>Delivery Notes (optional)</label>
      <input type="text" id="cust_notes" placeholder="e.g. Leave at door">
    </div>
  </div>

  <!-- ── PAYMENT METHOD ── -->
  <div class="card">
    <div class="sec-title">💳 Payment Method</div>

    <%-- Wallet banner --%>
    <% if (walletBalance > 0) { %>
    <div class="wallet-banner" onclick="toggleWalletPay()">
      <div style="font-size:1.4rem">💳</div>
      <div style="flex:1">
        <div style="font-size:.68rem;font-weight:700;text-transform:uppercase;
             letter-spacing:.08em;color:rgba(255,255,255,.7);margin-bottom:2px">
          Wallet Balance Available
        </div>
        <div style="font-size:1.2rem;font-weight:800;color:#fff">₹<%= walletBalStr %></div>
      </div>
      <div id="walletToggleIcon" style="color:#fff;font-size:1rem">☐ Use</div>
    </div>

    <div class="wallet-use-section" id="walletPaySection">
      <div style="font-size:.8rem;font-weight:700;color:var(--purple);margin-bottom:.7rem">💳 Pay with Wallet</div>
      <div style="display:flex;align-items:center;gap:.6rem;margin-bottom:.7rem">
        <label style="font-size:.78rem;color:#374151;white-space:nowrap">Amount to use:</label>
        <input type="number" id="walletUseAmount"
          min="0" max="<%= walletBalStr %>" step="0.01" value="<%= walletBalStr %>"
          style="width:110px;padding:5px 9px;border:1.5px solid #c4b5fd;
                 border-radius:7px;font-size:.88rem;outline:none"
          oninput="updateWalletCalc()">
        <span style="font-size:.76rem;color:var(--purple)">of ₹<%= walletBalStr %> available</span>
      </div>
      <div id="walletCalcBox" style="font-size:.82rem;color:#374151;line-height:1.8"></div>
    </div>
    <% } %>

    <div id="payMethodSection">
      <div class="pay-opts">
        <div class="pay-opt sel" onclick="selPay(this,'UPI')"><span class="icon">📱</span><span class="lbl">UPI</span></div>
        <div class="pay-opt" onclick="selPay(this,'NETBANKING')"><span class="icon">🏦</span><span class="lbl">Net Banking</span></div>
        <div class="pay-opt" onclick="selPay(this,'CARD')"><span class="icon">💳</span><span class="lbl">Card</span></div>
        <div class="pay-opt" onclick="selPay(this,'WALLET_THIRD')"><span class="icon">👛</span><span class="lbl">3rd Party Wallet</span></div>
        <div class="pay-opt" onclick="selPay(this,'COD')" style="grid-column:span 2"><span class="icon">💵</span><span class="lbl">Cash on Delivery</span></div>
      </div>
    </div>

    <button class="btn-pay" id="btnPay" onclick="initPay()">
      <span class="spinner" id="paySpinner" style="display:none"></span>
      Pay ₹<span id="btnTotal"><%= subtotalStr %></span>
    </button>

    <form action="CartServlet" method="post">
      <input type="hidden" name="action" value="clear">
      <button type="submit" class="clear-btn">🗑 Clear Cart</button>
    </form>
  </div>
  <% } %>

</div><!-- end left column -->

<!-- ═══════════════════════════════════════════════ RIGHT COLUMN ═══ -->
<div style="position:sticky;top:1.2rem">

  <!-- ── ORDER SUMMARY ── -->
  <div class="card">
    <div class="sec-title">📋 Order Summary</div>

    <% for (CartItem ci : cartItems) {
         double lt = ci.getPrice() * ci.getQty() * (1 + ci.getGstPercent()/100.0);
    %>
    <div class="item-row">
      <span style="flex:1"><%= ci.getProductName() %></span>
      <span class="iqty">×<%= ci.getQty() %></span>
      <span class="isub">₹<%= String.format("%.2f", lt) %></span>
    </div>
    <% } %>

    <div style="margin-top:10px">
      <div class="price-row">
        <span style="color:var(--muted)">Items (incl. GST)</span>
        <span>₹<%= String.format("%.2f", grandTotal) %></span>
      </div>
      <div class="price-row">
        <span style="color:var(--muted)">Delivery</span>
        <span id="summDelivery" style="color:var(--muted);font-size:.76rem">Enter city →</span>
      </div>
      <div class="price-row grand">
        <span class="gl">Grand Total</span>
        <span class="gv" id="summGrand">₹<%= String.format("%.2f", grandTotal) %></span>
      </div>
    </div>

    <div class="dbanner loading" id="dBanner">
      <span style="font-size:1.1rem;flex-shrink:0;margin-top:2px">🚚</span>
      <div style="flex:1">
        <div class="d-amount" id="dAmount">Enter city to see delivery charge</div>
        <div class="d-dist"   id="dDist"></div>
      </div>
    </div>
    <button class="tier-toggle"
      onclick="var b=document.getElementById('tierBox');b.style.display=b.style.display==='block'?'none':'block'">
      View delivery tiers ▾
    </button>
    <div id="tierBox" style="display:none">
      <table class="tier-table">
        <thead><tr><th>Distance</th><th>Charge</th></tr></thead>
        <tbody id="tierBody"></tbody>
      </table>
    </div>
    <p style="color:var(--muted);font-size:.7rem;margin-top:7px">Distance measured from our store.</p>
  </div>

</div><!-- end right column -->
</div><!-- end .page -->

<div id="toast"></div>

<!-- ══════════════ HIDDEN PAYMENT FORM ══════════════ -->
<form id="payForm" method="post" action="razorpay?action=verify" style="display:none">
  <input type="hidden" name="walletAmountUsed" id="fWalletAmt" value="0">
  <input type="hidden" name="razorpay_payment_id" id="fPid">
  <input type="hidden" name="razorpay_order_id"   id="fOid">
  <input type="hidden" name="razorpay_signature"  id="fSig">
  <input type="hidden" name="payment_method"      id="fPM" value="UPI">
  <input type="hidden" name="delivery_address"    id="fAddr">
  <input type="hidden" name="delivery_city"       id="fCity">
  <input type="hidden" name="delivery_phone"      id="fPhone">
  <input type="hidden" name="notes"               id="fNotes">
</form>

<!-- ══════════════ ADDRESS MODAL — identical to checkout.jsp ══════════════ -->
<div class="addr-modal-bg" id="addrModalBg">
  <div class="addr-modal">
    <div class="addr-modal-head">
      📍 Change Delivery Address
      <button class="addr-modal-close" onclick="closeAddrModal()">×</button>
    </div>
    <div class="addr-modal-body">

      <% if (!savedAddresses.isEmpty()) { %>
      <ul class="addr-list" id="addrList">
        <% for (CustomerAddress addr : savedAddresses) {
               String safeText = addr.getAddressText()
                   .replace("\\", "\\\\")
                   .replace("'", "\\'")
                   .replace("\r", "")
                   .replace("\n", "\\n");
               boolean isSelected = addr.isDefault();
        %>
        <li class="addr-item <%= isSelected ? "sel" : "" %>"
            id="addr-item-<%= addr.getId() %>"
            onclick="selectAddr(<%= addr.getId() %>, '<%= safeText %>')">
          <div class="addr-radio"></div>
          <div style="flex:1;">
            <div class="addr-info-lbl">
              <%= addr.getLabel() %>
              <% if (addr.isDefault()) { %><span class="addr-default-badge">Default</span><% } %>
            </div>
            <div class="addr-info-txt"><%= addr.getAddressText().replace("\n","<br>") %></div>
          </div>
          <form action="address" method="post" style="display:inline" onclick="event.stopPropagation()">
            <input type="hidden" name="action"    value="remove">
            <input type="hidden" name="addressId" value="<%= addr.getId() %>">
            <input type="hidden" name="returnTo"  value="viewCart.jsp?openModal=1">
            <button type="submit" class="addr-remove-btn"
                    onclick="return confirm('Remove this address?')">✕ Remove</button>
          </form>
        </li>
        <% } %>
      </ul>
      <% } else { %>
        <p class="no-addr-msg">No saved addresses yet. Add one below ↓</p>
      <% } %>

      <div class="addr-add-sec">
        <div class="addr-add-title">➕ Add New Address</div>
        <div class="addr-form-grid">
          <div class="aff full">
            <label>Label</label>
            <select id="newAddrLabel">
              <option value="Home">🏠 Home</option>
              <option value="Work">🏢 Work</option>
              <option value="Other">📍 Other</option>
            </select>
          </div>
          <div class="aff full">
            <label>Flat / House No. / Building *</label>
            <input type="text" id="addrFlat" placeholder="e.g. Flat 4B, Sunrise Apartments">
          </div>
          <div class="aff full">
            <label>Street / Area / Colony *</label>
            <input type="text" id="addrStreet" placeholder="e.g. MG Road, Banjara Hills">
          </div>
          <div class="aff full">
            <label>Landmark (optional)</label>
            <input type="text" id="addrLandmark" placeholder="e.g. Near Apollo Hospital">
          </div>
          <div class="aff">
            <label>City *</label>
            <input type="text" id="addrCity" placeholder="e.g. Hyderabad">
          </div>
          <div class="aff">
            <label>State *</label>
            <input type="text" id="addrState" placeholder="e.g. Telangana">
          </div>
          <div class="aff">
            <label>PIN Code *</label>
            <input type="text" id="addrPin" placeholder="500034" maxlength="6">
          </div>
          <div class="aff">
            <label>Phone (delivery)</label>
            <input type="text" id="addrPhone" placeholder="9876543210" maxlength="10">
          </div>
        </div>
        <button class="addr-save-btn" onclick="submitNewAddress()">💾 Save &amp; Select</button>
        <div id="addrSaveStatus" style="font-size:.78rem;margin-top:6px;display:none"></div>
      </div>
    </div>

    <div class="addr-modal-footer">
      <button class="addr-btn-cancel"  onclick="closeAddrModal()">Cancel</button>
      <button class="addr-btn-confirm" onclick="confirmAddrChange()">Use This Address →</button>
    </div>
  </div>
</div>

<!-- ══════════════ REFUND / REPLACEMENT MODAL ══════════════ -->
<div class="refund-modal-bg" id="refundModalBg">
  <div class="refund-modal">
    <div class="refund-modal-head">
      🔄 Refund / Replacement Request
      <button class="addr-modal-close" onclick="closeRefundModal()">×</button>
    </div>
    <div class="refund-modal-body">

      <div class="sub-label">Request Type</div>
      <div class="refund-type-opts">
        <div class="refund-type-opt sel" id="rt-REFUND" onclick="selectReqType('REFUND')">
          <span class="rt-icon">💰</span>
          <span class="rt-lbl">Refund</span>
          <span class="rt-sub">Money back</span>
        </div>
        <div class="refund-type-opt" id="rt-REPLACEMENT" onclick="selectReqType('REPLACEMENT')">
          <span class="rt-icon">🔁</span>
          <span class="rt-lbl">Replacement</span>
          <span class="rt-sub">Send new item</span>
        </div>
      </div>

      <div class="sub-label">Select Items</div>
      <ul class="item-check-list" id="refundItemList">
        <!-- populated by JS openRefundModal(billId, items) -->
      </ul>

      <div id="refundDestSection">
        <div class="sub-label">Refund Destination</div>
        <div class="refund-dest-opts">
          <div class="dest-opt sel" id="dest-wallet" onclick="selectDest('wallet')">💳 Wallet</div>
          <div class="dest-opt" id="dest-bank"   onclick="selectDest('bank')">🏦 Bank Account</div>
        </div>
      </div>

      <div class="sub-label">Reason</div>
      <div class="reason-field">
        <textarea id="refundReason" placeholder="Describe the issue (wrong item, damaged, quality, etc.)"></textarea>
      </div>

      <button class="refund-submit-btn" onclick="submitRefundRequest()">
        Submit Request
      </button>
      <div id="refundStatus" style="font-size:.8rem;margin-top:.5rem;display:none"></div>
    </div>
  </div>
</div>

<!-- hidden bill-id input for refund form -->
<input type="hidden" id="refundBillId" value="">

<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
<script>
// ──────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ──────────────────────────────────────────────────────────────────────────────
var SUBTOTAL       = parseFloat('<%= String.format("%.2f", grandTotal) %>');
var TIERS          = <%= tierJson %>;
var EMAIL          = '<%= custEmail.replace("'","\\'") %>';
var WALLET_BALANCE = parseFloat('<%= walletBalStr %>') || 0;


// ──────────────────────────────────────────────────────────────────────────────
// STATE
// ──────────────────────────────────────────────────────────────────────────────
var selMethod        = 'UPI';
var charge = 0, distKm = 0, cLat = 0, cLng = 0, ft = null, lastCity = '';
var walletPayEnabled = false;
var walletUseAmt   = 0;
var refundReqType  = 'REFUND';
var refundDest     = 'wallet';

// ──────────────────────────────────────────────────────────────────────────────
// TOAST
// ──────────────────────────────────────────────────────────────────────────────
function showToast(msg, type) {
  var t = document.getElementById('toast');
  t.className = 'show ' + (type || 'toast-info');
  t.textContent = msg;
  setTimeout(function() { t.className = ''; }, 2600);
}

// ──────────────────────────────────────────────────────────────────────────────
// ADDRESS MODAL  — exact copy from checkout.jsp
// ──────────────────────────────────────────────────────────────────────────────
var modalSelAddr = '<%= jsAddr %>';   // pre-load default address

function openAddrModal() {
  modalSelAddr = document.getElementById('cust_addr').value.trim();
  document.getElementById('addrModalBg').classList.add('open');
}
function closeAddrModal() {
  document.getElementById('addrModalBg').classList.remove('open');
}
function selectAddr(id, text) {
  document.querySelectorAll('.addr-item').forEach(function(li) { li.classList.remove('sel'); });
  var item = document.getElementById('addr-item-' + id);
  if (item) item.classList.add('sel');
  modalSelAddr = text.replace(/\\n/g, '\n');
}
function confirmAddrChange() {
  if (!modalSelAddr || modalSelAddr.trim() === '') {
    alert('Please select or add a delivery address.');
    return;
  }
  var fullAddr = modalSelAddr;
  document.getElementById('chosenAddrDisplay').textContent = fullAddr;
  document.getElementById('cust_addr').value = fullAddr;

  // ── Parse city, state, phone from address lines ──────────────────────────
  var lines = fullAddr.split('\n');
  var city = '', state = '';

  for (var i = 0; i < lines.length; i++) {
    var t = lines[i].trim();
    if (t.startsWith('Near:') || t.startsWith('Phone:')) continue;
    var cityMatch = t.match(/^([A-Za-z][A-Za-z\s]+?)(?:\s*,|\s*-\s*\d)/);
    if (cityMatch) {
      var c = cityMatch[1].trim();
      if (c.length >= 2) { city = c; break; }
    }
  }
  if (city) { document.getElementById('cust_city').value = city; lastCity = ''; }

  for (var i = 0; i < lines.length; i++) {
    var t = lines[i].trim();
    if (t.startsWith('Near:') || t.startsWith('Phone:')) continue;
    var parts = t.split(',');
    if (parts.length >= 2) {
      var sp = parts[1].trim().split('-')[0].trim();
      if (sp.length >= 3 && /^[A-Za-z\s]+$/.test(sp)) { state = sp; break; }
    }
  }
  if (state) document.getElementById('cust_city').dataset.state = state;

  for (var j = 0; j < lines.length; j++) {
    var tl = lines[j].trim();
    if (/^phone:/i.test(tl)) {
      var ph = tl.replace(/^phone:\s*/i, '').trim();
      if (ph) document.getElementById('cust_phone').value = ph;
      break;
    }
  }

  closeAddrModal();
  lastCity = '';

  // ── Trigger delivery charge fetch immediately ────────────────────────────
  var cityForQuery = state ? (city + ', ' + state) : city;
  var firstLine    = lines[0].trim();
  if (cityForQuery.trim()) {
    document.getElementById('citySpinner').style.display = 'inline';
    document.getElementById('dBanner').className = 'dbanner loading';
    document.getElementById('dAmount').innerHTML = '<span class="spinner sp-sm"></span> Calculating…';
    document.getElementById('dDist').textContent = '';
    fetch('deliveryCharge?city=' + encodeURIComponent(cityForQuery) +
          '&address=' + encodeURIComponent(firstLine))
      .then(function(r) { return r.json(); })
      .then(function(d) {
        document.getElementById('citySpinner').style.display = 'none';
        if (d.success) applyCharge(d.charge, d.distanceKm, d.lat||0, d.lon||0, d.fallback||false);
        else dErr(d.error || 'Could not calculate');
      })
      .catch(function() {
        document.getElementById('citySpinner').style.display = 'none';
        dErr('Network error');
      });
  }
}

function submitNewAddress() {
  var label    = document.getElementById('newAddrLabel').value;
  var flat     = document.getElementById('addrFlat').value.trim();
  var street   = document.getElementById('addrStreet').value.trim();
  var landmark = document.getElementById('addrLandmark').value.trim();
  var city     = document.getElementById('addrCity').value.trim();
  var state    = document.getElementById('addrState').value.trim();
  var pin      = document.getElementById('addrPin').value.trim();
  var phone    = document.getElementById('addrPhone').value.trim();

  if (!flat || !street || !city || !state || !pin) {
    showAddrStatus('❌ Fill all required fields', 'var(--danger)'); return;
  }
  if (!/^\d{6}$/.test(pin)) {
    showAddrStatus('❌ PIN must be 6 digits', 'var(--danger)'); return;
  }

  var addressText = flat + ', ' + street;
  if (landmark) addressText += '\nNear: ' + landmark;
  addressText += '\n' + city + ', ' + state + ' - ' + pin;
  if (phone)    addressText += '\nPhone: ' + phone;

  showAddrStatus('⏳ Saving…', 'var(--muted)');

  var params = new URLSearchParams();
  params.append('action', 'add');
  params.append('ajax',   '1');
  params.append('label',       label);
  params.append('addressText', addressText);

  fetch('address', {
    method:  'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body:    params.toString()
  })
  .then(function(r) { return r.text(); })
  .then(function(text) {
    var data;
    try { data = JSON.parse(text); } catch(e) { throw new Error('Invalid response'); }
    if (data.success) {
      showAddrStatus('✅ Saved! Click "Use This Address" to apply.', 'var(--success)');
      modalSelAddr = addressText;
      addAddrToList(data.id || ('new_' + Date.now()), label, addressText);
    } else {
      showAddrStatus('❌ ' + (data.message || 'Failed to save'), 'var(--danger)');
    }
  })
  .catch(function(err) { showAddrStatus('❌ ' + err.message, 'var(--danger)'); });
}

function addAddrToList(id, label, text) {
  var list = document.getElementById('addrList');
  if (!list) {
    list = document.createElement('ul');
    list.className = 'addr-list';
    list.id = 'addrList';
    var addSec = document.querySelector('.addr-add-sec');
    addSec.parentNode.insertBefore(list, addSec);
    var noMsg = document.querySelector('.no-addr-msg');
    if (noMsg) noMsg.remove();
  }
  // Deselect all, then mark new one as sel
  list.querySelectorAll('.addr-item').forEach(function(li) { li.classList.remove('sel'); });
  var li = document.createElement('li');
  li.className = 'addr-item sel';
  li.id = 'addr-item-' + id;
  // Escape newlines for the onclick attribute
  var safeText = text.replace(/\n/g, '\\n').replace(/'/g, "\\'");
  li.setAttribute('onclick', "selectAddr('" + id + "', '" + safeText + "')");
  li.innerHTML =
    '<div class="addr-radio"></div>' +
    '<div style="flex:1;">' +
      '<div class="addr-info-lbl">' + label + '</div>' +
      '<div class="addr-info-txt">' + text.replace(/\n/g, '<br>') + '</div>' +
    '</div>';
  list.appendChild(li);
}

function showAddrStatus(msg, color) {
  var el = document.getElementById('addrSaveStatus');
  el.style.display = 'block';
  el.style.color   = color;
  el.textContent   = msg;
}

document.getElementById('addrModalBg').addEventListener('click', function(e) {
  if (e.target === this) closeAddrModal();
});

// ──────────────────────────────────────────────────────────────────────────────
// DELIVERY CHARGE
// ──────────────────────────────────────────────────────────────────────────────
function fetchCharge() {
  var city = document.getElementById('cust_city').value.trim();
  if (!city || city === lastCity) return;
  lastCity = city;
  var addr  = document.getElementById('cust_addr').value.trim();
  var state = document.getElementById('cust_city').dataset.state || '';
  var cityQ = state ? (city + ', ' + state) : city;

  document.getElementById('citySpinner').style.display = 'inline';
  document.getElementById('dBanner').className = 'dbanner loading';
  document.getElementById('dAmount').innerHTML = '<span class="spinner sp-sm"></span> Calculating…';
  document.getElementById('dDist').textContent = '';

  fetch('deliveryCharge?city=' + encodeURIComponent(cityQ) + '&address=' + encodeURIComponent(addr))
    .then(function(r){ return r.json(); })
    .then(function(d){
      document.getElementById('citySpinner').style.display='none';
      if (d.success) applyCharge(d.charge, d.distanceKm, d.lat||0, d.lon||0, d.fallback||false);
      else dErr(d.error || 'Could not calculate');
    })
    .catch(function(){
      document.getElementById('citySpinner').style.display='none';
      dErr('Network error');
    });
}
function dErr(msg) {
  document.getElementById('dBanner').className='dbanner error';
  document.getElementById('dAmount').textContent=msg;
  document.getElementById('dDist').textContent='Check city name';
}
function applyCharge(c, dk, lat, lng, fallback) {
  charge=c; distKm=dk; cLat=lat; cLng=lng;
  var grand = SUBTOTAL + c;
  document.getElementById('summDelivery').innerHTML = c===0
    ? '<span style="color:var(--green);font-weight:700">FREE <span class="free-tag">Free</span></span>'
    : '<span style="color:var(--gold);font-weight:700">₹'+c+'</span>';
  document.getElementById('summGrand').textContent = '₹'+grand.toFixed(2);
  var b  = document.getElementById('dBanner');
  b.className = 'dbanner '+(c===0?'free':'paid');
  var am = document.getElementById('dAmount');
  am.style.color = c===0 ? 'var(--green)' : 'var(--gold)';
  am.textContent = c===0 ? 'Free Delivery! 🎉' : '₹'+c+' delivery charge';
  document.getElementById('dDist').textContent =
    (fallback?'~':'')+dk+' km from store'+(fallback?' (est.)':'');
  buildTiers(c);
  if (walletPayEnabled) updateWalletCalc();
  else updatePayButton();
}
function buildTiers(ac) {
  var tb = document.getElementById('tierBody');
  tb.innerHTML='';
  var prev=0;
  TIERS.forEach(function(t,i){
    var tr=document.createElement('tr');
    var range = i===0 ? 'Up to '+t.maxKm+' km'
              : i===TIERS.length-1 ? 'Above '+prev+' km'
              : prev+' – '+t.maxKm+' km';
    var ch = t.charge===0
      ? '<span style="color:var(--green)">FREE</span>'
      : '₹'+t.charge;
    tr.innerHTML='<td>'+range+'</td><td>'+ch+'</td>';
    if (t.charge===ac) tr.classList.add('active-tier');
    tb.appendChild(tr);
    prev=t.maxKm;
  });
}
buildTiers(-1);

// ──────────────────────────────────────────────────────────────────────────────
// WALLET
// ──────────────────────────────────────────────────────────────────────────────
function toggleWalletPay() {
  walletPayEnabled = !walletPayEnabled;
  var sec  = document.getElementById('walletPaySection');
  var icon = document.getElementById('walletToggleIcon');
  if (walletPayEnabled) {
    sec.style.display='block'; icon.textContent='☑ Using'; icon.style.color='#fde68a';
    updateWalletCalc();
  } else {
    sec.style.display='none'; icon.textContent='☐ Use'; icon.style.color='#fff';
    walletUseAmt=0; updatePayButton();
  }
}
function updateWalletCalc() {
  var input = document.getElementById('walletUseAmount');
  var raw   = parseFloat(input.value)||0;
  var grand = SUBTOTAL+charge;
  raw = Math.min(raw, WALLET_BALANCE, grand); raw = Math.max(raw,0);
  input.value=raw.toFixed(2); walletUseAmt=raw;
  var remaining=grand-raw;
  document.getElementById('walletCalcBox').innerHTML =
    '<div>Grand total: <strong>₹'+grand.toFixed(2)+'</strong></div>'+
    '<div>Wallet: <strong style="color:var(--purple)">- ₹'+raw.toFixed(2)+'</strong></div>'+
    '<div style="border-top:1px solid #c4b5fd;margin-top:5px;padding-top:5px">'+
      'Remaining: <strong style="color:'+(remaining<=0?'var(--green)':'var(--primary)')+'">₹'+remaining.toFixed(2)+'</strong>'+
      (remaining<=0?' 🎉 Fully covered!':'')+
    '</div>';
  updatePayButton();
}
function updatePayButton() {
  var grand     = SUBTOTAL+charge;
  var remaining = walletPayEnabled ? Math.max(grand-walletUseAmt,0) : grand;
  var pmSec = document.getElementById('payMethodSection');
  if (pmSec) pmSec.style.display=(remaining<=0.009)?'none':'block';
  var btn=document.getElementById('btnPay');
  if (remaining<=0.009) {
    btn.innerHTML='💳 Complete with Wallet — ₹0.00';
  } else {
    btn.innerHTML='<span class="spinner" id="paySpinner" style="display:none"></span>Pay ₹<span id="btnTotal">'+remaining.toFixed(2)+'</span>';
  }
}
function resetPayBtn() {
  var btn=document.getElementById('btnPay'); btn.disabled=false; updatePayButton();
}
async function deductWallet(amount) {
  try {
    var params=new URLSearchParams();
    params.append('action','deduct'); params.append('amount',amount.toFixed(2));
    params.append('remark','Used for purchase');
    var controller=new AbortController();
    var timeout=setTimeout(function(){controller.abort();},10000);
    var res=await fetch('wallet',{method:'POST',
      headers:{'Content-Type':'application/x-www-form-urlencoded'},
      body:params.toString(),signal:controller.signal});
    clearTimeout(timeout);
    var data;
    try{data=JSON.parse(await res.text());}catch(e){alert('Wallet server error');return false;}
    if(!data.success){alert('Wallet deduction failed: '+(data.error||''));return false;}
    return true;
  } catch(e){
    if(e.name==='AbortError') alert('Wallet request timed out.');
    else alert('Network error: '+e.message);
    return false;
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// PAYMENT
// ──────────────────────────────────────────────────────────────────────────────
function selPay(el,m) {
  document.querySelectorAll('.pay-opt').forEach(function(o){o.classList.remove('sel');});
  el.classList.add('sel'); selMethod=m;
}
function validate() {
  var n=document.getElementById('cust_name').value.trim();
  var p=document.getElementById('cust_phone').value.trim();
  var c=document.getElementById('cust_city').value.trim();
  var a=document.getElementById('cust_addr').value.trim();
  if(!n||!p||!c||!a){alert('Please fill all delivery details.');return false;}
  if(!/^\d{10}$/.test(p)){alert('Enter a valid 10-digit phone number.');return false;}
  return true;
}
function fillAndSubmit(pid,oid,sig,pm,action,walletAmt) {
  document.getElementById('fPid').value   = pid;
  document.getElementById('fOid').value   = oid;
  document.getElementById('fSig').value   = sig;
  document.getElementById('fPM').value    = pm;
  document.getElementById('fAddr').value  = document.getElementById('cust_addr').value.trim();
  document.getElementById('fCity').value  = document.getElementById('cust_city').value.trim();
  document.getElementById('fPhone').value = document.getElementById('cust_phone').value.trim();
  document.getElementById('fNotes').value = document.getElementById('cust_notes').value.trim();
  document.getElementById('fWalletAmt').value = (walletAmt||0).toFixed(2);
  document.getElementById('payForm').action = action;
  document.getElementById('payForm').submit();
}
async function initPay() {
  if (!validate()) return;
  var btn=document.getElementById('btnPay'); btn.disabled=true;
  var sp=document.getElementById('paySpinner'); if(sp) sp.style.display='inline-block';

  try {
    // Fetch delivery if not yet done
    if (distKm===0) {
      var city=document.getElementById('cust_city').value.trim();
      var addr=document.getElementById('cust_addr').value.trim();
      if (city) {
        await new Promise(function(res){
          fetch('deliveryCharge?city='+encodeURIComponent(city)+'&address='+encodeURIComponent(addr))
            .then(function(r){return r.json();})
            .then(function(d){if(d.success)applyCharge(d.charge,d.distanceKm,d.lat||0,d.lon||0,d.fallback||false);res();})
            .catch(function(){res();});
        });
      }
    }
    // Save delivery server-side
    await fetch('razorpay?action=saveDelivery',{
      method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'},
      body:'deliveryCharge='+charge+'&distanceKm='+distKm+'&customerLat='+cLat+'&customerLng='+cLng
    });

    var grand     = SUBTOTAL+charge;
    var remaining = walletPayEnabled ? Math.max(grand-walletUseAmt,0) : grand;

    // Full wallet coverage
    if (walletPayEnabled && remaining<=0.009) {
      var ok=await deductWallet(grand); if(!ok){resetPayBtn();return;}
      fillAndSubmit('WALLET_'+Date.now(),'WALLET_ORDER','WALLET_NA','WALLET','razorpay?action=cod',grand);
      return;
    }
    // Partial wallet
    if (walletPayEnabled && walletUseAmt>0) {
      var ok=await deductWallet(walletUseAmt); if(!ok){resetPayBtn();return;}
    }
    document.getElementById('fWalletAmt').value=walletPayEnabled?walletUseAmt.toFixed(2):'0';

    // COD
    if (selMethod==='COD') {
      fillAndSubmit('COD_'+Date.now(),'COD_ORDER','COD_NA','COD','razorpay?action=cod',0);
      return;
    }
    // Razorpay
    var res=await fetch('razorpay?action=create');
    var rawText=await res.text();
    var data;
    try{data=JSON.parse(rawText);}catch(e){throw new Error('Server returned non-JSON (HTTP '+res.status+'). Check session /login. Details: '+rawText.substring(0,120));}
    
    if(!data.rzp_order_id) throw new Error(data.error||'Could not create order');

    new Razorpay({
      key:data.key_id, amount: data.amount,
      currency:data.currency, order_id:data.rzp_order_id,
      name:'BillSync / SIBS', description:'Order payment',
      prefill:{name:document.getElementById('cust_name').value.trim(),
               email:EMAIL, contact:document.getElementById('cust_phone').value.trim()},
      theme:{color:'#0a7e74'},
      modal:{ondismiss:function(){resetPayBtn();}},
      handler:function(r){
        fillAndSubmit(r.razorpay_payment_id,r.razorpay_order_id,r.razorpay_signature,
          selMethod,'razorpay?action=verify',walletPayEnabled?walletUseAmt:0);
      }
    }).open();
  } catch(e) {
    alert('Payment error: '+e.message); resetPayBtn();
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// REFUND / REPLACEMENT MODAL
// ──────────────────────────────────────────────────────────────────────────────
/*
  Usage: openRefundModal(billId, [
    { id: 1, productName: 'Rice', qty: 2, lineTotal: 100.00 },
    ...
  ])
  Call this from myOrders.jsp like:
  <button onclick="openRefundModal(${bill.billId}, JSON.parse('${itemsJson}'))">Request Refund</button>
*/
function openRefundModal(billId, items) {
  document.getElementById('refundBillId').value = billId;
  document.getElementById('refundStatus').style.display='none';

  var ul = document.getElementById('refundItemList');
  ul.innerHTML = '';
  items.forEach(function(item) {
    var li = document.createElement('li');
    li.className = 'item-check-row';
    li.id = 'ril-' + item.id;
    li.innerHTML =
      '<input type="checkbox" id="chk-'+item.id+'" value="'+item.id+'" onchange="toggleItemRow('+item.id+')">'+
      '<div class="item-check-info">'+
        '<div class="item-check-name">'+escHtml(item.productName)+'</div>'+
        '<div class="item-check-meta">Ordered: '+item.qty+' unit(s) · ₹'+parseFloat(item.lineTotal).toFixed(2)+'</div>'+
        '<div class="qty-partial-row" id="partial-'+item.id+'" style="display:none">'+
          '<label style="font-size:.74rem;color:var(--muted)">Qty to return:</label>'+
          '<input type="number" class="qty-partial-input" id="pqty-'+item.id+'"'+
            ' min="1" max="'+item.qty+'" value="'+item.qty+'" placeholder="'+item.qty+'">'+
          '<span style="font-size:.72rem;color:var(--muted)">of '+item.qty+'</span>'+
        '</div>'+
      '</div>';
    li.addEventListener('click', function(e) {
      if (e.target.tagName === 'INPUT') return;
      var chk = document.getElementById('chk-' + item.id);
      chk.checked = !chk.checked;
      toggleItemRow(item.id);
    });
    ul.appendChild(li);
  });

  selectReqType('REFUND');
  selectDest('wallet');
  document.getElementById('refundModalBg').classList.add('open');
}
function closeRefundModal() {
  document.getElementById('refundModalBg').classList.remove('open');
}
function toggleItemRow(itemId) {
  var chk     = document.getElementById('chk-' + itemId);
  var row     = document.getElementById('ril-' + itemId);
  var partial = document.getElementById('partial-' + itemId);
  if (chk.checked) {
    row.classList.add('sel');
    partial.style.display = 'flex';
  } else {
    row.classList.remove('sel');
    partial.style.display = 'none';
  }
}
function selectReqType(type) {
  refundReqType = type;
  ['REFUND','REPLACEMENT'].forEach(function(t){
    document.getElementById('rt-'+t).classList.toggle('sel', t===type);
  });
  // Hide refund destination if replacement
  document.getElementById('refundDestSection').style.display =
    (type==='REPLACEMENT') ? 'none' : 'block';
}
function selectDest(dest) {
  refundDest = dest;
  ['wallet','bank'].forEach(function(d){
    document.getElementById('dest-'+d).classList.toggle('sel', d===dest);
  });
}
function submitRefundRequest() {
  var billId  = document.getElementById('refundBillId').value;
  var reason  = document.getElementById('refundReason').value.trim();
  var checked = document.querySelectorAll('#refundItemList input[type=checkbox]:checked');

  if (checked.length === 0) {
    showRefundStatus('❌ Select at least one item.','var(--red)'); return;
  }
  if (!reason) {
    showRefundStatus('❌ Please provide a reason.','var(--red)'); return;
  }

  // Build form data
  var params = new URLSearchParams();
  params.append('action', 'submitItems');
  params.append('billId', billId);
  params.append('requestType', refundReqType);
  if (refundReqType === 'REFUND') params.append('refundDest', refundDest);
  params.append('reason', reason);

  var totalRefund = 0;
  checked.forEach(function(chk) {
    var itemId = chk.value;
    // Use partial qty if entered
    var pqtyEl = document.getElementById('pqty-' + itemId);
    if (pqtyEl && pqtyEl.value) {
      params.append('itemIds', itemId);
      params.append('itemQtys[' + itemId + ']', pqtyEl.value);
    } else {
      params.append('itemIds', itemId);
    }
  });

  showRefundStatus('⏳ Submitting…','var(--muted)');

  fetch('orderItemRequest', {
    method: 'POST',
    headers: {'Content-Type':'application/x-www-form-urlencoded'},
    body: params.toString()
  })
  .then(function(r) {
    // servlet does sendRedirect so we check status
    if (r.ok || r.redirected) {
      showRefundStatus('✅ Request submitted! Redirecting…','var(--green)');
      setTimeout(function(){ window.location.href='myOrders.jsp'; }, 1200);
    } else {
      showRefundStatus('❌ Submission failed. Please try again.','var(--red)');
    }
  })
  .catch(function(err) { showRefundStatus('❌ ' + err.message, 'var(--red)'); });
}
function showRefundStatus(msg, color) {
  var el = document.getElementById('refundStatus');
  el.style.display='block'; el.style.color=color; el.textContent=msg;
}
function escHtml(s) {
  return (s||'').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

document.getElementById('refundModalBg').addEventListener('click', function(e) {
  if (e.target === this) closeRefundModal();
});

// ──────────────────────────────────────────────────────────────────────────────
// PAGE INIT
// ──────────────────────────────────────────────────────────────────────────────
window.addEventListener('load', function() {
  var p = new URLSearchParams(window.location.search);
  var m = p.get('msg');
  var openModal = p.get('openModal');

  if      (m==='added')      showToast('✅ Item added to cart!','toast-success');
  else if (m==='buynow')     showToast('⚡ Item ready — review & proceed!','toast-info');
  else if (m==='removed')    showToast('🗑 Item removed from cart.','toast-info');
  else if (m==='cleared')    showToast('🗑 Cart cleared.','toast-info');
  else if (m==='empty_cart') showToast('⚠ Your cart is empty!','toast-error');
  else if (m==='bill_error') showToast('❌ Bill creation failed.','toast-error');

  if (openModal === '1') {
    setTimeout(function() { openAddrModal(); }, 300);
  }

  // Auto-fetch delivery if city is already set
  var cityEl = document.getElementById('cust_city');
  if (cityEl && cityEl.value.trim()) fetchCharge();
});
</script>
</body>
</html>
