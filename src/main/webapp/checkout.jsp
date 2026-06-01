<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.servlet.WalletServlet" %>
<%@ page import="com.sibs.model.CartItem, com.sibs.dao.DeliveryChargeUtil, com.sibs.dao.AddressDAO, com.sibs.model.CustomerAddress, java.util.List, java.math.BigDecimal" %>
<%
    HttpSession sess = request.getSession(false);
    Integer customerId = (sess != null) ? (Integer) sess.getAttribute("customerId") : null;
    if (customerId == null) { response.sendRedirect("login.jsp?msg=session_expired"); return; }

    @SuppressWarnings("unchecked")
    List<CartItem> items = (List<CartItem>) session.getAttribute("checkoutItems");
    BigDecimal subtotal  = (BigDecimal) session.getAttribute("cartTotal");

    if (items == null || items.isEmpty()) { response.sendRedirect("viewCart.jsp?msg=empty_cart"); return; }
    if (subtotal == null) {
        subtotal = BigDecimal.ZERO;
        for (CartItem ci : items)
            subtotal = subtotal.add(BigDecimal.valueOf(ci.getPrice() * ci.getQty()));
    }

    String customerName  = (String) session.getAttribute("fullName");
    String customerPhone = (String) session.getAttribute("phone");
    String customerEmail = (String) session.getAttribute("email");
    String customerAddr  = (String) session.getAttribute("address");
    String customerCity  = (String) session.getAttribute("city");
    if (customerName  == null) customerName  = "";
    if (customerPhone == null) customerPhone = "";
    if (customerEmail == null) customerEmail = "";
    if (customerAddr  == null) customerAddr  = "";
    if (customerCity  == null) customerCity  = "";

    String shippingAddress = (String) session.getAttribute("shippingAddress");
    boolean hasShipping = shippingAddress != null && !shippingAddress.trim().isEmpty();

    if (hasShipping) {
        customerAddr = shippingAddress;
        if (customerCity.isEmpty()) {
            for (String line : shippingAddress.split("\n")) {
                String t = line.trim();
                if (t.matches(".*,\\s*[A-Za-z ]+\\s*-\\s*\\d{6}.*")) {
                    customerCity = t.split(",")[0].trim();
                    break;
                }
            }
        }
        if (customerPhone.isEmpty()) {
            for (String line : shippingAddress.split("\n")) {
                String t = line.trim();
                if (t.toLowerCase().startsWith("phone:")) {
                    customerPhone = t.replaceFirst("(?i)phone:\\s*", "").trim();
                    break;
                }
            }
        }
    }

    AddressDAO addressDAO = new AddressDAO();
    List<CustomerAddress> savedAddresses = addressDAO.getAddresses(customerId);

    String paymentError = (String) session.getAttribute("paymentError");
    if (paymentError != null) session.removeAttribute("paymentError");

    String rzpKeyId = "rzp_test_SsFXlDZxUx9KqR";

    double walletBalance = WalletServlet.getBalance(customerId);
    String walletBalStr  = String.format("%.2f", walletBalance);

    String tierJson    = DeliveryChargeUtil.getTierTableJson();
    String subtotalStr = subtotal.toPlainString();

    String jsAddr = customerAddr.replace("\\","\\\\").replace("'","\\'").replace("\n","\\n").replace("\r","");
    String jsCity = customerCity.replace("\\","\\\\").replace("'","\\'");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Checkout — BillSync</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600&family=Playfair+Display:wght@600&display=swap" rel="stylesheet">
<style>
:root{--teal:#0a7e74;--gold:#a07000;--dark:#f4f6f5;--card:#ffffff;--border:#dde8e6;--text:#1a2e2c;--muted:#5a7a77;--success:#1a8a45;--danger:#c0392b;}
*{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--dark);color:var(--text);font-family:'DM Sans',sans-serif;min-height:100vh;}
header{background:var(--teal);padding:14px 28px;display:flex;align-items:center;justify-content:space-between;}
header h1{font-family:'Playfair Display',serif;color:#fff;font-size:1.35rem;}
.container{max-width:1080px;margin:0 auto;padding:26px 18px;display:grid;grid-template-columns:1fr 390px;gap:22px;}
@media(max-width:800px){.container{grid-template-columns:1fr;}}
.card{background:var(--card);border:1px solid var(--border);border-radius:12px;padding:20px;margin-bottom:16px;}
.card h2{font-family:'Playfair Display',serif;color:var(--teal);font-size:1.05rem;margin-bottom:15px;}
.fg{margin-bottom:12px;}
.fg label{display:block;font-size:.74rem;color:var(--muted);margin-bottom:4px;text-transform:uppercase;letter-spacing:.05em;}
.fg input,.fg textarea,.fg select{width:100%;background:#f0f5f4;border:1px solid var(--border);border-radius:8px;color:var(--text);padding:9px 12px;font-family:'DM Sans',sans-serif;font-size:.88rem;transition:border-color .2s;}
.fg input:focus,.fg textarea:focus{outline:none;border-color:var(--teal);}
.row2{display:grid;grid-template-columns:1fr 1fr;gap:10px;}
.pay-opts{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:15px;}
.pay-opt{background:#f0f5f4;border:2px solid var(--border);border-radius:9px;padding:11px 8px;cursor:pointer;text-align:center;transition:.2s;}
.pay-opt:hover{border-color:var(--teal);}
.pay-opt.sel{border-color:var(--teal);background:#e0f0ee;}
.pay-opt .icon{font-size:1.25rem;display:block;margin-bottom:3px;}
.pay-opt .lbl{font-size:.76rem;font-weight:500;color:var(--text);}
.btn-pay{width:100%;padding:13px;background:var(--teal);color:#fff;font-size:.93rem;font-weight:700;border:none;border-radius:9px;cursor:pointer;transition:opacity .2s;}
.btn-pay:hover{opacity:.88;}
.btn-pay:disabled{opacity:.45;cursor:not-allowed;}
.price-row{display:flex;justify-content:space-between;padding:7px 0;border-bottom:1px solid var(--border);font-size:.88rem;color:var(--text);}
.price-row:last-of-type{border-bottom:none;}
.price-row.grand{padding-top:11px;border-top:2px solid var(--teal);border-bottom:none;margin-top:3px;}
.price-row.grand .gl{font-size:.92rem;font-weight:700;color:var(--text);}
.price-row.grand .gv{font-size:1.15rem;font-weight:700;color:var(--teal);}
.item-row{display:flex;justify-content:space-between;align-items:flex-start;padding:8px 0;border-bottom:1px solid var(--border);font-size:.86rem;color:var(--text);}
.item-row:last-of-type{border-bottom:none;}
.iqty{color:var(--muted);margin:0 10px;font-size:.8rem;}
.isub{font-weight:600;color:var(--teal);white-space:nowrap;}
.dbanner{border-radius:9px;padding:12px 13px;margin:11px 0;display:flex;align-items:flex-start;gap:10px;border:1px solid var(--border);transition:all .3s;}
.dbanner.free{background:#e6f5ec;border-color:#a8d5b5;}
.dbanner.paid{background:#fdf8e6;border-color:#d4b800;}
.dbanner.loading{background:#f4f6f5;}
.dbanner.error{background:#fdf0ee;border-color:#e8b4ad;}
.d-amount{font-size:.95rem;font-weight:700;color:var(--text);}
.d-dist{font-size:.74rem;color:var(--muted);margin-top:2px;}
.tier-toggle{color:var(--teal);font-size:.76rem;cursor:pointer;background:none;border:none;padding:4px 0;text-decoration:underline;display:block;margin-top:5px;}
.tier-table{width:100%;border-collapse:collapse;font-size:.78rem;margin-top:6px;}
.tier-table th{padding:5px 8px;border-bottom:1px solid var(--border);color:var(--muted);text-align:left;font-size:.68rem;text-transform:uppercase;}
.tier-table td{padding:5px 8px;border-bottom:1px solid #e8eeec;color:var(--text);}
.tier-table tr.active-tier td{background:#e0f0ee;color:var(--teal);font-weight:600;}
.tier-table td:last-child{text-align:right;font-weight:600;}
.spinner{display:inline-block;width:13px;height:13px;border:2px solid var(--teal);border-top-color:transparent;border-radius:50%;animation:spin .7s linear infinite;vertical-align:middle;margin-right:5px;}
.sp-sm{width:11px;height:11px;border-color:var(--muted);border-top-color:var(--teal);}
@keyframes spin{to{transform:rotate(360deg)}}
.alert{padding:11px 14px;border-radius:8px;margin-bottom:12px;font-size:.86rem;}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010;}
.free-tag{background:#e6f5ec;color:var(--success);font-size:.68rem;padding:2px 7px;border-radius:9px;margin-left:4px;}
.chosen-addr-box{background:#e8f5f3;border:1.5px solid var(--teal);border-radius:10px;padding:13px 15px;margin-bottom:14px;position:relative;}
.chosen-addr-label{font-size:.68rem;text-transform:uppercase;letter-spacing:.07em;color:var(--teal);font-weight:700;margin-bottom:5px;}
.chosen-addr-text{font-size:.85rem;color:var(--text);line-height:1.6;white-space:pre-line;padding-right:80px;}
.chosen-addr-change{position:absolute;top:12px;right:12px;background:transparent;border:1px solid var(--teal);color:var(--teal);border-radius:7px;padding:5px 11px;font-size:.73rem;font-weight:700;cursor:pointer;transition:.2s;}
.chosen-addr-change:hover{background:var(--teal);color:#fff;}
.addr-modal-bg{display:none;position:fixed;inset:0;background:rgba(0,0,0,0.45);z-index:9000;align-items:center;justify-content:center;}
.addr-modal-bg.open{display:flex;}
.addr-modal{background:#ffffff;border:1px solid var(--border);border-radius:14px;width:92%;max-width:520px;max-height:88vh;overflow-y:auto;box-shadow:0 24px 60px rgba(0,0,0,0.15);animation:addrPop .2s ease;}
@keyframes addrPop{from{opacity:0;transform:scale(0.96)}to{opacity:1;transform:scale(1)}}
.addr-modal-head{display:flex;align-items:center;justify-content:space-between;padding:15px 18px;border-bottom:1px solid var(--border);font-family:'Playfair Display',serif;color:var(--teal);font-size:.98rem;}
.addr-modal-close{background:none;border:none;color:var(--muted);font-size:1.5rem;cursor:pointer;line-height:1;}
.addr-modal-close:hover{color:var(--danger);}
.addr-modal-body{padding:15px 18px;}
.addr-list{list-style:none;display:flex;flex-direction:column;gap:9px;margin-bottom:14px;}
.addr-item{display:flex;align-items:flex-start;gap:10px;border:2px solid var(--border);border-radius:10px;padding:12px;cursor:pointer;transition:.15s;background:#fff;}
.addr-item:hover{border-color:var(--teal);}
.addr-item.sel{border-color:var(--teal);background:#e8f5f3;}
.addr-radio{width:16px;height:16px;border:2px solid var(--muted);border-radius:50%;flex-shrink:0;margin-top:3px;display:flex;align-items:center;justify-content:center;}
.addr-item.sel .addr-radio{border-color:var(--teal);}
.addr-item.sel .addr-radio::after{content:'';width:8px;height:8px;background:var(--teal);border-radius:50%;}
.addr-info-lbl{font-size:.72rem;font-weight:700;color:var(--text);text-transform:uppercase;letter-spacing:.04em;margin-bottom:3px;}
.addr-info-txt{font-size:.82rem;color:var(--muted);line-height:1.5;}
.addr-default-badge{font-size:.63rem;font-weight:700;background:#e6f5ec;color:var(--success);border:1px solid #a8d5b5;border-radius:8px;padding:.1rem .45rem;margin-left:.35rem;vertical-align:middle;}
.addr-add-sec{background:#f4f6f5;border:1.5px dashed var(--border);border-radius:10px;padding:14px;margin-top:4px;}
.addr-add-title{font-size:.72rem;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.05em;margin-bottom:10px;}
.addr-form-grid{display:grid;grid-template-columns:1fr 1fr;gap:9px;}
.aff{margin-bottom:0;}
.aff.full{grid-column:1/-1;}
.aff label{font-size:.69rem;color:var(--muted);display:block;margin-bottom:3px;text-transform:uppercase;letter-spacing:.04em;}
.aff input,.aff select{width:100%;background:#fff;border:1px solid var(--border);border-radius:7px;color:var(--text);padding:7px 10px;font-family:'DM Sans',sans-serif;font-size:.83rem;}
.aff input:focus,.aff select:focus{outline:none;border-color:var(--teal);}
.addr-save-btn{margin-top:11px;width:100%;padding:9px;background:var(--teal);color:#fff;border:none;border-radius:8px;font-weight:700;font-size:.84rem;cursor:pointer;transition:opacity .2s;}
.addr-save-btn:hover{opacity:.88;}
.addr-modal-footer{padding:13px 18px;border-top:1px solid var(--border);display:flex;gap:9px;justify-content:flex-end;}
.addr-btn-confirm{padding:9px 20px;background:var(--teal);color:#fff;border:none;border-radius:9px;font-weight:700;font-size:.88rem;cursor:pointer;transition:opacity .2s;}
.addr-btn-confirm:hover{opacity:.88;}
.addr-btn-cancel{padding:9px 16px;background:transparent;border:1.5px solid var(--border);border-radius:9px;color:var(--muted);cursor:pointer;font-size:.88rem;transition:border-color .2s;}
.addr-btn-cancel:hover{border-color:var(--teal);color:var(--text);}
.no-addr-msg{color:var(--muted);font-size:.83rem;font-style:italic;padding:.4rem 0 .8rem;}
</style>
</head>
<body>
<header>
    <h1>BillSync — Checkout</h1>
    <a href="viewCart.jsp" style="color:#fff;font-size:.86rem;">← Back to Cart</a>
</header>

<div class="container">
<div>
    <% if (paymentError != null) { %>
    <div class="alert alert-danger"><%= paymentError %></div>
    <% } %>

    <!-- ══ DELIVERY DETAILS ══════════════════════════════════════════════ -->
    <div class="card">
        <h2>Delivery Details</h2>

        <div class="chosen-addr-box">
            <div class="chosen-addr-label">📍 Delivering to</div>
            <div class="chosen-addr-text" id="chosenAddrDisplay"><%= customerAddr.isEmpty() ? "No address selected yet." : customerAddr %></div>
            <button class="chosen-addr-change" onclick="openAddrModal()">✏️ Change</button>
        </div>

        <div class="fg"><label>Full Name</label><input type="text" id="cust_name" value="<%= customerName %>" placeholder="Your full name" required></div>
        <div class="row2">
            <div class="fg"><label>Phone</label><input type="text" id="cust_phone" value="<%= customerPhone %>" placeholder="10-digit mobile" required></div>
            <div class="fg">
                <label>City &nbsp;<span id="citySpinner" style="display:none;"><span class="spinner sp-sm"></span></span></label>
                <input type="text" id="cust_city" value="<%= customerCity %>" placeholder="Your city" required
                    oninput="clearTimeout(ft);ft=setTimeout(fetchCharge,800)" onblur="fetchCharge()">
            </div>
        </div>
        <div class="fg">
            <label>Delivery Address</label>
            <textarea id="cust_addr" rows="4" placeholder="House/Flat no, Street, Area" onblur="fetchCharge()"><%= customerAddr %></textarea>
        </div>
        <div class="fg"><label>Notes (optional)</label><input type="text" id="cust_notes" placeholder="e.g. Leave at door"></div>
    </div>

    <!-- ══ PAYMENT METHOD ════════════════════════════════════════════════ -->
    <div class="card">
        <h2>Payment Method</h2>

        <% if (walletBalance > 0) { %>
        <div id="walletBanner"
             style="background:linear-gradient(135deg,#7c3aed,#5b21b6);border-radius:10px;
                    padding:14px 16px;margin-bottom:14px;display:flex;align-items:center;
                    gap:12px;cursor:pointer;"
             onclick="toggleWalletPay()">
            <div style="font-size:1.4rem;">💳</div>
            <div style="flex:1;">
                <div style="font-size:.72rem;font-weight:700;text-transform:uppercase;
                     letter-spacing:.08em;color:rgba(255,255,255,.7);margin-bottom:2px;">
                    Wallet Balance Available
                </div>
                <div style="font-size:1.2rem;font-weight:800;color:#fff;">
                    ₹<%= walletBalStr %>
                </div>
            </div>
            <div id="walletToggleIcon" style="color:#fff;font-size:1.1rem;">☐ Use</div>
        </div>

        <div id="walletPaySection"
             style="display:none;background:#f5f3ff;border:1.5px solid #c4b5fd;
                    border-radius:10px;padding:14px 16px;margin-bottom:14px;">
            <div style="font-size:.82rem;font-weight:700;color:#5b21b6;margin-bottom:10px;">
                💳 Pay with Wallet
            </div>
            <div style="display:flex;align-items:center;gap:10px;margin-bottom:10px;">
                <label style="font-size:.8rem;color:#374151;white-space:nowrap;">Amount to use:</label>
                <input type="number" id="walletUseAmount"
                    min="0" max="<%= walletBalStr %>" step="0.01"
                    value="<%= walletBalStr %>"
                    style="width:120px;padding:6px 10px;border:1.5px solid #c4b5fd;
                           border-radius:7px;font-size:.9rem;outline:none;"
                    oninput="updateWalletCalc()">
                <span style="font-size:.78rem;color:#5b21b6;">
                    of ₹<%= walletBalStr %> available
                </span>
            </div>
            <div id="walletCalcBox" style="font-size:.84rem;color:#374151;line-height:1.8;"></div>
        </div>
        <% } %>

        <div id="payMethodSection">
            <div class="pay-opts">
                <div class="pay-opt sel" onclick="selPay(this,'UPI')"><span class="icon">📱</span><span class="lbl">UPI</span></div>
                <div class="pay-opt"    onclick="selPay(this,'NETBANKING')"><span class="icon">🏦</span><span class="lbl">Net Banking</span></div>
                <div class="pay-opt"    onclick="selPay(this,'CARD')"><span class="icon">💳</span><span class="lbl">Credit / Debit</span></div>
                <div class="pay-opt"    onclick="selPay(this,'WALLET_THIRD')"><span class="icon">👛</span><span class="lbl">3rd Party Wallet</span></div>
                <div class="pay-opt"    onclick="selPay(this,'COD')" style="grid-column:span 2;"><span class="icon">💵</span><span class="lbl">Cash on Delivery</span></div>
            </div>
        </div>

        <button class="btn-pay" id="btnPay" onclick="initPay()">
            <span class="spinner" id="paySpinner" style="display:none;"></span>
            Pay ₹<span id="btnTotal"><%= subtotalStr %></span>
        </button>
    </div>
</div>

<!-- ══ RIGHT: ORDER SUMMARY ══════════════════════════════════════════════ -->
<div style="position:sticky;top:20px;height:fit-content;">
    <div class="card">
        <h2>Order Summary</h2>
        <% for (CartItem item : items) { double lt = item.getPrice() * item.getQty(); %>
        <div class="item-row">
            <span style="flex:1;"><%= item.getProductName() %></span>
            <span class="iqty">×<%= item.getQty() %></span>
            <span class="isub">₹<%= String.format("%.2f", lt) %></span>
        </div>
        <% } %>
        <div style="margin-top:12px;">
            <div class="price-row"><span>Items subtotal</span><span>₹<%= subtotalStr %></span></div>
            <div class="price-row"><span>Delivery</span><span id="summDelivery" style="color:var(--muted);font-size:.78rem;">Enter city →</span></div>
            <div class="price-row grand"><span class="gl">Grand Total</span><span class="gv" id="summGrand">₹<%= subtotalStr %></span></div>
        </div>
        <div class="dbanner loading" id="dBanner">
            <span style="font-size:1.2rem;flex-shrink:0;margin-top:2px;">🚚</span>
            <div style="flex:1;">
                <div class="d-amount" id="dAmount">Enter city to see delivery charge</div>
                <div class="d-dist"   id="dDist"></div>
            </div>
        </div>
        <button class="tier-toggle" onclick="var b=document.getElementById('tierBox');b.style.display=b.style.display==='block'?'none':'block'">View delivery tiers ▾</button>
        <div id="tierBox" style="display:none;">
            <table class="tier-table"><thead><tr><th>Distance</th><th>Charge</th></tr></thead><tbody id="tierBody"></tbody></table>
        </div>
        <p style="color:var(--muted);font-size:.71rem;margin-top:8px;">Distance measured from our store.</p>
    </div>
</div>
</div>

<!-- ══ HIDDEN PAYMENT FORM ═══════════════════════════════════════════════ -->
<form id="payForm" method="post" action="razorpay?action=verify" style="display:none;">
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

<!-- ══ CHANGE ADDRESS MODAL ══════════════════════════════════════════════ -->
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
               boolean isSelected = customerAddr.trim().equals(addr.getAddressText().trim()) || addr.isDefault();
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
        <div id="addrSaveStatus" style="font-size:.78rem;margin-top:6px;display:none;"></div>
      </div>
    </div>

    <div class="addr-modal-footer">
      <button class="addr-btn-cancel"  onclick="closeAddrModal()">Cancel</button>
      <button class="addr-btn-confirm" onclick="confirmAddrChange()">Use This Address →</button>
    </div>
  </div>
</div>

<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
<script>
// ── Page-level constants ──────────────────────────────────────────────────────
var SUBTOTAL = parseFloat('<%= subtotalStr %>');
var TIERS    = <%= tierJson %>;
var EMAIL    = '<%= customerEmail.replace("'","\\'") %>';

// ── State variables ───────────────────────────────────────────────────────────
var selMethod    = 'UPI';
var charge = 0, distKm = 0, cLat = 0, cLng = 0, ft = null, lastCity = '';
var modalSelAddr = '<%= jsAddr %>';

// ── Wallet globals ────────────────────────────────────────────────────────────
var WALLET_BALANCE   = parseFloat('<%= walletBalStr %>') || 0;
var walletPayEnabled = false;
var walletUseAmt     = 0;

// ── Helper: re-enable pay button ──────────────────────────────────────────────
function resetPayBtn() {
    var btn = document.getElementById('btnPay');
    btn.disabled = false;
    // Rebuild innerHTML safely (updatePayButton overwrites it)
    updatePayButton();
}

// ══════════════════════════════════════════════════════════════════════════════
// WALLET FUNCTIONS
// ══════════════════════════════════════════════════════════════════════════════
function toggleWalletPay() {
    walletPayEnabled = !walletPayEnabled;
    var sec  = document.getElementById('walletPaySection');
    var icon = document.getElementById('walletToggleIcon');
    if (walletPayEnabled) {
        sec.style.display = 'block';
        icon.textContent  = '☑ Using';
        icon.style.color  = '#fde68a';
        updateWalletCalc();
    } else {
        sec.style.display = 'none';
        icon.textContent  = '☐ Use';
        icon.style.color  = '#fff';
        walletUseAmt = 0;
        updatePayButton();
    }
}

function updateWalletCalc() {
    var input = document.getElementById('walletUseAmount');
    var raw   = parseFloat(input.value) || 0;
    var grand = SUBTOTAL + charge;
    raw = Math.min(raw, WALLET_BALANCE, grand);
    raw = Math.max(raw, 0);
    input.value  = raw.toFixed(2);
    walletUseAmt = raw;

    var remaining = grand - raw;
    document.getElementById('walletCalcBox').innerHTML =
        '<div>Grand total: <strong>₹' + grand.toFixed(2) + '</strong></div>' +
        '<div>Wallet deducted: <strong style="color:#5b21b6;">- ₹' + raw.toFixed(2) + '</strong></div>' +
        '<div style="border-top:1px solid #c4b5fd;margin-top:6px;padding-top:6px;">' +
            'Remaining to pay: <strong style="color:' +
            (remaining <= 0 ? 'var(--success)' : 'var(--teal)') + ';">' +
            '₹' + remaining.toFixed(2) + '</strong>' +
            (remaining <= 0 ? ' 🎉 Fully covered by wallet!' : '') +
        '</div>';
    updatePayButton();
}

function updatePayButton() {
    var grand     = SUBTOTAL + charge;
    var remaining = walletPayEnabled ? Math.max(grand - walletUseAmt, 0) : grand;

    var pmSec = document.getElementById('payMethodSection');
    if (pmSec) pmSec.style.display = (remaining <= 0.009) ? 'none' : 'block';

    var btn = document.getElementById('btnPay');
    if (remaining <= 0.009) {
        btn.innerHTML = '💳 Complete with Wallet — ₹0.00';
    } else {
        btn.innerHTML =
            '<span class="spinner" id="paySpinner" style="display:none;"></span>' +
            'Pay ₹<span id="btnTotal">' + remaining.toFixed(2) + '</span>';
    }
}

// ── Deduct wallet via servlet ─────────────────────────────────────────────────
async function deductWallet(amount) {
    try {
        var params = new URLSearchParams();
        params.append('action', 'deduct');
        params.append('amount', amount.toFixed(2));
        params.append('remark', 'Used for purchase');

        var controller = new AbortController();
        var timeout    = setTimeout(function() { controller.abort(); }, 10000);

        var res = await fetch('wallet', {
            method:  'POST',
            headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
            body:    params.toString(),
            signal:  controller.signal
        });
        clearTimeout(timeout);

        var rawText = await res.text();
        var data;
        try { data = JSON.parse(rawText); }
        catch(e) {
            alert('Wallet server returned invalid response:\n' + rawText);
            return false;
        }

        if (!data.success) {
            alert('Wallet deduction failed: ' + (data.error || JSON.stringify(data)));
            return false;
        }
        return true;

    } catch (e) {
        if (e.name === 'AbortError') {
            alert('Wallet request timed out. Check if WalletServlet is mapped in web.xml.');
        } else {
            alert('Network error: ' + e.message);
        }
        return false;
    }
}

// ── Fill & submit the hidden form ─────────────────────────────────────────────
function fillAndSubmit(pid, oid, sig, pm, action, walletAmt) {
    document.getElementById('fPid').value      = pid;
    document.getElementById('fOid').value      = oid;
    document.getElementById('fSig').value      = sig;
    document.getElementById('fPM').value       = pm;
    document.getElementById('fAddr').value     = document.getElementById('cust_addr').value.trim();
    document.getElementById('fCity').value     = document.getElementById('cust_city').value.trim();
    document.getElementById('fPhone').value    = document.getElementById('cust_phone').value.trim();
    document.getElementById('fNotes').value    = document.getElementById('cust_notes').value.trim();
    document.getElementById('fWalletAmt').value = (walletAmt || 0).toFixed(2);
    document.getElementById('payForm').action  = action;
    document.getElementById('payForm').submit();
}

// ══════════════════════════════════════════════════════════════════════════════
// DELIVERY TIER TABLE
// ══════════════════════════════════════════════════════════════════════════════
function buildTiers(ac) {
    var tb = document.getElementById('tierBody');
    tb.innerHTML = '';
    var prev = 0;
    TIERS.forEach(function(t, i) {
        var tr    = document.createElement('tr');
        var range = i === 0                  ? 'Up to ' + t.maxKm + ' km'
                  : i === TIERS.length - 1  ? 'Above ' + prev + ' km'
                  : prev + ' – ' + t.maxKm + ' km';
        var ch    = t.charge === 0
                  ? '<span style="color:var(--success)">FREE</span>'
                  : '₹' + t.charge;
        tr.innerHTML = '<td>' + range + '</td><td>' + ch + '</td>';
        if (t.charge === ac) tr.classList.add('active-tier');
        tb.appendChild(tr);
        prev = t.maxKm;
    });
}
buildTiers(-1);

// ══════════════════════════════════════════════════════════════════════════════
// DELIVERY CHARGE FETCH
// ══════════════════════════════════════════════════════════════════════════════
function fetchCharge() {
    var city = document.getElementById('cust_city').value.trim();
    if (!city || city === lastCity) return;
    lastCity = city;
    var addr  = document.getElementById('cust_addr').value.trim();
    var state = document.getElementById('cust_city').dataset.state || '';
    var cityQuery = state ? (city + ', ' + state) : city;

    document.getElementById('citySpinner').style.display = 'inline';
    document.getElementById('dBanner').className = 'dbanner loading';
    document.getElementById('dAmount').innerHTML = '<span class="spinner sp-sm"></span> Calculating…';
    document.getElementById('dDist').textContent = '';

    fetch('deliveryCharge?city=' + encodeURIComponent(cityQuery) + '&address=' + encodeURIComponent(addr))
        .then(function(r) { return r.json(); })
        .then(function(d) {
            document.getElementById('citySpinner').style.display = 'none';
            if (d.success) applyCharge(d.charge, d.distanceKm, d.lat || 0, d.lon || 0, d.fallback || false);
            else {
                document.getElementById('dBanner').className = 'dbanner error';
                document.getElementById('dAmount').textContent = d.error || 'Could not calculate';
                document.getElementById('dDist').textContent   = 'Check city name';
            }
        })
        .catch(function() {
            document.getElementById('citySpinner').style.display = 'none';
            document.getElementById('dBanner').className = 'dbanner error';
            document.getElementById('dAmount').textContent = 'Network error';
        });
}

function applyCharge(c, dk, lat, lng, fallback) {
    charge = c; distKm = dk; cLat = lat; cLng = lng;
    var grand = SUBTOTAL + c;
    document.getElementById('summDelivery').innerHTML = c === 0
        ? '<span style="color:var(--success);font-weight:700">FREE <span class="free-tag">Free</span></span>'
        : '<span style="color:var(--gold);font-weight:700">₹' + c + '</span>';
    document.getElementById('summGrand').textContent = '₹' + grand.toFixed(2);

    var b  = document.getElementById('dBanner');
    b.className = 'dbanner ' + (c === 0 ? 'free' : 'paid');
    var am = document.getElementById('dAmount');
    am.style.color  = c === 0 ? 'var(--success)' : 'var(--gold)';
    am.textContent  = c === 0 ? 'Free Delivery! 🎉' : '₹' + c + ' delivery charge';
    document.getElementById('dDist').textContent =
        (fallback ? '~' : '') + dk + ' km from store' + (fallback ? ' (est.)' : '');
    buildTiers(c);

    if (walletPayEnabled) updateWalletCalc();
    else updatePayButton();
}

// ══════════════════════════════════════════════════════════════════════════════
// PAYMENT METHOD SELECTION
// ══════════════════════════════════════════════════════════════════════════════
function selPay(el, m) {
    document.querySelectorAll('.pay-opt').forEach(function(o) { o.classList.remove('sel'); });
    el.classList.add('sel');
    selMethod = m;
}

// ══════════════════════════════════════════════════════════════════════════════
// ADDRESS MODAL
// ══════════════════════════════════════════════════════════════════════════════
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
 // ── FIX: works on both single-line and multi-line addresses ───────────────
 // Single-line example: "6-9-45/9, sai nagar Near: ration shop beside kukatpally,hyderabad, telangana - 500072 Phone: 6303111672"
 // Multi-line example:  "Flat 4B\nSai Nagar\nHyderabad, Telangana - 500072\nPhone: 9876543210"
 var city = '', state = '', phone = '';

 // Normalise to one comma-separated string for uniform parsing
 var fullAddrOneLine = fullAddr.replace(/\n/g, ', ');

 // 1. Extract phone — "Phone: 6303111672" anywhere in the string
 var phoneMatch = fullAddrOneLine.match(/(?:phone[:\s]+)(\d{10})/i);
 if (phoneMatch) phone = phoneMatch[1];

 // 2. Extract city + state from "city, state - pincode" pattern
//     e.g. "hyderabad, telangana - 500072"
 var pinMatch = fullAddrOneLine.match(/([A-Za-z][A-Za-z\s]{2,}),\s*([A-Za-z][A-Za-z\s]{2,})\s*[-\u2013]\s*(\d{6})/);
 if (pinMatch) {
     city  = pinMatch[1].trim();
     state = pinMatch[2].trim();
 }

 // 3. Fallback: scan tokens right-to-left; take the last all-alpha token
//     that isn't a state name and has ≤ 3 words
 if (!city) {
     var STATES = /^(telangana|karnataka|andhra pradesh|maharashtra|tamil nadu|india|kerala|gujarat|rajasthan|punjab|haryana|odisha|bihar|west bengal)$/i;
     var tokens = fullAddrOneLine.split(',').map(function(t){ return t.trim(); });
     for (var i = tokens.length - 1; i >= 0; i--) {
         // Strip trailing "state - pin" or just "- pin" if present
         var tk = tokens[i].replace(/\s*[-\u2013]\s*\d{6}.*/, '').trim();
         if (!tk || STATES.test(tk)) continue;
         if (/^[A-Za-z][A-Za-z\s]{2,}$/.test(tk) && tk.split(' ').length <= 3) {
             city = tk; break;
         }
     }
 }

    // ── Apply extracted values ─────────────────────────────────────────────
    if (city) {
        document.getElementById('cust_city').value = city;
        if (state) document.getElementById('cust_city').dataset.state = state;
        lastCity = '';
    }
    if (phone) {
        document.getElementById('cust_phone').value = phone;
    }

    closeAddrModal();
    lastCity = '';

    if (city) {
        document.getElementById('citySpinner').style.display = 'inline';
        document.getElementById('dBanner').className = 'dbanner loading';
        document.getElementById('dAmount').innerHTML = '<span class="spinner sp-sm"></span> Calculating…';
        document.getElementById('dDist').textContent = '';

        var cleanAddr = fullAddr.split(/[\n,]/).filter(function(l) {
            return !/^phone:/i.test(l.trim()) && l.trim().length > 0;
        }).join(', ');
        fetch('deliveryCharge?city=' + encodeURIComponent(city)
                + '&address=' + encodeURIComponent(cleanAddr))
            .then(function(r) { return r.json(); })
            .then(function(d) {
                document.getElementById('citySpinner').style.display = 'none';
                if (d.success) applyCharge(d.charge, d.distanceKm, d.lat || 0, d.lon || 0, d.fallback || false);
                else {
                    document.getElementById('dBanner').className = 'dbanner error';
                    document.getElementById('dAmount').textContent = d.error || 'Could not calculate';
                    document.getElementById('dDist').textContent = 'Check city name';
                }
            })
            .catch(function() {
                document.getElementById('citySpinner').style.display = 'none';
                document.getElementById('dBanner').className = 'dbanner error';
                document.getElementById('dAmount').textContent = 'Network error';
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
    params.append('action', 'add'); params.append('ajax', '1');
    params.append('label', label); params.append('addressText', addressText);

    fetch('address', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: params.toString()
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
        list.className = 'addr-list'; list.id = 'addrList';
        var addSec = document.querySelector('.addr-add-sec');
        addSec.parentNode.insertBefore(list, addSec);
        var noMsg = document.querySelector('.no-addr-msg');
        if (noMsg) noMsg.remove();
    }
    list.querySelectorAll('.addr-item').forEach(function(li) { li.classList.remove('sel'); });
    var li = document.createElement('li');
    li.className = 'addr-item sel';
    li.id = 'addr-item-' + id;
    var safeText = text.replace(/\n/g, ' ').replace(/'/g, "\\'");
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
    el.style.display = 'block'; el.style.color = color; el.textContent = msg;
}

// ══════════════════════════════════════════════════════════════════════════════
// VALIDATION
// ══════════════════════════════════════════════════════════════════════════════
function validate() {
    var n = document.getElementById('cust_name').value.trim(),
        p = document.getElementById('cust_phone').value.trim(),
        c = document.getElementById('cust_city').value.trim(),
        a = document.getElementById('cust_addr').value.trim();
    if (!n || !p || !c || !a) { alert('Please fill all delivery details.'); return false; }
    if (!/^\d{10}$/.test(p))  { alert('Enter a valid 10-digit phone number.'); return false; }
    return true;
}

// ══════════════════════════════════════════════════════════════════════════════
// COD HANDLER
// ══════════════════════════════════════════════════════════════════════════════
function handleCOD() {
    fillAndSubmit(
        'COD_' + Date.now(), 'COD_ORDER', 'COD_NA', 'COD',
        'razorpay?action=cod', 0
    );
}

// ══════════════════════════════════════════════════════════════════════════════
// MAIN PAYMENT INITIATION
// ══════════════════════════════════════════════════════════════════════════════
async function initPay() {
    if (!validate()) return;

    var btn = document.getElementById('btnPay');
    btn.disabled = true;
    // Safely get spinner — it may have been replaced by updatePayButton
    var sp = document.getElementById('paySpinner');
    if (sp) sp.style.display = 'inline-block';

    try {
        // ── 1. Fetch delivery charge if not yet fetched ───────────────────
        if (distKm === 0) {
            var city = document.getElementById('cust_city').value.trim();
            var addr = document.getElementById('cust_addr').value.trim();
            if (city) {
                await new Promise(function(res) {
                    fetch('deliveryCharge?city=' + encodeURIComponent(city) +
                          '&address='            + encodeURIComponent(addr))
                        .then(function(r) { return r.json(); })
                        .then(function(d) {
                            if (d.success) applyCharge(d.charge, d.distanceKm,
                                                       d.lat||0, d.lon||0,
                                                       d.fallback||false);
                            res();
                        })
                        .catch(function() { res(); });
                });
            }
        }

        // ── 2. Save delivery server-side ──────────────────────────────────
        await fetch('razorpay?action=saveDelivery', {
            method: 'POST',
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: 'deliveryCharge=' + charge +
                  '&distanceKm='    + distKm +
                  '&customerLat='   + cLat   +
                  '&customerLng='   + cLng
        });

        var grand     = SUBTOTAL + charge;
        var remaining = walletPayEnabled ? Math.max(grand - walletUseAmt, 0) : grand;

        // ── 3. WALLET: full coverage ──────────────────────────────────────
        if (walletPayEnabled && remaining <= 0.009) {
            var deducted = await deductWallet(grand);
            if (!deducted) { resetPayBtn(); return; }
            fillAndSubmit(
                'WALLET_' + Date.now(), 'WALLET_ORDER', 'WALLET_NA', 'WALLET',
                'razorpay?action=walletPay', grand
            );
            return;
        }

        // ── 4. WALLET: partial coverage — deduct wallet portion first ─────
        if (walletPayEnabled && walletUseAmt > 0) {
            var deducted = await deductWallet(walletUseAmt);
            if (!deducted) { resetPayBtn(); return; }
        }

        // Set wallet amount on form
        document.getElementById('fWalletAmt').value =
            walletPayEnabled ? walletUseAmt.toFixed(2) : '0';

        // ── 5. COD ────────────────────────────────────────────────────────
        if (selMethod === 'COD') {
            handleCOD();
            return;
        }

        // ── 6. Razorpay gateway ───────────────────────────────────────────
        var res  = await fetch('razorpay?action=create');
        var data = await res.json();
        if (!data.rzp_order_id) throw new Error(data.error || 'Could not create order');

        new Razorpay({
            key:         data.key_id,
            amount:      data.amount,        // ← use server's amount, not remaining
            currency:    data.currency,
            order_id:    data.rzp_order_id,
            name:        'BillSync / SIBS',
            description: 'Order payment',
            prefill: {
                name:    document.getElementById('cust_name').value.trim(),
                email:   EMAIL,
                contact: document.getElementById('cust_phone').value.trim()
            },
            theme: { color: '#0a7e74' },
            modal: {
                ondismiss: function() { resetPayBtn(); }
            },
            handler: function(r) {
                fillAndSubmit(
                    r.razorpay_payment_id,
                    r.razorpay_order_id,
                    r.razorpay_signature,
                    selMethod,
                    'razorpay?action=verify',
                    walletPayEnabled ? walletUseAmt : 0
                );
            }
        }).open();

    } catch(e) {
        alert('Payment error: ' + e.message);
        resetPayBtn();
    }
}

// ── Close modal on backdrop click ─────────────────────────────────────────────
document.getElementById('addrModalBg').addEventListener('click', function(e) {
    if (e.target === this) closeAddrModal();
});

// ── Auto-fetch delivery charge if city already populated ─────────────────────
window.addEventListener('DOMContentLoaded', function() {
    if (document.getElementById('cust_city').value.trim()) fetchCharge();
});
</script>
</body>
</html>
