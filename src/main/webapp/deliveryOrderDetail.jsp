<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="com.sibs.model.DeliveryAssignment" %>
<%@ page import="com.sibs.dao.DeliveryChargeUtil" %>
<%@ page import="java.math.BigDecimal" %>
<%@ page import="java.math.RoundingMode" %>
<%
    Integer staffId = (Integer) session.getAttribute("deliveryStaffId");
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    DeliveryAssignment a = (DeliveryAssignment) request.getAttribute("assignment");
    if (a == null) { response.sendRedirect(request.getContextPath() + "/delivery"); return; }

    String msg = request.getParameter("msg");
    String err = request.getParameter("err");
    String staffName = (String) session.getAttribute("deliveryStaffName");

    boolean isAssigned  = "ASSIGNED".equals(a.getDeliveryStatus());
    boolean isPickedUp  = "PICKED_UP".equals(a.getDeliveryStatus());
    boolean isOutForDel = "OUT_FOR_DELIVERY".equals(a.getDeliveryStatus());
    boolean isDelivered = "DELIVERED".equals(a.getDeliveryStatus());
    boolean isCOD       = "COD".equals(a.getPaymentMethod())
                       || "Cash on Delivery".equals(a.getPaymentMethod())
                       || "Cash".equals(a.getPaymentMethod());
    boolean qrJustPaid  = "qrPaid".equals(msg);

    // Phone extraction
    String customerPhone = a.getCustomerPhone();
    if (customerPhone == null || customerPhone.isBlank() || customerPhone.length() < 10) {
        String addr = (a.getDeliveryAddress() != null ? a.getDeliveryAddress() : "")
                    + (a.getDeliveryCity() != null ? " " + a.getDeliveryCity() : "");
        java.util.regex.Matcher pm = java.util.regex.Pattern
            .compile("(?i)(?:phone[:\\s]*)?([6-9]\\d{9})").matcher(addr);
        if (pm.find()) customerPhone = pm.group(1);
    }
    String phoneForCall = (customerPhone != null) ? customerPhone.replaceAll("[^\\d+]","") : "";

    // Clean address
    String cleanAddress = a.getDeliveryAddress() != null
        ? a.getDeliveryAddress().replaceAll("(?i)\\s*Phone[:\\s]*[6-9]\\d{9}","").trim() : "";

    String grandTotalStr = a.getGrandTotal() != null ? a.getGrandTotal().toPlainString() : "0";

    // Delivery charge & staff earning (70%)
    BigDecimal deliveryCharge = BigDecimal.ZERO;
    BigDecimal staffEarning   = BigDecimal.ZERO;
    String staffEmail = "";
    try (java.sql.Connection _ec = com.sibs.dao.DBConnection.getConnection()) {
        try (java.sql.PreparedStatement _ep = _ec.prepareStatement(
                "SELECT b.delivery_charge, u.email FROM bills b " +
                "JOIN delivery_assignments da ON b.bill_id = da.order_id " +
                "JOIN users u ON u.id = ? " +
                "WHERE da.assignment_id = ?")) {
            _ep.setInt(1, staffId);
            _ep.setInt(2, a.getAssignmentId());
            java.sql.ResultSet _er = _ep.executeQuery();
            if (_er.next()) {
                deliveryCharge = _er.getBigDecimal("delivery_charge") != null
                    ? _er.getBigDecimal("delivery_charge") : BigDecimal.ZERO;
                staffEmail = _er.getString("email") != null ? _er.getString("email") : "";
            }
        }
    } catch(Exception _ex) { /* ignored */ }
    staffEarning = deliveryCharge.multiply(new BigDecimal("0.70")).setScale(2, RoundingMode.HALF_UP);

    // Staff wallet balance
    BigDecimal walletBalance = BigDecimal.ZERO;
    try {
        walletBalance = new com.sibs.dao.WalletDAO().getWalletBalance(staffId);
        if (walletBalance == null) walletBalance = BigDecimal.ZERO;
    } catch(Exception _ex) {
        _ex.printStackTrace();
        walletBalance = BigDecimal.ZERO;
    }

    // Online payment check
    boolean customerPaidOnline = false;
    if (isCOD && !isDelivered && !qrJustPaid) {
        try (java.sql.Connection _pc = com.sibs.dao.DBConnection.getConnection();
             java.sql.PreparedStatement _pp = _pc.prepareStatement(
                 "SELECT b.payment_status,b.payment_method FROM bills b "
               + "JOIN delivery_assignments da ON b.bill_id=da.order_id WHERE da.assignment_id=?")) {
            _pp.setInt(1, a.getAssignmentId());
            java.sql.ResultSet _pr = _pp.executeQuery();
            if (_pr.next()) {
                String _ps=_pr.getString("payment_status"), _pm=_pr.getString("payment_method");
                customerPaidOnline="PAID".equalsIgnoreCase(_ps)&&!"COD".equalsIgnoreCase(_pm)
                    &&!"Cash".equalsIgnoreCase(_pm)&&!"Cash on Delivery".equalsIgnoreCase(_pm);
            }
        } catch(Exception ignored){}
    }

    boolean codFullySettled = !isCOD||isDelivered||customerPaidOnline||qrJustPaid||a.isCodCollected();
    String hiddenCodCollected  = (!isCOD||a.isCodCollected()) ? "true":"false";
    String hiddenCodPaidOnline = (customerPaidOnline||qrJustPaid) ? "true":"false";

    BigDecimal codAmount = a.getGrandTotal() != null ? a.getGrandTotal() : BigDecimal.ZERO;
    boolean walletSufficient = walletBalance.compareTo(codAmount) >= 0;

    double storeLat = DeliveryChargeUtil.getStoreLat();
    double storeLng = DeliveryChargeUtil.getStoreLng();

    String mapsAddress = cleanAddress + (a.getDeliveryCity()!=null&&!a.getDeliveryCity().isBlank()?", "+a.getDeliveryCity():"");
    String mapsUrl = "https://www.google.com/maps/dir/?api=1"
        + "&origin=" + storeLat + "," + storeLng
        + "&destination=" + java.net.URLEncoder.encode(mapsAddress,"UTF-8")
        + "&travelmode=driving";

    String storeUpiId = "vahi@okaxis";
    String firstLetter = staffName!=null&&!staffName.isEmpty()?staffName.substring(0,1).toUpperCase():"D";

    // Today's earnings
    BigDecimal todayEarnings = BigDecimal.ZERO;
    try (java.sql.Connection _te = com.sibs.dao.DBConnection.getConnection();
         java.sql.PreparedStatement _tp = _te.prepareStatement(
             "SELECT COALESCE(SUM(amount),0) FROM staff_earnings " +
             "WHERE staff_id=? AND DATE(earned_at)=CURDATE()")) {
        _tp.setInt(1, staffId);
        java.sql.ResultSet _tr = _tp.executeQuery();
        if (_tr.next()) todayEarnings = _tr.getBigDecimal(1) != null ? _tr.getBigDecimal(1) : BigDecimal.ZERO;
    } catch(Exception _ex) { /* ignored */ }
    if (isDelivered) todayEarnings = todayEarnings.add(staffEarning);

    // Staff status
    String staffStatus = "ONLINE";
    try (java.sql.Connection _sc = com.sibs.dao.DBConnection.getConnection();
         java.sql.PreparedStatement _sp = _sc.prepareStatement("SELECT status FROM users WHERE id=?")) {
        _sp.setInt(1, staffId);
        java.sql.ResultSet _sr = _sp.executeQuery();
        if (_sr.next()) staffStatus = _sr.getString("status") != null ? _sr.getString("status") : "ONLINE";
    } catch(Exception _ex) { /* ignored */ }
    boolean isOnBreak = "BREAK".equalsIgnoreCase(staffStatus) || "OFFLINE".equalsIgnoreCase(staffStatus);
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Order #<%= a.getOrderId() %></title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.css"/>
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#ffffff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--text2:#3d5c58;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;--blue:#185fa5;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* Sidebar */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100;box-shadow:2px 0 16px rgba(10,126,116,0.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a:hover{color:#fff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1);display:flex;flex-direction:column;gap:.5rem}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}
.sb-earnings{margin:.35rem 1.1rem;background:rgba(240,192,64,0.15);border:1px solid rgba(240,192,64,0.25);
  border-radius:8px;padding:.55rem .85rem;display:flex;align-items:center;justify-content:space-between}
.sb-earn-lbl{font-size:.72rem;color:rgba(255,255,255,0.6)}
.sb-earn-val{font-size:.9rem;font-weight:700;color:var(--accent)}

/* Main */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,0.06)}
.topbar-left{display:flex;align-items:center;gap:.9rem}
.back-link{display:flex;align-items:center;gap:.4rem;color:var(--primary);text-decoration:none;
  font-size:.88rem;font-weight:600;padding:.35rem .75rem;border:1.5px solid var(--border);
  border-radius:8px;transition:all .2s}
.back-link:hover{background:var(--primary-lt);border-color:var(--primary)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.15rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-right{display:flex;align-items:center;gap:.75rem}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.content{padding:1.75rem;flex:1}

/* Alert */
.alert{padding:.85rem 1.1rem;border-radius:10px;font-size:.88rem;margin-bottom:1.2rem}
.alert-success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}
.alert-warning{background:#fff8e6;border:1px solid #e8d4a0;color:#7a5400}
.alert-info{background:#e8f0fb;border:1px solid #aac4e8;color:#1a3a6b}

/* Cards */
.card{background:var(--surface);border:1px solid var(--border);border-radius:13px;
  padding:1.4rem;margin-bottom:1.3rem;box-shadow:0 2px 8px rgba(10,126,116,0.06)}
.card h3{font-size:.72rem;text-transform:uppercase;letter-spacing:.07em;color:var(--muted);
  font-weight:700;margin-bottom:1rem}
.info-row{display:flex;justify-content:space-between;align-items:flex-start;
  padding:.6rem 0;border-bottom:1px solid var(--border);font-size:.88rem}
.info-row:last-child{border-bottom:none}
.info-lbl{color:var(--muted);font-size:.82rem;flex-shrink:0;margin-right:1rem}
.info-val{text-align:right;font-weight:600;color:var(--text);word-break:break-word;max-width:65%}

/* Stepper */
.stepper{display:flex;align-items:center;padding:.5rem 0}
.step{display:flex;flex-direction:column;align-items:center;flex:1}
.step-dot{width:38px;height:38px;border-radius:50%;display:flex;align-items:center;justify-content:center;
  font-size:.9rem;border:2px solid var(--border);background:var(--bg);transition:all .3s}
.step-dot.done{background:var(--green);border-color:var(--green);color:#fff}
.step-dot.active{background:var(--orange);border-color:var(--orange);color:#fff;animation:pulse 1.4s infinite}
.step-line{height:2px;flex:1;background:var(--border);transition:background .3s}
.step-line.done{background:var(--green)}
.step-lbl{font-size:.68rem;color:var(--muted);margin-top:.4rem;text-align:center;font-weight:500}
.step-lbl.done{color:var(--green)}
.step-lbl.active{color:var(--orange);font-weight:700}
@keyframes pulse{0%,100%{box-shadow:0 0 0 0 rgba(212,135,42,0.4)}50%{box-shadow:0 0 0 8px rgba(212,135,42,0)}}

/* Map */
.map-section{background:var(--surface);border:1px solid var(--border);border-radius:13px;
  overflow:hidden;margin-bottom:1.3rem;box-shadow:0 2px 8px rgba(10,126,116,0.06)}
.map-head{padding:.9rem 1.2rem;background:var(--primary-lt);border-bottom:1px solid var(--border);
  display:flex;align-items:center;justify-content:space-between}
.map-head-title{font-size:.78rem;font-weight:700;color:var(--primary);text-transform:uppercase;letter-spacing:.06em}
.map-open-btn{padding:.35rem .85rem;background:var(--primary);color:#fff;border:none;border-radius:7px;
  font-size:.78rem;font-weight:700;cursor:pointer;text-decoration:none;display:inline-flex;align-items:center;gap:.35rem;font-family:'DM Sans',sans-serif}
.map-open-btn:hover{background:var(--primary-dk)}
#liveMap{width:100%;height:400px;border:none}
.map-legend{display:flex;gap:1.5rem;padding:.75rem 1.2rem;border-top:1px solid var(--border);font-size:.78rem}
.ml-item{display:flex;align-items:center;gap:.4rem;color:var(--muted)}
.ml-dot{width:12px;height:12px;border-radius:50%;flex-shrink:0}

/* Action buttons */
.action-btn{width:100%;padding:.85rem;border:none;border-radius:10px;font-size:.95rem;font-weight:700;
  cursor:pointer;margin-bottom:.75rem;transition:all .2s;color:#fff;font-family:'DM Sans',sans-serif;
  display:flex;align-items:center;justify-content:center;gap:.5rem}
.action-btn:hover:not(:disabled){opacity:.88;transform:translateY(-1px)}
.action-btn:active:not(:disabled){transform:translateY(0)}
.action-btn:disabled{opacity:.4;cursor:not-allowed}
.btn-pickup{background:#185fa5}
.btn-deliver{background:var(--green)}
.btn-secondary{background:var(--surface);border:1.5px solid var(--border);color:var(--text2);text-decoration:none}
.btn-secondary:hover:not(:disabled){border-color:var(--primary);color:var(--primary)}

/* OTP section */
.otp-card{background:var(--surface);border:1.5px solid var(--primary);border-radius:13px;
  padding:1.4rem;margin-bottom:1.3rem}
.otp-card h3{font-size:.95rem;font-weight:700;color:var(--text);margin-bottom:.3rem}
.otp-card p{font-size:.82rem;color:var(--muted);margin-bottom:1rem}
.otp-input{width:100%;background:var(--primary-lt);border:2px solid var(--border);border-radius:10px;
  color:var(--text);padding:1rem;font-size:1.8rem;text-align:center;letter-spacing:.4em;
  font-weight:700;margin-bottom:1rem;outline:none;transition:border-color .2s}
.otp-input:focus{border-color:var(--primary)}

/* Static QR section */
.qr-wrap{background:var(--surface);border:1.5px solid var(--border);border-radius:13px;padding:1.3rem;text-align:center;margin-bottom:1rem}
.qr-upi-id{background:var(--primary-lt);border:1px solid var(--border);border-radius:8px;
  padding:.6rem 1rem;font-family:monospace;font-size:.95rem;font-weight:700;color:var(--primary);
  display:inline-block;margin:.5rem 0;letter-spacing:.04em}

/* Delivered banner */
.delivered-banner{background:var(--primary-lt);border:2px solid var(--green);border-radius:13px;
  padding:1.8rem;text-align:center;margin-bottom:1.3rem}

/* Earning banner */
.earning-banner{background:#e6f5ec;border:2px solid var(--green);border-radius:13px;
  padding:1.2rem 1.4rem;margin-bottom:1.3rem;display:flex;align-items:center;gap:1rem}

/* Two-col layout */
.two-col{display:grid;grid-template-columns:1fr 1fr;gap:1.5rem;align-items:start}
@media(max-width:1100px){.two-col{grid-template-columns:1fr}}

/* Contact buttons */
.contact-row{display:flex;gap:.75rem;margin-top:1rem;flex-wrap:wrap}
.contact-btn{flex:1;min-width:140px;padding:.65rem 1rem;border-radius:9px;font-weight:700;
  font-size:.84rem;text-decoration:none;display:flex;align-items:center;justify-content:center;gap:.4rem;
  font-family:'DM Sans',sans-serif;border:none;cursor:pointer;transition:all .2s}
.cb-maps{background:#1a73e8;color:#fff}
.cb-call{background:var(--green);color:#fff}
.cb-maps:hover{background:#1558b0}
.cb-call:hover{background:#1d8a57}

/* Items table */
.items-table{width:100%;border-collapse:collapse}
.items-table th{background:var(--primary-lt);font-size:.7rem;text-transform:uppercase;letter-spacing:.06em;
  color:var(--primary);padding:.6rem .85rem;text-align:left;font-weight:700;border-bottom:2px solid var(--border)}
.items-table td{padding:.6rem .85rem;font-size:.85rem;color:var(--text2);border-bottom:1px solid var(--border)}
.items-table tr:last-child td{border-bottom:none}
.items-table td:last-child,.items-table th:last-child{text-align:right}

/* Wallet top-up modal */
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(0,0,0,0.55);z-index:9999;
  align-items:center;justify-content:center}
.modal-overlay.show{display:flex}
.modal-box{background:#fff;border-radius:16px;padding:2rem;max-width:400px;width:90%;box-shadow:0 8px 40px rgba(0,0,0,0.18)}
.modal-box h2{font-family:'Playfair Display',serif;font-size:1.2rem;margin-bottom:.5rem;color:var(--text)}
.modal-box p{font-size:.86rem;color:var(--muted);margin-bottom:1rem;line-height:1.6}
.modal-input{width:100%;padding:.85rem 1rem;border:2px solid var(--border);border-radius:10px;
  font-size:1.05rem;font-family:'DM Sans',sans-serif;margin-bottom:1rem;outline:none;transition:border-color .2s}
.modal-input:focus{border-color:var(--primary)}
.modal-row{display:flex;gap:.75rem}
.modal-btn{flex:1;padding:.8rem;border:none;border-radius:9px;font-size:.9rem;font-weight:700;
  font-family:'DM Sans',sans-serif;cursor:pointer;transition:all .2s}
.modal-btn-primary{background:var(--primary);color:#fff}
.modal-btn-secondary{background:var(--bg);border:1.5px solid var(--border);color:var(--text2)}

/* Status badge */
.status-badge{display:inline-flex;align-items:center;gap:.4rem;padding:.3rem .75rem;
  border-radius:20px;font-size:.76rem;font-weight:700}
.badge-online{background:#e6f5ec;color:var(--green);border:1px solid #a8d5b8}
.badge-break{background:#fff8e6;color:var(--orange);border:1px solid #e8d4a0}

/* Blinking wallet alert */
@keyframes blink-alert {
  0%,100%{opacity:1;box-shadow:0 0 0 0 rgba(212,135,42,0.6)}
  50%{opacity:.7;box-shadow:0 0 0 10px rgba(212,135,42,0)}
}
.wallet-blink-alert{
  animation:blink-alert 1s infinite;
  background:#fff3cd!important;
  border:2px solid var(--orange)!important;
  color:var(--orange)!important;
  font-weight:700;font-size:.88rem;border-radius:10px;
  padding:.75rem 1rem;margin-bottom:1rem;
  display:none;align-items:center;gap:.6rem;
}
</style>
<script src="https://checkout.razorpay.com/v1/checkout.js"></script>
</head>
<body>

<!-- SIDEBAR -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🚚</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= staffName != null ? staffName : "Delivery Staff" %></div>
      <div class="sb-role">Delivery Partner</div>
    </div>
  </div>
  <div class="sb-earnings">
    <span class="sb-earn-lbl">Today's Earnings</span>
    <span class="sb-earn-val">₹<%= todayEarnings.toPlainString() %></span>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery"><span class="ni">📊</span>Dashboard</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=earnings"><span class="ni">💰</span>My Earnings</a>
    <div class="nav-lbl" style="margin-top:.5rem">Current Order</div>
    <div class="nav-a active" style="pointer-events:none">
      <span class="ni">📦</span>#ORD-<%= String.format("%05d",a.getOrderId()) %>
    </div>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<!-- COD wallet top-up modal -->
<div id="walletTopUpModal" class="modal-overlay">
  <div class="modal-box">
    <div style="font-size:2rem;margin-bottom:.5rem">⚠️</div>
    <h2>Wallet Balance Low</h2>
    <p id="topUpMsg">...</p>
    <div style="margin-bottom:.75rem">
      <label style="font-size:.8rem;font-weight:600;color:var(--muted);display:block;margin-bottom:.35rem">
        Top-up Amount (₹)
      </label>
      <input type="number" class="modal-input" id="topUpAmount" min="1" step="1" placeholder="Enter amount">
    </div>
    <div id="topUpModalErr" style="color:#e05050;font-size:.78rem;margin-bottom:.75rem;display:none"></div>
    <div id="walletBlinkAlert" class="wallet-blink-alert">
      ⚠️ Top up your wallet to collect cash and proceed with delivery!
    </div>
    <div class="modal-row">
      <button class="modal-btn modal-btn-secondary" onclick="closeTopUpModal()">Cancel</button>
      <button class="modal-btn modal-btn-primary" onclick="submitTopUp()">💳 Top Up Wallet</button>
    </div>
  </div>
</div>

<!-- MAIN -->
<div class="main">
  <div class="topbar">
    <div class="topbar-left">
      <a href="<%= request.getContextPath() %>/delivery" class="back-link">← Back</a>
      <div class="tb-title">Order <span>#ORD-<%= String.format("%05d",a.getOrderId()) %></span></div>
    </div>
    <div class="tb-right">
      <% if(isOnBreak){ %>
      <span class="status-badge badge-break">⏸ On Break</span>
      <% } else { %>
      <span class="status-badge badge-online">🟢 Online</span>
      <% } %>
      <div id="clk" class="tb-clock"></div>
    </div>
  </div>

  <div class="content">

    <!-- Alerts -->
    <% if (msg != null) { %>
    <div class="alert alert-success">
      <% if ("pickedUp".equals(msg)) { %>📦 Picked up from store! Head to the customer now.
      <% } else if ("outForDelivery".equals(msg)) { %>🚚 Marked out for delivery!
      <% } else if ("qrPaid".equals(msg)) { %>✅ UPI payment confirmed! Enter OTP to complete delivery.
      <% } else if ("delivered".equals(msg)) { %>🎉 Delivery completed! ₹<%= staffEarning.toPlainString() %> credited to your wallet.
      <% } else if ("topUpSuccess".equals(msg)) { %>💰 Wallet topped up successfully!
      <% } %>
    </div>
    <% } %>
    <% if ("otp".equals(err)) { %>
    <div class="alert alert-danger">❌ Wrong OTP. Please ask the customer for the correct code.</div>
    <% } else if ("dbError".equals(err)) { %>
    <div class="alert alert-danger">⚠ A database error occurred. Please try again.</div>
    <% } else if ("walletLow".equals(err)) { %>
    <div class="alert alert-warning">⚠️ Your wallet balance is lower than the COD amount. Please top up to continue.</div>
    <% } %>

    <!-- Delivery earned banner -->
    <% if(isDelivered && staffEarning.compareTo(BigDecimal.ZERO) > 0){ %>
    <div class="earning-banner">
      <div style="font-size:2rem">💰</div>
      <div>
        <div style="font-weight:700;color:var(--green);font-size:.95rem">₹<%= staffEarning.toPlainString() %> credited to your wallet!</div>
        <div style="font-size:.82rem;color:var(--muted);margin-top:.2rem">
          70% of delivery charge (₹<%= deliveryCharge.toPlainString() %>) earned for this order.
        </div>
      </div>
    </div>
    <% } %>

    <!-- Stepper + Order summary -->
    <div class="two-col" style="margin-bottom:0">
      <div class="card">
        <h3>Delivery Progress</h3>
        <div class="stepper">
          <div class="step">
            <div class="step-dot done">📋</div>
            <div class="step-lbl done">Assigned</div>
          </div>
          <div class="step-line <%= !isAssigned?"done":"" %>"></div>
          <div class="step">
            <div class="step-dot <%= isPickedUp||isOutForDel||isDelivered?"done":isAssigned?"active":"" %>">📦</div>
            <div class="step-lbl <%= isPickedUp||isOutForDel||isDelivered?"done":isAssigned?"active":"" %>">Picked Up</div>
          </div>
          <div class="step-line <%= isOutForDel||isDelivered?"done":"" %>"></div>
          <div class="step">
            <div class="step-dot <%= isOutForDel||isDelivered?"done":isPickedUp?"active":"" %>">🚚</div>
            <div class="step-lbl <%= isOutForDel||isDelivered?"done":isPickedUp?"active":"" %>">Out for Del.</div>
          </div>
          <div class="step-line <%= isDelivered?"done":"" %>"></div>
          <div class="step">
            <div class="step-dot <%= isDelivered?"done":isOutForDel?"active":"" %>">🏠</div>
            <div class="step-lbl <%= isDelivered?"done":isOutForDel?"active":"" %>">Delivered</div>
          </div>
        </div>
      </div>

      <div class="card">
        <h3>Order Summary</h3>
        <div class="info-row">
          <span class="info-lbl">Order Amount</span>
          <span class="info-val" style="color:var(--<%= isCOD?"orange":"green" %>);font-size:1.05rem">₹<%= grandTotalStr %></span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Delivery Charge</span>
          <span class="info-val">₹<%= deliveryCharge.toPlainString() %></span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Your Earning (70%)</span>
          <span class="info-val" style="color:var(--green);font-weight:700">₹<%= staffEarning.toPlainString() %></span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Payment</span>
          <span class="info-val" style="color:var(--<%= isCOD?"orange":"green" %>)">
            <%= isCOD?"💵 Cash on Delivery":"✅ Paid Online" %>
          </span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Status</span>
          <span class="info-val"><%= a.getDeliveryStatus() %></span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Wallet Balance</span>
          <span class="info-val" style="color:<%= walletBalance.compareTo(BigDecimal.ZERO)>0?"var(--green)":"var(--red)" %>">
            ₹<%= walletBalance.toPlainString() %>
          </span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Assigned</span>
          <span class="info-val" style="font-size:.8rem;color:var(--muted)">
            <%= a.getAssignedAt()!=null?new java.text.SimpleDateFormat("dd MMM, hh:mm a").format(a.getAssignedAt()):"—" %>
          </span>
        </div>
      </div>
    </div>

    <!-- Customer + Map row -->
    <div class="two-col" style="margin-top:1.3rem">
      <div class="card" style="margin-bottom:0">
        <h3>Customer &amp; Delivery</h3>
        <div class="info-row">
          <span class="info-lbl">Customer</span>
          <span class="info-val"><%= a.getCustomerName() %></span>
        </div>
        <div class="info-row">
          <span class="info-lbl">Phone</span>
          <span class="info-val">
            <a href="tel:<%= phoneForCall %>" style="color:var(--blue);font-weight:700">
              <%= customerPhone!=null&&!customerPhone.isBlank()?customerPhone:"N/A" %>
            </a>
          </span>
        </div>
        <div class="info-row" style="border-bottom:none;align-items:flex-start">
          <span class="info-lbl" style="margin-top:.25rem">Address</span>
          <span class="info-val" style="font-size:.85rem;line-height:1.6"><%= cleanAddress %></span>
        </div>
        <div class="contact-row">
          <a href="<%= mapsUrl %>" target="_blank" class="contact-btn cb-maps">🗺 Route in Maps</a>
          <% if(phoneForCall!=null&&!phoneForCall.isBlank()){%>
          <a href="tel:<%= phoneForCall %>" class="contact-btn cb-call">📞 Call Customer</a>
          <%}%>
        </div>
      </div>

      <div class="map-section" style="margin-bottom:0">
        <div class="map-head">
          <span class="map-head-title">📍 Live Route to Customer</span>
          <a href="<%= mapsUrl %>" target="_blank" class="map-open-btn">Open in Maps ↗</a>
        </div>
        <div id="liveMap" style="width:100%;height:400px;"></div>
        <div class="map-legend" style="flex-wrap:wrap;gap:.75rem 1.5rem;">
          <div class="ml-item"><div class="ml-dot" style="background:#185fa5"></div>Store Location</div>
          <div class="ml-item"><div class="ml-dot" style="background:#e05050"></div>Customer</div>
          <div id="mapStatusBar" style="font-size:.74rem;color:var(--muted);margin-left:auto;">Loading map...</div>
        </div>
      </div>
    </div>

    <!-- Products -->
    <%
      @SuppressWarnings("unchecked")
      java.util.List<java.util.Map<String,Object>> products =
        (java.util.List<java.util.Map<String,Object>>) request.getAttribute("products");
      if(products==null) products=new java.util.ArrayList<>();
    %>
    <div class="card" style="margin-top:1.3rem">
      <h3>📦 Items to Deliver (<%= products.size() %>)</h3>
      <% if(!products.isEmpty()){%>
      <table class="items-table">
        <thead>
          <tr><th>Product</th><th>Qty</th><th>Unit Price</th><th>Line Total</th></tr>
        </thead>
        <tbody>
          <% for(java.util.Map<String,Object> p:products){%>
          <tr>
            <td style="font-weight:600"><%= p.get("name") %></td>
            <td>× <%= p.get("qty") %></td>
            <td>₹<%= p.get("unitPrice") %></td>
            <td style="font-weight:700;color:var(--primary)">₹<%= p.get("lineTotal") %></td>
          </tr>
          <%}%>
        </tbody>
      </table>
      <%}else{%>
      <p style="font-size:.84rem;color:var(--muted);padding:.5rem 0">No product details available.</p>
      <%}%>
    </div>

    <!-- UPI payment received banner -->
    <% if(isCOD&&!isDelivered&&(customerPaidOnline||qrJustPaid)){%>
    <div class="alert alert-success" style="display:flex;align-items:center;gap:1rem">
      <div style="font-size:1.8rem">✅</div>
      <div>
        <div style="font-weight:700">Payment received via UPI!</div>
        <div style="font-size:.82rem;margin-top:.2rem">Customer paid ₹<%= grandTotalStr %> online. Enter OTP to confirm delivery.</div>
      </div>
    </div>
    <%}%>

    <!-- COD pending section -->
    <% if(isCOD && !isDelivered && !customerPaidOnline && !qrJustPaid && isOutForDel){ %>
    <div id="codPendingSection">
      <div style="background:var(--surface);border:1.5px solid var(--border);border-radius:13px;padding:1.3rem;margin-bottom:1rem">
        <div style="font-size:.9rem;font-weight:700;color:var(--text);margin-bottom:.75rem">
          💵 Collect Cash
        </div>
        <label for="cashCollectedCheck" style="display:flex;align-items:flex-start;gap:.75rem;cursor:pointer">
          <input type="checkbox" id="cashCollectedCheck" name="cashCollectedCheck"
            style="width:20px;height:20px;margin-top:2px;cursor:pointer;accent-color:var(--green);flex-shrink:0">
          <div>
            <div style="font-weight:600;font-size:.9rem">
              I have collected ₹<%= grandTotalStr %> cash from the customer
            </div>
            <div style="font-size:.78rem;color:var(--muted);margin-top:.25rem">
              Check this only after physically receiving cash
            </div>
          </div>
        </label>
      </div>

      <div style="text-align:center;padding:.4rem 0;font-size:.85rem;color:var(--muted);font-weight:600;margin-bottom:.5rem">— OR —</div>

      <div class="qr-wrap">
        <h4 style="font-size:.9rem;font-weight:700;color:var(--text);margin-bottom:.4rem">📱 Customer Pays via UPI</h4>
        <div style="font-size:1.5rem;font-weight:700;color:var(--orange);margin-bottom:.75rem">₹<%= grandTotalStr %></div>
        <div style="display:inline-block;padding:12px;background:#fff;border-radius:10px;
             border:2px solid var(--border);margin-bottom:.85rem;text-align:center;">
          <img src="<%= request.getContextPath() %>/uploads/upi.png"
               alt="UPI QR Code" width="200" height="200"
               style="border-radius:6px;display:block;"
               onerror="this.style.display='none';document.getElementById('qrFallback').style.display='flex'">
          <div id="qrFallback" style="display:none;width:200px;height:200px;
               align-items:center;justify-content:center;background:#f4f6f5;
               border-radius:8px;font-size:.78rem;color:#666;text-align:center;padding:1rem">
            Show UPI ID to customer<br>and ask them to scan
          </div>
        </div>
        <div style="margin-bottom:.5rem">
          <div style="font-size:.75rem;color:var(--muted);margin-bottom:.3rem;font-weight:600">UPI ID</div>
          <span class="qr-upi-id"><%= storeUpiId %></span>
        </div>
        <div style="font-size:.72rem;color:var(--muted);margin-bottom:1rem">Google Pay · PhonePe · Paytm · Any UPI app</div>
        <form method="post" action="<%= request.getContextPath() %>/delivery">
          <input type="hidden" name="action" value="codPaidByQr">
          <input type="hidden" name="assignmentId" value="<%= a.getAssignmentId() %>">
          <button type="submit" class="action-btn"
            style="background:var(--accent);color:var(--text);margin-bottom:0;font-weight:700;max-width:320px;margin:0 auto"
            onclick="return confirm('Confirm customer paid ₹<%= grandTotalStr %> via UPI?')">
            ✅ Confirm UPI Payment Received
          </button>
        </form>
      </div>
    </div>
    <% } %>

    <!-- Action buttons -->
    <div style="margin-top:.5rem">
      <% if(isAssigned){%>
      <form method="post" action="<%= request.getContextPath() %>/delivery">
        <input type="hidden" name="action" value="pickUp">
        <input type="hidden" name="assignmentId" value="<%= a.getAssignmentId() %>">
        <button type="submit" class="action-btn btn-pickup">📦 Confirm Picked Up from Store</button>
      </form>

      <%}else if(isPickedUp){%>
      <form method="post" action="<%= request.getContextPath() %>/delivery">
        <input type="hidden" name="action" value="outForDelivery">
        <input type="hidden" name="assignmentId" value="<%= a.getAssignmentId() %>">
        <button type="submit" class="action-btn" style="background:#1a7a48">🚚 I'm Out for Delivery</button>
      </form>

      <%}else if(isOutForDel){%>
      <% if(!isCOD){%>
      <div class="alert alert-info" style="margin-bottom:1rem">
        ✅ Already paid online — no cash to collect
      </div>
      <%}%>
      <div class="otp-card">
        <h3>🔐 Verify Delivery OTP</h3>
        <p>Ask the customer for the OTP shown in their <strong>My Orders</strong> page.</p>
        <form method="post" action="<%= request.getContextPath() %>/delivery" id="deliverForm">
          <input type="hidden" name="action" value="deliver">
          <input type="hidden" name="assignmentId" value="<%= a.getAssignmentId() %>">
          <input type="hidden" name="codCollected"  id="codCollectedInput"  value="<%= hiddenCodCollected %>">
          <input type="hidden" name="codPaidOnline" id="codPaidOnlineInput" value="false">
          <input type="hidden" name="codAmount"     value="<%= grandTotalStr %>">
          <input type="text" name="otp" id="otpInput" class="otp-input" placeholder="000000" maxlength="6"
            autocomplete="off" inputmode="numeric" pattern="[0-9]*">
      <button type="button" id="confirmDeliverBtn" class="action-btn btn-deliver"
  onclick="submitDeliverForm()"
  style="opacity:0.4;cursor:not-allowed;pointer-events:none;">
  ✅ Confirm Delivery
</button>
<div style="font-size:.78rem;color:var(--orange);text-align:center;margin-top:.4rem"
     id="codWarningMsg">
  ⚠ Collect cash or confirm UPI payment first
</div>
        </form>
      </div>

      <%}else if(isDelivered){%>
      <div class="delivered-banner">
        <div style="font-size:2.5rem;margin-bottom:.6rem">✅</div>
        <div style="font-weight:700;color:var(--green);font-size:1.1rem;margin-bottom:.3rem">Delivered Successfully!</div>
        <div style="font-size:.82rem;color:var(--muted)">
          <%= a.getDeliveredAt()!=null?new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a").format(a.getDeliveredAt()):"" %>
        </div>
        <% if(a.isCodCollected()){ %>
        <div style="margin-top:.75rem;font-size:.9rem;font-weight:600;color:var(--orange)">
          💰 ₹<%= a.getCodAmount()!=null?a.getCodAmount().toPlainString():"0" %> collected
        </div>
        <% } %>
        <div style="margin-top:.75rem;font-size:.9rem;font-weight:600;color:var(--green)">
          🏦 ₹<%= staffEarning.toPlainString() %> earned (70% of delivery charge)
        </div>
        <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin-top:1rem">
          <input type="hidden" name="action" value="markAvailable">
          <button type="submit" class="action-btn btn-deliver" style="max-width:320px;margin:0 auto">
            🚀 Ready for Next Delivery
          </button>
        </form>
      </div>
      <%}%>

      <a href="<%= request.getContextPath() %>/delivery" class="action-btn btn-secondary"
         style="text-align:center;text-decoration:none;margin-top:.5rem">
        ← Back to Dashboard
      </a>
    </div>

  </div><!-- /content -->
</div><!-- /main -->

<script src="https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.min.js"></script>
<script>
var COD_AMOUNT     = parseFloat('<%= codAmount.toPlainString() %>') || 0;
var WALLET_BALANCE = parseFloat('<%= walletBalance.toPlainString() %>') || 0;
var CONTEXT_PATH   = '<%= request.getContextPath() %>';
var ASSIGNMENT_ID  = <%= a.getAssignmentId() %>;

function updateClock() {
  var n = new Date(), el = document.getElementById('clk');
  if (el) el.textContent = n.toLocaleTimeString('en-IN', {hour:'2-digit',minute:'2-digit'})
    + ' · ' + n.toLocaleDateString('en-IN', {day:'2-digit',month:'short'});
}
updateClock();
setInterval(updateClock, 1000);

function openTopUpModal()  { document.getElementById('walletTopUpModal').style.display = 'flex'; }
function closeTopUpModal() { document.getElementById('walletTopUpModal').style.display = 'none'; }
window.closeTopUpModal = closeTopUpModal;

function submitDeliverForm() {
  var otp = document.getElementById('otpInput').value.trim();
  if (!otp || otp.length < 4) { alert('Please enter the OTP from the customer.'); return; }
  var cb     = document.getElementById('cashCollectedCheck');
  var colInp = document.getElementById('codCollectedInput');
  var paidInp= document.getElementById('codPaidOnlineInput');
  if (cb && cb.checked) { colInp.value = 'true'; paidInp.value = 'false'; }
  document.getElementById('deliverForm').submit();
}

function enableDeliverButton() {
  var btn = document.getElementById('confirmDeliverBtn');
  if (btn) { btn.style.opacity = '1'; btn.style.cursor = 'pointer'; btn.style.pointerEvents = 'auto'; }
  var warn = document.getElementById('codWarningMsg');
  var sec  = document.getElementById('codPendingSection');
  if (warn) warn.style.display = 'none';
  if (sec)  sec.style.display  = 'none';
  var colInp = document.getElementById('codCollectedInput');
  if (colInp) colInp.value = 'true';
}
window.enableDeliverButton = enableDeliverButton;
function handleCashCollection(checked) {
	  var btn    = document.getElementById('confirmDeliverBtn');
	  var colInp = document.getElementById('codCollectedInput');
	  var warn   = document.getElementById('codWarningMsg');
	  if (!checked) {
	    if (btn)   { btn.style.opacity = '0.4'; btn.style.cursor = 'not-allowed'; btn.style.pointerEvents = 'none'; }
	    if (colInp)  colInp.value = 'false';
	    if (warn)    warn.style.display = 'block';
	    return;
	  }
	  colInp.value = 'true';
	  enableDeliverButton();
	}

function goOfflineAndTopUp() {
  fetch(CONTEXT_PATH + '/delivery', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: 'action=goOffline'
  }).catch(function() {});
  var badge = document.querySelector('.status-badge');
  if (badge) { badge.className = 'status-badge badge-break'; badge.textContent = '⏸ On Break'; }
  var needed = Math.ceil(COD_AMOUNT - WALLET_BALANCE);
  var msgEl  = document.getElementById('topUpMsg');
  if (msgEl) msgEl.innerHTML = 'Your wallet <b>₹' + WALLET_BALANCE.toFixed(2)
    + '</b> is less than COD amount <b>₹' + COD_AMOUNT.toFixed(2)
    + '</b>.<br>Minimum top-up needed: <b style="color:#0a7e74">₹' + needed + '</b>';
  var inp = document.getElementById('topUpAmount');
  if (inp) { inp.min = needed; inp.value = needed; }
  var blinkAlert = document.getElementById('walletBlinkAlert');
  if (blinkAlert) blinkAlert.style.display = 'flex';
  openTopUpModal();
}

window.submitTopUp = function() {
  var errDiv = document.getElementById('topUpModalErr');
  var amount = parseFloat(document.getElementById('topUpAmount').value || '0');
  var needed = COD_AMOUNT - WALLET_BALANCE;
  errDiv.style.display = 'none';
  if (!amount || amount <= 0) { errDiv.textContent = 'Please enter an amount.'; errDiv.style.display = 'block'; return; }
  if (amount < needed) { errDiv.textContent = 'Min ₹' + Math.ceil(needed); errDiv.style.display = 'block'; return; }
  fetch(CONTEXT_PATH + '/delivery', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: 'action=topUpWallet&amount=' + amount
  })
  .then(function(r) { return r.json(); })
  .then(function(data) {
    if (data.error) { errDiv.textContent = data.error; errDiv.style.display = 'block'; return; }
    closeTopUpModal();
    var topupAmountVal = document.getElementById('topUpAmount').value;
    var options = {
      key: data.key_id, amount: data.amount, currency: data.currency, order_id: data.rzp_order_id,
      name: 'BillSync', description: 'Wallet Top-Up', theme: { color: '#0a7e74' },
      handler: function(resp) {
        var form = document.createElement('form');
        form.method = 'POST';
        form.action = CONTEXT_PATH + '/delivery';
        var fields = {
          action: 'topUpSuccess', assignmentId: ASSIGNMENT_ID, topup_amount: topupAmountVal,
          razorpay_payment_id: resp.razorpay_payment_id,
          razorpay_order_id: resp.razorpay_order_id,
          razorpay_signature: resp.razorpay_signature
        };
        Object.entries(fields).forEach(function(entry) {
          var i = document.createElement('input');
          i.type = 'hidden'; i.name = entry[0]; i.value = entry[1];
          form.appendChild(i);
        });
        document.body.appendChild(form);
        form.submit();
      },
      modal: { ondismiss: function() { openTopUpModal(); } }
    };
    new Razorpay(options).open();
  })
  .catch(function() { errDiv.textContent = 'Network error.'; errDiv.style.display = 'block'; });
};

document.addEventListener('DOMContentLoaded', function() {
  var checkbox = document.getElementById('cashCollectedCheck');
  if (checkbox) {
    checkbox.addEventListener('change', function() { handleCashCollection(this.checked); });
  }

  var codSettled  = <%= codFullySettled %>;
  var isQrPaid    = <%= qrJustPaid %>;
  var isCODOrder  = <%= isCOD %>;
  var isDelivered = <%= isDelivered %>;

  // Non-COD orders: always enable immediately
  if (!isCODOrder) {
    enableDeliverButton();
  }
  // COD but already settled (online paid / QR paid / not COD at all)
  else if (codSettled || isQrPaid) {
    enableDeliverButton();
  }
  // COD not yet settled: button stays disabled until checkbox ticked

  var isCOD       = <%= isCOD %>;
  var isDelivered = <%= isDelivered %>;
  if (isCOD && !isDelivered && !codSettled) {
    var timer = setInterval(function() {
      fetch(CONTEXT_PATH + '/delivery?action=checkPaymentStatus&assignmentId=<%= a.getAssignmentId() %>')
        .then(function(r) { return r.json(); })
        .then(function(d) { if (d.paidOnline) { enableDeliverButton(); clearInterval(timer); } })
        .catch(function() {});
    }, 8000);
  }

  var otpInput = document.getElementById('otpInput');
  if (otpInput) {
    otpInput.addEventListener('input', function() { this.value = this.value.replace(/\D/g, ''); });
  }

  var urlParams = new URLSearchParams(window.location.search);
  if (urlParams.get('msg') === 'topUpSuccess') {
	    fetch(CONTEXT_PATH + '/delivery', {
	      method: 'POST',
	      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
	      body: 'action=goOnline'
	    }).then(function() {
	      var badge = document.querySelector('.status-badge');
	      if (badge) { badge.className = 'status-badge badge-online'; badge.textContent = '🟢 Online'; }
	      WALLET_BALANCE = parseFloat('<%= walletBalance.toPlainString() %>') || 0;
	      if (WALLET_BALANCE >= COD_AMOUNT) enableDeliverButton();
	    }).catch(function() {});
	  }

	  // Post-delivery: if wallet is low after a COD delivery, go offline and alert
	  if (urlParams.get('msg') === 'delivered' && WALLET_BALANCE < COD_AMOUNT) {
	    fetch(CONTEXT_PATH + '/delivery', {
	      method: 'POST',
	      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
	      body: 'action=goOffline'
	    }).catch(function() {});
	    var badge = document.querySelector('.status-badge');
	    if (badge) { badge.className = 'status-badge badge-break'; badge.textContent = '⏸ On Break'; }
	    var needed = Math.ceil(COD_AMOUNT - WALLET_BALANCE);
	    alert(
	  	      '⚠️ Your wallet balance (₹' + WALLET_BALANCE.toFixed(2) + ') is low.\n\n' +
	  	      'You have been set offline. Please top up at least ₹' + needed + ' from your wallet page to go online again.'
	  	    );
	  	  }
	  });
	  </script>
</body>
</html>
