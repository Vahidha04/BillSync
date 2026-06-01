<%@ page contentType="text/html;charset=UTF-8" %>
<%@ page import="com.sibs.dao.BillDAO, com.sibs.model.Bill, com.sibs.model.BillItem, java.util.List, java.math.BigDecimal" %>
<%@ page import="com.sibs.dao.DBConnection, java.sql.*" %>
<%
    Integer customerId = (Integer) session.getAttribute("customerId");
    if (customerId == null) { response.sendRedirect("login.jsp"); return; }

    BillDAO billDAO  = new BillDAO();
    List<Bill> bills = billDAO.getBillsByCustomer(customerId);

    /* Flash messages */
    String successMsg = (String) session.getAttribute("requestSuccess");
    String errorMsg   = (String) session.getAttribute("requestError");
    session.removeAttribute("requestSuccess");
    session.removeAttribute("requestError");

    /* Payment failure details */
    String paymentError  = (String)  session.getAttribute("paymentError");
    Integer retryBillId  = (Integer) session.getAttribute("retryBillId");
    session.removeAttribute("paymentError");

    /* Wallet balance */
    double walletBalance = com.sibs.servlet.WalletServlet.getBalance(customerId);

    java.text.SimpleDateFormat sdf     = new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a");
    java.text.SimpleDateFormat dateFmt = new java.text.SimpleDateFormat("dd MMM yyyy");
    java.text.SimpleDateFormat timeFmt = new java.text.SimpleDateFormat("hh:mm a");

    /* Fetch OTPs for OUT_FOR_DELIVERY orders */
    java.util.Map<Integer, String> deliveryOtps = new java.util.HashMap<>();
    try (Connection otpConn = DBConnection.getConnection();
         PreparedStatement otpPs = otpConn.prepareStatement(
             "SELECT b.bill_id, b.delivery_otp " +
             "FROM bills b " +
             "JOIN delivery_assignments da ON da.order_id = b.bill_id " +
             "WHERE da.delivery_status = 'OUT_FOR_DELIVERY' " +
             "AND b.delivery_otp IS NOT NULL " +
             "AND b.customer_id = ?")) {
        otpPs.setInt(1, customerId);
        try (ResultSet otpRs = otpPs.executeQuery()) {
            while (otpRs.next()) {
                deliveryOtps.put(otpRs.getInt("bill_id"), otpRs.getString("delivery_otp"));
            }
        }
    } catch (Exception ignored) {}
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1.0"/>
<title>My Orders — BillSync</title>
<link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@500;600;700&family=DM+Sans:ital,wght@0,300;0,400;0,500;0,600;0,700;1,400&display=swap" rel="stylesheet">
<style>
:root {
  --teal:          #0a7e74;
  --teal-dark:     #085c55;
  --teal-light:    #e8f5f3;
  --teal-mid:      #b2dbd7;
  --gold:          #f0c040;
  --gold-dark:     #c9a020;
  --bg:            #f0f4f3;
  --surface:       #ffffff;
  --surface2:      #f8fafa;
  --border:        #dde8e6;
  --border-strong: #b2cec9;
  --text:          #0f2421;
  --text2:         #2e4e4a;
  --muted:         #5a7a77;
  --success:       #1a8a45;
  --success-lt:    #e6f5ec;
  --danger:        #c0392b;
  --danger-lt:     #fdf0ee;
  --warning:       #b87800;
  --warning-lt:    #fffbf0;
  --blue:          #185fa5;
  --blue-lt:       #e0f0ff;
  --purple:        #7c3aed;
  --purple-lt:     #ede9fe;
  --track-done:    #0a7e74;
  --track-active:  #f0c040;
  --track-pending: #dde8e6;
  --radius:        14px;
  --radius-sm:     9px;
  --shadow-sm:     0 1px 4px rgba(10,126,116,0.07);
  --shadow-md:     0 4px 20px rgba(10,126,116,0.11);
  --shadow-lg:     0 12px 40px rgba(10,126,116,0.15);
}
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
body {
  font-family: 'DM Sans', sans-serif;
  background: var(--bg);
  color: var(--text);
  min-height: 100vh;
  line-height: 1.5;
}
header {
  background: var(--teal);
  padding: 0 28px;
  height: 60px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-bottom: 3px solid var(--gold);
  position: sticky;
  top: 0;
  z-index: 200;
  box-shadow: 0 2px 16px rgba(10,40,38,0.18);
}
.header-brand { font-family: 'Playfair Display', serif; font-size: 1.35rem; color: #fff; letter-spacing: -.01em; }
.header-brand span { color: var(--gold); }
header nav { display: flex; align-items: center; gap: 6px; }
header a {
  color: rgba(255,255,255,0.85);
  font-size: .82rem;
  font-weight: 500;
  text-decoration: none;
  padding: 6px 14px;
  border-radius: 20px;
  border: 1px solid rgba(255,255,255,0.2);
  transition: all .2s;
}
header a:hover { background: rgba(255,255,255,0.15); color: #fff; border-color: rgba(255,255,255,0.4); }
.container { max-width: 940px; margin: 0 auto; padding: 28px 18px 60px; }
.alert {
  padding: 13px 16px;
  border-radius: var(--radius-sm);
  margin-bottom: 16px;
  font-size: .88rem;
  font-weight: 500;
  display: flex;
  align-items: center;
  gap: 10px;
  animation: slideDown .3s ease;
}
@keyframes slideDown { from { opacity:0; transform:translateY(-8px); } to { opacity:1; transform:translateY(0); } }
.alert-success { background: var(--success-lt); border: 1px solid #a8d5b8; color: #155a30; }
.alert-danger  { background: var(--danger-lt);  border: 1px solid #e8b4ad; color: #8b2010; }
.wallet-bar {
  display: flex;
  align-items: center;
  gap: 16px;
  background: linear-gradient(135deg, #5b21b6 0%, #7c3aed 60%, #9d4edd 100%);
  border-radius: var(--radius);
  padding: 18px 24px;
  margin-bottom: 24px;
  box-shadow: 0 6px 24px rgba(124,58,237,0.22);
  position: relative;
  overflow: hidden;
}
.wallet-bar::after { content: '💳'; position: absolute; right: 20px; font-size: 4rem; opacity: .08; pointer-events: none; }
.wallet-icon { font-size: 2.2rem; flex-shrink: 0; }
.wallet-label { font-size: .7rem; font-weight: 700; text-transform: uppercase; letter-spacing: .1em; color: rgba(255,255,255,.65); margin-bottom: 3px; }
.wallet-amount { font-family: 'Playfair Display', serif; font-size: 1.8rem; font-weight: 700; color: #fff; line-height: 1; }
.wallet-sub { font-size: .73rem; color: rgba(255,255,255,.6); margin-top: 4px; }
.section-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 18px; }
.section-head h2 { font-family: 'Playfair Display', serif; font-size: 1.2rem; color: var(--teal-dark); display: flex; align-items: center; gap: 8px; }
.order-count { font-size: .78rem; color: var(--muted); background: var(--teal-light); border: 1px solid var(--teal-mid); padding: 4px 12px; border-radius: 20px; font-weight: 600; }
.order-card {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  padding: 22px;
  margin-bottom: 16px;
  box-shadow: var(--shadow-sm);
  transition: box-shadow .2s, border-color .2s, transform .15s;
  animation: cardIn .35s ease both;
}
.order-card:hover { box-shadow: var(--shadow-md); border-color: var(--teal-mid); transform: translateY(-1px); }
@keyframes cardIn { from { opacity:0; transform:translateY(12px); } to { opacity:1; transform:translateY(0); } }
.b-partial-cancel { background: #fff3e0; color: #e65100; border: 1px solid #ffcc80; }
.cancelled-item-row {
  display: flex; align-items: center; gap: 10px;
  padding: 8px 12px;
  background: #fdf0ee;
  border: 1px solid #e8b4ad;
  border-radius: 8px;
  margin-bottom: 6px;
  font-size: .82rem;
}
.cancelled-item-row .ci-name { font-weight: 600; color: #8b2010; flex: 1; }
.cancelled-item-row .ci-meta { color: #a33; font-size: .76rem; }
.ci-refund-badge {
  background: #f0fdf4; color: #166534;
  border: 1px solid #bbf7d0;
  border-radius: 6px; padding: 2px 8px;
  font-size: .72rem; font-weight: 700;
  white-space: nowrap;
}
.partial-cancel-bar {
  display: flex; align-items: flex-start; gap: 10px;
  background: #fff8f0;
  border: 1.5px solid #ffcc80;
  border-radius: 10px;
  padding: 12px 16px;
  margin-bottom: 12px;
}
.partial-cancel-bar .pc-title { font-weight: 700; font-size: .88rem; color: #e65100; }
.partial-cancel-bar .pc-sub   { font-size: .78rem; color: #bf360c; margin-top: 3px; }
.order-header { display: flex; justify-content: space-between; align-items: flex-start; flex-wrap: wrap; gap: 12px; margin-bottom: 16px; }
.order-id { font-weight: 700; font-size: 1rem; color: var(--teal); font-family: 'Playfair Display', serif; }
.order-date { font-size: .74rem; color: var(--muted); margin-top: 2px; }
.badges-row { display: flex; gap: 6px; flex-wrap: wrap; align-items: center; }
.eta-bar {
  display: flex;
  align-items: center;
  gap: 12px;
  background: linear-gradient(90deg, var(--warning-lt), #fff9e6);
  border: 1.5px solid #fde68a;
  border-radius: 10px;
  padding: 12px 16px;
  margin-bottom: 14px;
  position: relative;
  overflow: hidden;
}
.eta-bar:not(.delivered):not(.cancelled)::before {
  content: '';
  position: absolute;
  inset: 0;
  background: linear-gradient(90deg, transparent 0%, rgba(255,255,255,0.5) 50%, transparent 100%);
  background-size: 200% 100%;
  animation: etaShimmer 2.5s infinite;
  pointer-events: none;
}
@keyframes etaShimmer { 0% { background-position: -200% 0; } 100% { background-position: 200% 0; } }
.eta-icon { font-size: 1.5rem; flex-shrink: 0; }
.eta-label { font-size: .68rem; font-weight: 700; text-transform: uppercase; letter-spacing: .07em; color: var(--warning); margin-bottom: 2px; }
.eta-value { font-size: .96rem; font-weight: 700; color: var(--text); }
.eta-sub   { font-size: .73rem; color: var(--muted); margin-top: 2px; }
.eta-bar.delivered { background: linear-gradient(90deg, var(--success-lt), #f0fff4); border-color: #a8d5b8; }
.eta-bar.delivered .eta-label { color: var(--success); }
.eta-bar.delivered .eta-value { color: var(--success); }
.eta-bar.delivered::before    { display: none; }
.eta-bar.cancelled { background: var(--danger-lt); border-color: #e8b4ad; }
.eta-bar.cancelled .eta-label { color: var(--danger); }
.eta-bar.cancelled .eta-value { color: var(--danger); }
.eta-bar.cancelled::before    { display: none; }
.badge {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 4px 12px;
  border-radius: 20px;
  font-size: .74rem;
  font-weight: 700;
  letter-spacing: .02em;
  white-space: nowrap;
}
.b-pending      { background: #fff8e0; color: #7a5c00; border: 1px solid #e8d070; }
.b-confirmed    { background: var(--blue-lt); color: #0c4080; border: 1px solid #90c0f0; }
.b-packed       { background: var(--purple-lt); color: #5b21b6; border: 1px solid #c4b5fd; }
.b-out          { background: #fff8e0; color: #92400e; border: 1px solid #fde68a; }
.b-delivered    { background: var(--success-lt); color: #155a30; border: 1px solid #a8d5b8; }
.b-cancelled    { background: var(--danger-lt); color: #8b2010; border: 1px solid #e8b4ad; }
.b-refund-req   { background: #fce7f3; color: #9d174d; border: 1px solid #fbcfe8; }
.b-refunded     { background: #f0fdf4; color: #166534; border: 1px solid #bbf7d0; }
.b-replace-req  { background: var(--purple-lt); color: #6d28d9; border: 1px solid #ddd6fe; }
.b-replace-dis  { background: #d1fae5; color: #065f46; border: 1px solid #6ee7b7; }
.b-cancel-req   { background: #ffedd5; color: #9a3412; border: 1px solid #fed7aa; }
.b-paid         { background: var(--success-lt); color: #155a30; border: 1px solid #a8d5b8; }
.b-cod          { background: #fff8e0; color: #7a5c00; border: 1px solid #e8d070; }
.b-failed       { background: var(--danger-lt); color: #8b2010; border: 1px solid #e8b4ad; }
.mini-track { display: flex; align-items: center; margin: 18px 0 14px; padding: 0 2px; }
.mt-item { display: flex; flex-direction: column; align-items: center; position: relative; z-index: 2; }
.mt-step {
  width: 36px; height: 36px;
  border-radius: 50%;
  background: var(--track-pending);
  display: flex; align-items: center; justify-content: center;
  font-size: .95rem;
  border: 2.5px solid #fff;
  box-shadow: 0 0 0 2.5px var(--track-pending);
  transition: background .4s, box-shadow .4s;
}
.mt-step.done   { background: var(--track-done); box-shadow: 0 0 0 2.5px var(--track-done); }
.mt-step.active { background: var(--track-active); box-shadow: 0 0 0 2.5px var(--track-active); animation: pulse 1.5s infinite; }
@keyframes pulse { 0%,100% { box-shadow: 0 0 0 2.5px var(--track-active); } 50% { box-shadow: 0 0 0 7px rgba(240,192,64,.2); } }
.mt-line { flex: 1; height: 4px; background: var(--track-pending); margin: 0 -3px; margin-bottom: 22px; border-radius: 2px; transition: background .4s; }
.mt-line.done { background: var(--track-done); }
.mt-label { font-size: .66rem; margin-top: 6px; font-weight: 600; color: var(--muted); text-align: center; white-space: nowrap; }
.mt-label.done   { color: var(--teal); }
.mt-label.active { color: var(--warning); }
.otp-box {
  display: flex; align-items: center; gap: 16px;
  background: linear-gradient(90deg, var(--teal-light), #f0fff9);
  border: 2px solid var(--teal);
  border-radius: 10px;
  padding: 14px 18px;
  margin: 12px 0;
}
.otp-code { font-size: 1.8rem; font-weight: 800; letter-spacing: .4em; color: var(--teal); font-family: 'Courier New', monospace; }
.otp-label { font-size: .7rem; font-weight: 700; text-transform: uppercase; letter-spacing: .06em; color: var(--teal-dark); margin-bottom: 3px; }
.otp-sub { font-size: .73rem; color: var(--muted); }
.info-box { border-radius: 9px; padding: 11px 14px; margin: 10px 0; display: flex; gap: 10px; align-items: flex-start; }
.info-box-warn    { background: #fdf2f2; border: 1px solid #f1aeb5; }
.info-box-pending { background: var(--warning-lt); border: 1px solid #fde68a; }
.info-box-title   { font-weight: 700; font-size: .84rem; }
.info-box-title.danger  { color: var(--danger); }
.info-box-title.warning { color: #92400e; }
.info-box-sub     { font-size: .76rem; margin-top: 2px; }
.info-box-sub.danger  { color: #a33; }
.info-box-sub.warning { color: var(--warning); }
.info-box-icon { font-size: 1.2rem; flex-shrink: 0; margin-top: 1px; }
.note-inline {
  display: inline-flex; align-items: flex-start; gap: 6px;
  padding: 7px 12px; border-radius: 8px; font-size: .8rem; font-weight: 600;
}
.note-inline.danger  { background: var(--danger-lt); color: #8b2010; border: 1px solid #e8b4ad; }
.note-inline.pending { background: var(--warning-lt); color: #7a5c00; border: 1px solid #fde68a; }
.note-inline.success { background: var(--success-lt); color: #155a30; border: 1px solid #a8d5b8; }
.note-inline.info    { background: var(--blue-lt); color: #0c4080; border: 1px solid #90c0f0; }
.cancelled-notice { display: flex; align-items: center; gap: 8px; color: var(--danger); font-size: .84rem; font-weight: 600; padding: 8px 0 12px; }
.order-meta { display: flex; gap: 20px; flex-wrap: wrap; margin-top: 14px; padding-top: 14px; border-top: 1px solid var(--border); }
.meta-item .lbl { font-size: .67rem; text-transform: uppercase; color: var(--muted); letter-spacing: .05em; font-weight: 600; }
.meta-item .val { font-size: .88rem; font-weight: 500; color: var(--text); margin-top: 2px; }
.total-val { color: var(--teal); font-weight: 700; font-size: .95rem !important; }
.order-actions { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 14px; }
.btn {
  padding: 7px 16px; border-radius: 8px; font-size: .81rem; font-weight: 600;
  cursor: pointer; border: none; text-decoration: none;
  display: inline-flex; align-items: center; gap: 5px;
  transition: opacity .15s, box-shadow .15s, transform .1s;
  white-space: nowrap;
}
.btn:hover { opacity: .88; box-shadow: 0 3px 10px rgba(0,0,0,.12); transform: translateY(-1px); }
.btn:active { transform: translateY(0); }
.btn-teal    { background: var(--teal); color: #fff; }
.btn-blue    { background: var(--blue); color: #fff; }
.btn-purple  { background: var(--purple); color: #fff; }
.btn-success { background: var(--success); color: #fff; }
.btn-outline { background: transparent; border: 1.5px solid var(--teal); color: var(--teal); }
.btn-outline:hover { background: var(--teal); color: #fff; }
.btn-danger  { background: transparent; border: 1.5px solid var(--danger); color: var(--danger); }
.btn-danger:hover { background: var(--danger); color: #fff; }
.btn-gray    { background: var(--bg); color: var(--text); border: 1px solid var(--border); }
.btn-warn    { background: #b87800; color: #fff; }
.empty-state { text-align: center; padding: 60px 20px; color: var(--muted); }
.empty-state .icon { font-size: 3.5rem; margin-bottom: 14px; display: block; }
.empty-state p { font-size: .94rem; margin-bottom: 20px; }
.modal-overlay {
  display: none; position: fixed; inset: 0;
  background: rgba(8,22,20,0.6);
  z-index: 900; align-items: center; justify-content: center;
  backdrop-filter: blur(3px);
}
.modal-overlay.open { display: flex; }
.modal {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: var(--radius);
  padding: 28px 26px;
  max-width: 500px; width: 95vw;
  box-shadow: var(--shadow-lg);
  position: relative;
  max-height: 92vh; overflow-y: auto;
  animation: modalPop .22s ease;
}
@keyframes modalPop { from { opacity:0; transform:scale(.95) translateY(8px); } to { opacity:1; transform:scale(1) translateY(0); } }
.modal h3 { font-family: 'Playfair Display', serif; color: var(--teal); font-size: 1.15rem; margin-bottom: 5px; }
.modal-sub { font-size: .84rem; color: var(--muted); margin-bottom: 18px; line-height: 1.5; }
.modal-close {
  position: absolute; top: 16px; right: 18px;
  background: none; border: none; font-size: 1.4rem;
  cursor: pointer; color: var(--muted); line-height: 1;
  width: 32px; height: 32px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  transition: background .15s, color .15s;
}
.modal-close:hover { background: var(--danger-lt); color: var(--danger); }
.modal label {
  display: block; font-size: .76rem; font-weight: 700;
  color: var(--muted); text-transform: uppercase; letter-spacing: .05em;
  margin-bottom: 6px; margin-top: 14px;
}
.modal select, .modal textarea, .modal input[type="text"] {
  width: 100%; padding: 10px 12px;
  border: 1.5px solid var(--border); border-radius: 8px;
  font-size: .88rem; background: var(--surface2);
  color: var(--text); font-family: 'DM Sans', sans-serif; outline: none;
  transition: border-color .2s;
}
.modal select:focus, .modal textarea:focus { border-color: var(--teal); box-shadow: 0 0 0 3px rgba(10,126,116,0.1); }
.modal textarea { resize: vertical; min-height: 90px; }
.modal-actions { display: flex; gap: 9px; margin-top: 20px; justify-content: flex-end; }
.item-req-list {
  display: flex; flex-direction: column; gap: 8px;
  margin: 14px 0; max-height: 280px; overflow-y: auto;
  padding-right: 4px;
}
.item-req-row {
  display: flex; align-items: center; gap: 12px;
  padding: 12px 14px;
  border: 2px solid var(--border); border-radius: 10px;
  cursor: pointer;
  transition: border-color .15s, background .15s;
  user-select: none;
}
.item-req-row:hover { border-color: var(--teal-mid); background: var(--teal-light); }
.item-req-row.checked { border-color: var(--teal); background: var(--teal-light); }
.item-req-row input[type="checkbox"] { width: 18px; height: 18px; accent-color: var(--teal); cursor: pointer; flex-shrink: 0; }
.item-req-name { font-weight: 600; font-size: .88rem; color: var(--text); }
.item-req-meta { font-size: .76rem; color: var(--muted); margin-top: 2px; }
.item-req-price { font-weight: 700; color: var(--teal); font-size: .88rem; white-space: nowrap; }
.select-all-bar { display: flex; align-items: center; justify-content: space-between; padding: 6px 0; margin-bottom: 4px; }
.select-all-btn { font-size: .77rem; font-weight: 600; color: var(--teal); background: none; border: none; cursor: pointer; text-decoration: underline; }
.req-total-bar {
  display: flex; justify-content: space-between; align-items: center;
  background: var(--teal-light); border: 1px solid var(--teal-mid);
  border-radius: 8px; padding: 9px 14px; margin: 10px 0;
  font-size: .84rem;
}
.req-total-label { color: var(--muted); font-weight: 500; }
.req-total-val { font-weight: 700; color: var(--teal); font-size: .95rem; }
.pay-popup { display:none; position:fixed; inset:0; background:rgba(0,0,0,.6); z-index:1000; align-items:center; justify-content:center; backdrop-filter:blur(4px); }
.pay-popup.open { display:flex; }
.pay-popup-box { background: var(--surface); border-radius: var(--radius); padding: 36px 32px; max-width: 440px; width: 95vw; text-align: center; box-shadow: var(--shadow-lg); }
.pay-popup-box .big-icon { font-size: 3rem; margin-bottom: 14px; }
.pay-popup-box h2 { font-family: 'Playfair Display', serif; color: var(--danger); font-size: 1.3rem; margin-bottom: 10px; }
.pay-popup-box p { font-size: .9rem; color: var(--muted); margin-bottom: 8px; }
.err-detail { font-size: .82rem; color: var(--muted); background: var(--bg); border-radius: 8px; padding: 8px 12px; margin: 12px 0 20px; }
.pay-popup-actions { display: flex; gap: 10px; justify-content: center; flex-wrap: wrap; }
.radio-group { display: flex; flex-direction: column; gap: 8px; margin-bottom: 8px; }
.radio-opt {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 14px;
  border: 1.5px solid var(--border);
  border-radius: 8px;
  cursor: pointer;
  font-size: .88rem;
  transition: border-color .15s, background .15s;
}
.radio-opt:has(input:checked) { border-color: var(--teal); background: var(--teal-light); }
.radio-opt input[type="radio"] { accent-color: var(--teal); }
.radio-opt small { color: var(--muted); display: block; font-size: .74rem; }
::-webkit-scrollbar { width: 5px; }
::-webkit-scrollbar-track { background: transparent; }
::-webkit-scrollbar-thumb { background: var(--teal-mid); border-radius: 10px; }
</style>
</head>
<body>

<header>
  <div class="header-brand">Bill<span>Sync</span></div>
  <nav>
    <a href="customerDashboard.jsp">← Dashboard</a>
    <a href="viewCart.jsp">🛒 Cart</a>
  </nav>
</header>

<div class="container">

  <%-- Flash alerts --%>
  <% if (successMsg != null) { %>
  <div class="alert alert-success">✔ <%= successMsg %></div>
  <% } %>
  <% if (errorMsg != null) { %>
  <div class="alert alert-danger">✖ <%= errorMsg %></div>
  <% } %>

  <%-- Wallet balance banner --%>
  <div class="wallet-bar">
    <div class="wallet-icon">💳</div>
    <div>
      <div class="wallet-label">Store Wallet Balance</div>
      <div class="wallet-amount">₹<%= String.format("%.2f", walletBalance) %></div>
      <div class="wallet-sub">Automatically applied on refunds &amp; reorders</div>
    </div>
  </div>

  <div class="section-head">
    <h2>📦 Your Orders</h2>
    <span class="order-count"><%= bills != null ? bills.size() : 0 %> order<%= (bills == null || bills.size() != 1) ? "s" : "" %></span>
  </div>

  <%
    if (bills == null || bills.isEmpty()) {
  %>
  <div class="order-card">
    <div class="empty-state">
      <span class="icon">🛒</span>
      <p>You haven't placed any orders yet.</p>
      <a href="customerDashboard.jsp?tab=products" class="btn btn-teal">Browse Products →</a>
    </div>
  </div>
  <%
    } else {
      int cardDelay = 0;
      for (Bill b : bills) {
          String os  = b.getOrderStatus()   != null ? b.getOrderStatus()   : "PENDING";
          String ps  = b.getPaymentStatus() != null ? b.getPaymentStatus() : "";
          String pm  = b.getPaymentMethod() != null ? b.getPaymentMethod() : "";

          boolean isCod        = "COD".equalsIgnoreCase(pm);
          boolean isOnline     = !isCod;
          boolean isPaid       = "PAID".equalsIgnoreCase(ps);
          boolean isDelivered  = "DELIVERED".equalsIgnoreCase(os);
          boolean isCancelled  = "CANCELLED".equalsIgnoreCase(os) || "REFUNDED".equalsIgnoreCase(os);
          boolean isPayFailed  = "FAILED".equalsIgnoreCase(ps);
          boolean isPayPending = "PENDING".equalsIgnoreCase(ps) && !isCod;
          boolean isShipped    = "OUT_FOR_DELIVERY".equalsIgnoreCase(os) || "SHIPPED".equalsIgnoreCase(os);
          boolean isPickedUp   = isShipped;
          boolean canRetry     = isOnline && (isPayFailed || isPayPending);

          double delivCharge = 0;
          try { delivCharge = b.getDeliveryCharge().doubleValue(); } catch (Exception ignored2) {}
          double grandTotal  = b.getTotalAmount() + delivCharge;

          double walletUsed = 0;
          try {
              java.math.BigDecimal wu = b.getWalletAmountUsed();
              if (wu != null) walletUsed = wu.doubleValue();
          } catch (Exception ignored5) {}
          boolean isPaidViaWallet   = walletUsed > 0;
          boolean fullyPaidByWallet = isPaidViaWallet && walletUsed >= grandTotal;

          boolean canCancel = !isDelivered && !isCancelled
                  && !"REFUND_REQUESTED".equalsIgnoreCase(os)
                  && !"REPLACEMENT_REQUESTED".equalsIgnoreCase(os)
                  && !"REFUNDED".equalsIgnoreCase(os)
                  && !"REPLACEMENT_DISPATCHED".equalsIgnoreCase(os)
                  && !"CANCEL_REQUESTED".equalsIgnoreCase(os);

          boolean canRefund = isDelivered
                  && !isCancelled
                  && (isPaid || isCod || isPaidViaWallet)
                  && !"REFUND_REQUESTED".equalsIgnoreCase(os)
                  && !"REFUNDED".equalsIgnoreCase(os)
                  && !"REPLACEMENT_REQUESTED".equalsIgnoreCase(os)
                  && !"REPLACEMENT_DISPATCHED".equalsIgnoreCase(os)
                  && !"CANCEL_REQUESTED".equalsIgnoreCase(os);

          boolean canReplace = isDelivered
                  && !isCancelled
                  && !"REPLACEMENT_REQUESTED".equalsIgnoreCase(os)
                  && !"REPLACEMENT_DISPATCHED".equalsIgnoreCase(os);

          boolean canItemCancel = !isCancelled
                  && !isDelivered
                  && (isPaid || isCod || isPaidViaWallet)
                  && !isPayFailed
                  && !isPayPending
                  && !"CANCEL_REQUESTED".equalsIgnoreCase(os)
                  && !"REFUND_REQUESTED".equalsIgnoreCase(os);
          if ("PARTIAL_CANCEL".equalsIgnoreCase(os)) {
              canItemCancel = true;
          }

          String psBadge, psLabel;
          if (isPaid) {
              psBadge = "b-paid"; psLabel = "✅ PAID";
          } else if (isCod && fullyPaidByWallet) {
              psBadge = "b-paid"; psLabel = "💳 Wallet Paid";
          } else if (isCod && isPaidViaWallet) {
              psBadge = "b-cod"; psLabel = "💳+💵 Partial Wallet";
          } else if (isCod) {
              psBadge = "b-cod"; psLabel = "💵 COD";
          } else if (isPayFailed) {
              psBadge = "b-failed"; psLabel = ps.isEmpty() ? "FAILED" : ps;
          } else {
              psBadge = "b-pending"; psLabel = ps.isEmpty() ? "PENDING" : ps;
          }

          String dateStr = b.getBillDate() != null ? sdf.format(b.getBillDate()) : "–";
          String payType = (isOnline && isPaid) ? "PAID_ONLINE" : (canRetry ? "UNPAID" : "COD_OR_FREE");

          int step = 0;
          if ("CONFIRMED".equalsIgnoreCase(os) || "PROCESSING".equalsIgnoreCase(os)) step = 1;
          else if ("PACKED".equalsIgnoreCase(os))    step = 2;
          else if (isShipped)                        step = 3;
          else if (isDelivered)                      step = 4;

          String etaText  = "";
          String etaClass = "";
          String etaIcon  = "🕐";
          String etaSub   = "";
          java.util.Date now = new java.util.Date();
          os = (b.getOrderStatus() != null) ? b.getOrderStatus() : "PENDING";

          if ("DELIVERED".equalsIgnoreCase(os)) {
              etaText = "Delivered Successfully"; etaClass = "delivered"; etaIcon = "✅";
              etaSub  = "Your fresh produce has been delivered";
          } else if ("CANCELLED".equalsIgnoreCase(os)) {
              etaText = "Order Cancelled"; etaClass = "cancelled"; etaIcon = "✖";
              etaSub  = "This order will not be delivered";
          } else if ("PARTIAL_CANCEL".equalsIgnoreCase(os)) {
              etaText = "Partially Cancelled"; etaClass = "cancelled"; etaIcon = "⚠️";
              etaSub  = "Some items removed. Remaining items are en route.";
          } else if ("CANCEL_REQUESTED".equalsIgnoreCase(os)) {
              etaText = "Cancellation in Progress"; etaClass = "cancelled"; etaIcon = "⏳";
              etaSub  = "Staff will process your cancellation shortly";
          } else if ("SHIPPED".equalsIgnoreCase(os) || "OUT_FOR_DELIVERY".equalsIgnoreCase(os)) {
              java.util.Calendar etaCal = java.util.Calendar.getInstance();
              etaCal.add(java.util.Calendar.MINUTE, 15);
              long elapsedMin = (now.getTime() - (b.getBillDate() != null ? b.getBillDate().getTime() : now.getTime())) / 60000;
              long minsLeft   = Math.max(5, 15 - (elapsedMin % 15));
              etaText = "Arriving in ~" + minsLeft + " min"; etaIcon = "🛵";
              etaSub  = "Rider is on the way · Est. arrival by " + timeFmt.format(etaCal.getTime());
          } else {
              int minsToAdd = 60;
              if      ("PACKED".equalsIgnoreCase(os))     minsToAdd = 20;
              else if ("PROCESSING".equalsIgnoreCase(os)) minsToAdd = 40;
              else if ("CONFIRMED".equalsIgnoreCase(os))  minsToAdd = 50;
              java.util.Calendar etaCal = java.util.Calendar.getInstance();
              if (b.getBillDate() != null) etaCal.setTime(b.getBillDate());
              etaCal.add(java.util.Calendar.MINUTE, minsToAdd);
              java.util.Date etaDate = etaCal.getTime();
              long diffMin = (etaDate.getTime() - now.getTime()) / 60000;
              if (diffMin <= 0) {
                  etaText = "Arriving any moment!"; etaIcon = "🛵";
                  etaSub  = "Your order is on its way · was due by " + timeFmt.format(etaDate);
              } else if (diffMin <= 10) {
                  etaText = "Less than 10 mins away"; etaIcon = "🛵";
                  etaSub  = "Almost there! · Est. by " + timeFmt.format(etaDate);
              } else if (diffMin <= 30) {
                  etaText = "~" + diffMin + " minutes"; etaIcon = "📦";
                  etaSub  = "Being packed & dispatched · Est. by " + timeFmt.format(etaDate);
              } else {
                  etaText = "~" + diffMin + " minutes"; etaIcon = "🥦";
                  etaSub  = "Fresh produce being picked & packed · Est. by " + timeFmt.format(etaDate);
              }
          }

          String osBadge = "b-pending";
          switch (os.toUpperCase()) {
            case "CONFIRMED": case "PROCESSING": osBadge = "b-confirmed"; break;
            case "PACKED":                       osBadge = "b-packed";    break;
            case "OUT_FOR_DELIVERY": case "SHIPPED": osBadge = "b-out";   break;
            case "DELIVERED":                    osBadge = "b-delivered"; break;
            case "CANCELLED":                    osBadge = "b-cancelled"; break;
            case "PARTIAL_CANCEL":               osBadge = "b-partial-cancel"; break;
            case "REFUND_REQUESTED":             osBadge = "b-refund-req"; break;
            case "REFUNDED":                     osBadge = "b-refunded";  break;
            case "REPLACEMENT_REQUESTED":        osBadge = "b-replace-req"; break;
            case "REPLACEMENT_DISPATCHED":       osBadge = "b-replace-dis"; break;
            case "CANCEL_REQUESTED":             osBadge = "b-cancel-req"; break;
          }

          String cancelWarningJs = isPickedUp
              ? "Your order is already out for delivery. A cancellation request will be sent to the delivery partner — you may need to return the item at the door."
              : "";

          // ── Fetch bill items ──────────────────────────────────────────
          java.util.List<com.sibs.model.BillItem> billItemsList = new java.util.ArrayList<>();
          java.util.List<Object[]> cancelledItems = new java.util.ArrayList<>();
          if ("PARTIAL_CANCEL".equalsIgnoreCase(os)) {
              try (Connection ciConn = DBConnection.getConnection();
                   PreparedStatement ciPs = ciConn.prepareStatement(
                       "SELECT bi.product_name, bi.cancelled_qty, bi.unit_price, " +
                       "       oir.refund_dest, oir.refund_amount " +
                       "FROM bill_items bi " +
                       "LEFT JOIN order_item_requests oir ON oir.bill_item_id=bi.id " +
                       "    AND oir.status='APPROVED' AND oir.request_type='CANCEL' " +
                       "WHERE bi.bill_id=? AND bi.item_status='CANCELLED'")) {
                  ciPs.setInt(1, b.getBillId());
                  try (ResultSet ciRs = ciPs.executeQuery()) {
                      while (ciRs.next()) {
                          cancelledItems.add(new Object[]{
                              ciRs.getString("product_name"),
                              ciRs.getInt("cancelled_qty"),
                              ciRs.getDouble("unit_price"),
                              ciRs.getString("refund_dest"),
                              ciRs.getDouble("refund_amount")
                          });
                      }
                  }
              } catch (Exception ignored4) {}
          }
          try {
              Bill fullBill = billDAO.getBillWithItems(b.getBillId());
              if (fullBill != null && fullBill.getItems() != null)
                  billItemsList = fullBill.getItems();
          } catch (Exception ignored3) {}

          // ── Build itemsJson — count active items for delivery logic ──
          StringBuilder itemsJson = new StringBuilder("[");
          boolean firstItem = true;
          int activeItemCount = 0;

          for (int ii = 0; ii < billItemsList.size(); ii++) {
              com.sibs.model.BillItem bi = billItemsList.get(ii);
              if ("CANCELLED".equalsIgnoreCase(bi.getItemStatus())) continue;
              activeItemCount++;

              if (!firstItem) itemsJson.append(",");
              firstItem = false;

              String safeName = bi.getProductName() != null
                  ? bi.getProductName()
                      .replace("\\", "\\\\")
                      .replace("\"", "\\\"")
                      .replace("\n", " ")
                      .replace("\r", " ")
                      .replace("'",  "\\'")
                  : "";
              double lt = bi.getLineTotal() != null ? bi.getLineTotal().doubleValue() : 0;
              itemsJson.append("{")
                  .append("\"id\":").append(bi.getId()).append(",")
                  .append("\"name\":\"").append(safeName).append("\",")
                  .append("\"qty\":").append(bi.getQuantity()).append(",")
                  .append("\"lineTotal\":").append(String.format("%.2f", lt))
                  .append("}");
          }
          itemsJson.append("]");

          final int totalActiveItems = activeItemCount;

          // ── OTP ──────────────────────────────────────────────────────
          String delivOtp = deliveryOtps.get(b.getBillId());
          boolean showOtp = isShipped && delivOtp != null && !delivOtp.isBlank();
  %>

  <div class="order-card" style="animation-delay: <%= cardDelay %>ms">

    <div class="order-header">
      <div>
        <div class="order-id">#BILL-<%= b.getBillId() %></div>
        <div class="order-date">Placed on <%= dateStr %></div>
      </div>
      <div class="badges-row">
        <span class="badge <%= osBadge %>"><%= os.replace("_"," ") %></span>
        <span class="badge <%= psBadge %>"><%= psLabel %></span>
      </div>
    </div>

    <div class="eta-bar <%= etaClass %>">
      <div class="eta-icon"><%= etaIcon %></div>
      <div>
        <div class="eta-label">⏱ Estimated Delivery Time</div>
        <div class="eta-value"><%= etaText %></div>
        <div class="eta-sub"><%= etaSub %></div>
      </div>
    </div>

    <% if ("PARTIAL_CANCEL".equalsIgnoreCase(os)) { %>
    <div class="partial-cancel-bar">
      <div style="font-size:1.3rem;flex-shrink:0;">⚠️</div>
      <div>
        <div class="pc-title">Partial Cancellation Approved</div>
        <div class="pc-sub">Some items in this order have been cancelled. The remaining items will be delivered as scheduled.</div>
      </div>
    </div>
    <% if (!cancelledItems.isEmpty()) { %>
    <div style="margin:10px 0 14px;">
      <div style="font-size:.74rem;font-weight:700;text-transform:uppercase;letter-spacing:.05em;color:var(--muted);margin-bottom:8px;">Cancelled Items</div>
      <% for (Object[] ci : cancelledItems) {
           String ciName   = ci[0] != null ? (String)ci[0] : "Item";
           int    ciQty    = (int)ci[1];
           double ciPrice  = (double)ci[2];
           String ciDest   = ci[3] != null ? (String)ci[3] : "bank";
           double ciRefund = (double)ci[4];
      %>
      <div class="cancelled-item-row">
        <span style="font-size:1rem;">🚫</span>
        <div style="flex:1;">
          <div class="ci-name"><%= ciName %> × <%= ciQty %></div>
          <div class="ci-meta">₹<%= String.format("%.2f", ciPrice) %> × <%= ciQty %> = ₹<%= String.format("%.2f", ciPrice * ciQty) %></div>
        </div>
        <% if (ciRefund > 0) { %>
        <span class="ci-refund-badge">
          <%= "wallet".equalsIgnoreCase(ciDest) ? "💳 ₹" + String.format("%.2f",ciRefund) + " to Wallet" : "🏦 ₹" + String.format("%.2f",ciRefund) + " to Bank" %>
        </span>
        <% } %>
      </div>
      <% } %>
    </div>
    <% } %>
    <% } %>

    <% if (!isCancelled) { %>
    <div class="mini-track">
      <div class="mt-item">
        <div class="mt-step done">🛒</div>
        <div class="mt-label done">Placed</div>
      </div>
      <div class="mt-line <%= step >= 1 ? "done" : "" %>"></div>
      <div class="mt-item">
        <div class="mt-step <%= step >= 1 ? "done" : (step == 0 ? "active" : "") %>">✓</div>
        <div class="mt-label <%= step >= 1 ? "done" : (step == 0 ? "active" : "") %>">Confirmed</div>
      </div>
      <div class="mt-line <%= step >= 2 ? "done" : "" %>"></div>
      <div class="mt-item">
        <div class="mt-step <%= step >= 2 ? "done" : (step == 1 ? "active" : "") %>">📦</div>
        <div class="mt-label <%= step >= 2 ? "done" : (step == 1 ? "active" : "") %>">Packed</div>
      </div>
      <div class="mt-line <%= step >= 3 ? "done" : "" %>"></div>
      <div class="mt-item">
        <div class="mt-step <%= step >= 3 ? "done" : (step == 2 ? "active" : "") %>">🛵</div>
        <div class="mt-label <%= step >= 3 ? "done" : (step == 2 ? "active" : "") %>">On the Way</div>
      </div>
      <div class="mt-line <%= step >= 4 ? "done" : "" %>"></div>
      <div class="mt-item">
        <div class="mt-step <%= step >= 4 ? "done" : (step == 3 ? "active" : "") %>">🏠</div>
        <div class="mt-label <%= step >= 4 ? "done" : (step == 3 ? "active" : "") %>">Delivered</div>
      </div>
    </div>
    <% } else { %>
    <div class="cancelled-notice">✖ This order has been cancelled or refunded</div>
    <% } %>

    <% if (canCancel && isPickedUp) { %>
    <div class="info-box info-box-pending">
      <span class="info-box-icon">🚚</span>
      <div>
        <div class="info-box-title warning">Order is already out for delivery</div>
        <div class="info-box-sub warning">Cancelling now will notify the delivery partner. You may need to return the item at the door.</div>
      </div>
    </div>
    <% } %>

    <% if (showOtp) { %>
    <div class="otp-box">
      <div style="font-size:1.4rem;flex-shrink:0;">🔐</div>
      <div>
        <div class="otp-label">Delivery OTP — Share with your delivery partner</div>
        <div class="otp-code"><%= delivOtp %></div>
        <div class="otp-sub">Valid until delivery is confirmed. Do not share with anyone else.</div>
      </div>
    </div>
    <% } %>

    <% if (isPayFailed) { %>
    <div class="info-box info-box-warn">
      <span class="info-box-icon">⚠️</span>
      <div>
        <div class="info-box-title danger">Payment Failed or Incomplete</div>
        <div class="info-box-sub danger">Use "Retry Payment" below to confirm your order.</div>
      </div>
    </div>
    <% } else if (isPayPending && isOnline && !isPaidViaWallet) { %>
    <div class="info-box info-box-pending">
      <span class="info-box-icon">⏳</span>
      <div>
        <div class="info-box-title warning">Payment Pending</div>
        <div class="info-box-sub warning">Complete your payment to confirm this order.</div>
      </div>
    </div>
    <% } else if (isCod && !fullyPaidByWallet && !isDelivered && !isCancelled) { %>
    <div class="info-box info-box-pending">
      <span class="info-box-icon">💵</span>
      <div>
        <div class="info-box-title warning">
          Cash on Delivery: ₹<%= String.format("%.2f", Math.max(0, grandTotal - walletUsed)) %>
        </div>
        <% if (isPaidViaWallet && walletUsed > 0) { %>
        <div class="info-box-sub warning">
          💳 ₹<%= String.format("%.2f", walletUsed) %> already deducted from wallet. Remaining cash to pay on delivery.
        </div>
        <% } else { %>
        <div class="info-box-sub warning">Cash will be collected when your order arrives.</div>
        <% } %>
      </div>
    </div>
    <% } else if (isCod && fullyPaidByWallet && !isDelivered && !isCancelled) { %>
    <div class="info-box" style="background:#ede9fe;border:1px solid #c4b5fd;">
      <span class="info-box-icon">💳</span>
      <div>
        <div class="info-box-title" style="color:#5b21b6;">Fully Paid via Wallet (₹<%= String.format("%.2f", walletUsed) %>)</div>
        <div class="info-box-sub" style="color:#7c3aed;">No cash required on delivery.</div>
      </div>
    </div>
    <% } %>

    <% if ("CANCEL_REQUESTED".equalsIgnoreCase(os)) { %>
    <div style="margin:8px 0;"><span class="note-inline pending">⏳ Cancellation request submitted — staff have been notified</span></div>
    <% } else if ("PARTIAL_CANCEL".equalsIgnoreCase(os)) { %>
    <div style="margin:8px 0;"><span class="note-inline pending">⚠️ Some items cancelled — remaining items being delivered</span></div>
    <% } else if ("REFUND_REQUESTED".equalsIgnoreCase(os) || "REPLACEMENT_REQUESTED".equalsIgnoreCase(os)) { %>
    <div style="margin:8px 0;"><span class="note-inline info">🔍 Your request is under review by staff</span></div>
    <% } else if ("REFUNDED".equalsIgnoreCase(os)) { %>
    <div style="margin:8px 0;"><span class="note-inline success">✅ Refund has been processed</span></div>
    <% } else if ("REPLACEMENT_DISPATCHED".equalsIgnoreCase(os)) { %>
    <div style="margin:8px 0;"><span class="note-inline success">🚚 Replacement has been dispatched</span></div>
    <% } %>

    <div class="order-meta">
      <div class="meta-item">
        <div class="lbl">Grand Total</div>
        <div class="val total-val">₹<%= String.format("%.2f", grandTotal) %></div>
      </div>
      <% if (delivCharge > 0) { %>
      <div class="meta-item">
        <div class="lbl">Delivery</div>
        <div class="val">₹<%= String.format("%.2f", delivCharge) %></div>
      </div>
      <% } %>
      <div class="meta-item">
        <div class="lbl">Payment</div>
        <div class="val"><%= pm.isEmpty() ? "—" : pm %></div>
      </div>
      <% if (b.getShippingAddress() != null && !b.getShippingAddress().trim().isEmpty()) { %>
      <div class="meta-item">
        <div class="lbl">Deliver to</div>
        <div class="val" style="font-size:.8rem;max-width:200px;line-height:1.4;">
          <%
            String addr = b.getShippingAddress().replace("\n", " · ");
            out.print(addr.length() > 55 ? addr.substring(0, 55) + "…" : addr);
          %>
        </div>
      </div>
      <% } %>
      <div class="meta-item">
        <div class="lbl">Items</div>
        <div class="val"><%= billItemsList.size() %> item<%= billItemsList.size() != 1 ? "s" : "" %></div>
      </div>
    </div>

    <%-- ══ ACTION BUTTONS ══ --%>
    <div class="order-actions">
      <a href="billReceipt.jsp?billId=<%= b.getBillId() %>" class="btn btn-teal">🧾 View Receipt</a>
      <a href="invoiceGenerator.jsp?billId=<%= b.getBillId() %>" class="btn btn-gray">🖨 Print</a>

      <% if (canRetry) { %>
      <a href="razorpay?action=retrySetup&billId=<%= b.getBillId() %>" class="btn btn-warn">↩ Retry Payment</a>
      <% } %>

      <%-- Full order cancel (not shipped yet) --%>
      <% if (canCancel && !isPickedUp) { %>
      <button class="btn btn-danger"
              onclick="openCancelModal(<%= b.getBillId() %>, '<%= os %>', '<%= payType %>', '<%= cancelWarningJs %>')">
        ✕ Cancel Order
      </button>
      <% } %>

      <%-- Cancel request (already out for delivery) --%>
      <% if (canCancel && isPickedUp) { %>
      <button class="btn btn-warn"
              onclick="openCancelModal(<%= b.getBillId() %>, '<%= os %>', '<%= payType %>', '<%= cancelWarningJs %>')">
        ✕ Request Cancellation
      </button>
      <% } %>

      <%-- Item-level cancel: only for multiple items, pass 0 delivery (no delivery refund on partial cancel) --%>
      <% if (canItemCancel && billItemsList.size() > 1) { %>
      <button class="btn btn-warn"
              data-items='<%= itemsJson %>'
              onclick="openItemRequestModal(
                  <%= b.getBillId() %>,
                  'CANCEL',
                  JSON.parse(this.dataset.items),
                  <%= isOnline && isPaid %>,
                  0,
                  <%= totalActiveItems %>
              )">
        ✕ Cancel Items
      </button>
      <% } %>

      <%-- Full cancel: single item + canItemCancel but not canCancel --%>
      <% if (canItemCancel && billItemsList.size() == 1 && !canCancel) { %>
      <button class="btn btn-danger"
              onclick="openCancelModal(<%= b.getBillId() %>, '<%= os %>', '<%= payType %>', '<%= cancelWarningJs %>')">
        ✕ Cancel Order
      </button>
      <% } %>

      <%-- Refund — pass delivery charge and total active item count --%>
      <% if (canRefund) { %>
      <button class="btn btn-purple"
              data-items='<%= itemsJson %>'
              data-delivery='<%= String.format("%.2f", delivCharge) %>'
              data-total-items='<%= totalActiveItems %>'
              onclick="openItemRequestModal(
                  <%= b.getBillId() %>,
                  'REFUND',
                  JSON.parse(this.dataset.items),
                  <%= isOnline && isPaid %>,
                  parseFloat(this.dataset.delivery),
                  parseInt(this.dataset.totalItems)
              )">
        💰 Request Refund
      </button>
      <% } %>

      <%-- Replacement — no delivery charge involved --%>
      <% if (canReplace) { %>
      <button class="btn btn-success"
              data-items='<%= itemsJson %>'
              onclick="openItemRequestModal(
                  <%= b.getBillId() %>,
                  'REPLACEMENT',
                  JSON.parse(this.dataset.items),
                  false,
                  0,
                  <%= totalActiveItems %>
              )">
        🔄 Replace Item<%= billItemsList.size() > 1 ? "s" : "" %>
      </button>
      <% } %>

      <%-- Status labels when no action is possible --%>
      <% if ("CANCEL_REQUESTED".equalsIgnoreCase(os)) { %>
      <span class="note-inline pending" style="align-self:center;">⏳ Cancellation Requested</span>
      <% } else if ("REFUND_REQUESTED".equalsIgnoreCase(os) || "REFUND_PENDING".equalsIgnoreCase(os)) { %>
      <span class="note-inline info" style="align-self:center;">💰 Refund Under Review</span>
      <% } else if ("REPLACEMENT_REQUESTED".equalsIgnoreCase(os) || "REPLACEMENT_DISPATCHED".equalsIgnoreCase(os)) { %>
      <span class="note-inline success" style="align-self:center;">🔄 Replacement In Progress</span>
      <% } else if ("CANCELLED".equalsIgnoreCase(os)) { %>
      <span class="note-inline danger" style="align-self:center;">✕ Cancelled</span>
      <% } else if ("REFUNDED".equalsIgnoreCase(os)) { %>
      <span class="note-inline success" style="align-self:center;">✅ Refunded</span>
      <% } %>
    </div>

  </div><%-- /order-card --%>
  <%
        cardDelay += 60;
      }
    }
  %>

</div><!-- /container -->


<!-- ══ CANCEL MODAL ══ -->
<div class="modal-overlay" id="cancelModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('cancelModal')">×</button>
    <h3>✕ Cancel Order</h3>
    <p class="modal-sub" id="cancelModalNote"></p>
    <div id="cancelWarningBox"
         style="display:none;background:var(--warning-lt);border:1px solid #fde68a;
                border-radius:8px;padding:11px 14px;margin-bottom:14px;
                font-size:.83rem;color:#92400e;line-height:1.5;"></div>
    <form method="post" action="orderRequest">
      <input type="hidden" name="action"  value="cancel"/>
      <input type="hidden" name="orderId" id="cancelOrderId"/>
      <input type="hidden" name="payType" id="cancelPayType"/>
      <div id="cancelRefundDestWrap" style="display:none; margin-bottom:10px;">
        <label>Refund to *</label>
        <div class="radio-group">
          <label class="radio-opt">
            <input type="radio" name="refundDestination" value="wallet" checked>
            <span>💳 Store Wallet <small>(instant)</small></span>
          </label>
          <label class="radio-opt" id="cancelBankOpt">
            <input type="radio" name="refundDestination" value="bank">
            <span>🏦 Bank / Original Method <small>(3–7 business days)</small></span>
          </label>
        </div>
      </div>
      <label>Reason for cancellation *</label>
      <textarea name="reason" rows="3" placeholder="Please tell us why you're cancelling…" required></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray" onclick="closeModal('cancelModal')">Go Back</button>
        <button type="submit" class="btn" style="background:var(--danger);color:#fff;">Yes, Cancel Order</button>
      </div>
    </form>
  </div>
</div>


<!-- ══ ITEM REQUEST MODAL ══ -->
<div class="modal-overlay" id="itemRequestModal">
  <div class="modal" style="max-width:560px;">
    <button class="modal-close" onclick="closeModal('itemRequestModal')">×</button>
    <h3 id="itemReqTitle">Select Items</h3>
    <p class="modal-sub" id="itemReqSub"></p>
    <form method="post" action="orderItemRequest" id="itemReqForm">
      <input type="hidden" name="action"       value="submitItems"/>
      <input type="hidden" name="billId"        id="itemReqBillId"/>
      <input type="hidden" name="requestType"   id="itemReqType"/>
      <input type="hidden" name="autoProcess"   id="itemReqAutoProcess" value="false"/>
      <div class="select-all-bar">
        <span style="font-size:.78rem;color:var(--muted);font-weight:500;">Select items to include in your request:</span>
        <button type="button" class="select-all-btn" id="selectAllBtn" onclick="toggleSelectAll()">Select All</button>
      </div>
      <div class="item-req-list" id="itemReqList"></div>
      <%-- Delivery charge row injected by JS when all items selected for REFUND --%>
      <div class="req-total-bar">
        <span class="req-total-label">Selected items total:</span>
        <span class="req-total-val" id="reqTotalVal">₹0.00</span>
      </div>
      <div id="itemReqDestWrap" style="display:none;">
        <label>Refund to *</label>
        <div class="radio-group">
          <label class="radio-opt">
            <input type="radio" name="refundDest" value="wallet" checked>
            <span>💳 Store Wallet Credit <small>(instant)</small></span>
          </label>
          <label class="radio-opt" id="itemBankOpt">
            <input type="radio" name="refundDest" value="bank">
            <span>🏦 Original Payment Method <small>(3–7 days)</small></span>
          </label>
        </div>
      </div>
      <label>Describe the issue *</label>
      <textarea name="reason" rows="3" placeholder="Briefly describe the problem with the selected items…" required></textarea>
      <div class="modal-actions">
        <button type="button" class="btn btn-gray" onclick="closeModal('itemRequestModal')">Cancel</button>
        <button type="submit" class="btn btn-teal" id="itemReqSubmitBtn">📩 Submit Request</button>
      </div>
    </form>
  </div>
</div>


<!-- ══ PAYMENT FAILURE POPUP ══ -->
<% if (paymentError != null && !paymentError.isEmpty()) { %>
<div class="pay-popup open" id="payFailPopup">
  <div class="pay-popup-box">
    <div class="big-icon">❌</div>
    <h2>Payment Failed</h2>
    <p>Your payment could not be processed.</p>
    <div class="err-detail"><%= paymentError %></div>
    <p>What would you like to do?</p>
    <div class="pay-popup-actions">
      <button class="btn btn-gray" onclick="goToDashboard()">🏠 Dashboard</button>
      <% if (retryBillId != null) { %>
      <a href="razorpay?action=retrySetup&billId=<%= retryBillId %>" class="btn btn-warn">↩ Retry Payment</a>
      <button class="btn" style="background:var(--danger);color:#fff;"
              onclick="cancelAndDashboard(<%= retryBillId %>)">✕ Cancel Order</button>
      <% } else { %>
      <a href="checkout.jsp" class="btn btn-teal">↩ Try Again</a>
      <% } %>
    </div>
  </div>
</div>
<% } %>


<script>
/* ════════════════════════════════════════════
   CANCEL MODAL
════════════════════════════════════════════ */
function openCancelModal(billId, orderStatus, payType, warningText) {
    document.getElementById('cancelOrderId').value = billId;
    document.getElementById('cancelPayType').value = payType;
    var notes = {
        UNPAID:      'This order has not been paid yet — cancellation is completely free.',
        PAID_ONLINE: 'You paid online. Choose where you want your refund below.',
        COD_OR_FREE: 'Are you sure you want to cancel this order?'
    };
    document.getElementById('cancelModalNote').textContent = notes[payType] || '';
    var destWrap = document.getElementById('cancelRefundDestWrap');
    destWrap.style.display = (payType === 'PAID_ONLINE') ? 'block' : 'none';
    var warnBox = document.getElementById('cancelWarningBox');
    if (warningText && warningText.trim()) {
        warnBox.textContent = '⚠️ ' + warningText;
        warnBox.style.display = 'block';
    } else {
        warnBox.style.display = 'none';
    }
    document.getElementById('cancelModal').classList.add('open');
}

/* ════════════════════════════════════════════
   ITEM REQUEST MODAL
════════════════════════════════════════════ */
var _currentItems   = [];
var _allSelected    = false;
var _deliveryCharge = 0;
var _totalItems     = 0;

function openItemRequestModal(billId, type, items, isPaidOnline, deliveryCharge, totalItems) {
    _currentItems   = items;
    _allSelected    = false;
    _deliveryCharge = deliveryCharge || 0;
    _totalItems     = totalItems     || items.length;

    document.getElementById('itemReqBillId').value = billId;
    document.getElementById('itemReqType').value   = type;

    // Remove any leftover delivery charge row from a previous open
    var oldDr = document.getElementById('deliveryChargeRow');
    if (oldDr) oldDr.remove();

    var cfg = {
        CANCEL: {
            title:    '✕ Select Item(s) to Cancel',
            sub:      'Choose the item(s) you want to cancel. Our staff will review and process your refund within 24 hours.',
            btn:      '📩 Submit Cancellation Request',
            btnCls:   'btn btn-danger',
            showDest: true
        },
        REFUND: {
            title:    '💰 Select Item(s) to Refund',
            sub:      'Choose the item(s) you want a refund for. Staff will review your request.',
            btn:      '📩 Submit Refund Request',
            btnCls:   'btn btn-purple',
            showDest: true
        },
        REPLACEMENT: {
            title:    '🔄 Select Item(s) to Replace',
            sub:      'Choose item(s) to replace. Staff will dispatch replacements after review.',
            btn:      '📩 Submit Replacement Request',
            btnCls:   'btn btn-success',
            showDest: false
        }
    };

    var c = cfg[type] || cfg.REFUND;
    document.getElementById('itemReqTitle').textContent      = c.title;
    document.getElementById('itemReqSub').textContent        = c.sub;
    document.getElementById('itemReqSubmitBtn').textContent  = c.btn;
    document.getElementById('itemReqSubmitBtn').className    = c.btnCls;
    document.getElementById('itemReqDestWrap').style.display = c.showDest ? 'block' : 'none';
    document.getElementById('selectAllBtn').textContent      = 'Select All';

    var bankOpt = document.getElementById('itemBankOpt');
    if (bankOpt) bankOpt.style.display = isPaidOnline ? 'flex' : 'none';

    document.getElementById('itemReqAutoProcess').value =
        (type === 'CANCEL' && isPaidOnline) ? 'true' : 'false';

    var list = document.getElementById('itemReqList');
    list.innerHTML = '';

    items.forEach(function(item) {
        var unitPrice  = (parseFloat(item.lineTotal) / Math.max(item.qty, 1)).toFixed(2);
        var actionWord = type === 'CANCEL' ? 'cancel' : type === 'REFUND' ? 'refund' : 'replace';

        var row = document.createElement('div');
        row.className = 'item-req-row';
        row.setAttribute('data-line-total',     item.lineTotal);
        row.setAttribute('data-selected-total', item.lineTotal);
        row.setAttribute('data-unit-price',     unitPrice);
        row.setAttribute('data-max-qty',        item.qty);

        row.innerHTML =
            '<input type="checkbox" name="itemIds" value="' + item.id +
                '" id="chk-' + item.id + '">' +
            '<div style="flex:1;">' +
                '<div class="item-req-name">' + escHtml(item.name) + '</div>' +
                '<div class="item-req-meta">Ordered: ' + item.qty +
                    ' unit' + (item.qty > 1 ? 's' : '') +
                    ' &nbsp;·&nbsp; ₹' + parseFloat(item.lineTotal).toFixed(2) + ' total</div>' +
                '<div id="pqr-' + item.id + '"' +
                    ' style="display:none;align-items:center;gap:6px;margin-top:7px;flex-wrap:wrap;">' +
                    '<span style="font-size:.74rem;color:var(--muted);white-space:nowrap">Qty to ' + actionWord + ':</span>' +
                    '<input type="number" name="itemQty_' + item.id + '"' +
                        ' id="pqty-' + item.id + '"' +
                        ' min="1" max="' + item.qty + '" value="' + item.qty + '"' +
                        ' style="width:54px;padding:4px 7px;border:1.5px solid var(--border-strong);' +
                            'border-radius:6px;font-size:.85rem;text-align:center;outline:none;font-family:inherit;"' +
                        ' oninput="recalcRow(' + item.id + ',' + unitPrice + ',' + item.qty + ')">' +
                    '<span style="font-size:.74rem;color:var(--muted)">of ' + item.qty + '</span>' +
                    '<span id="pqty-total-' + item.id + '"' +
                        ' style="font-size:.78rem;color:var(--teal);font-weight:600;margin-left:4px;">' +
                        '= ₹' + parseFloat(item.lineTotal).toFixed(2) + '</span>' +
                '</div>' +
            '</div>' +
            '<div class="item-req-price" id="row-price-' + item.id + '">' +
                '₹' + parseFloat(item.lineTotal).toFixed(2) + '</div>';

        var cb = row.querySelector('input[type="checkbox"]');
        cb.addEventListener('change', function() {
            row.classList.toggle('checked', cb.checked);
            document.getElementById('pqr-' + item.id).style.display = cb.checked ? 'flex' : 'none';
            if (!cb.checked) {
                var inp = document.getElementById('pqty-' + item.id);
                if (inp) inp.value = item.qty;
                row.setAttribute('data-selected-total', item.lineTotal);
                document.getElementById('pqty-total-' + item.id).textContent =
                    '= ₹' + parseFloat(item.lineTotal).toFixed(2);
                document.getElementById('row-price-' + item.id).textContent =
                    '₹' + parseFloat(item.lineTotal).toFixed(2);
            }
            updateTotal();
        });

        // Single-item orders: auto-tick
        if (items.length === 1) {
            cb.checked = true;
            row.classList.add('checked');
        }
        list.appendChild(row);
    });

    // Show qty row immediately for single-item orders
    if (items.length === 1) {
        setTimeout(function() {
            var pqr = document.getElementById('pqr-' + items[0].id);
            if (pqr) pqr.style.display = 'flex';
            var cb = document.getElementById('chk-' + items[0].id);
            if (cb) cb.dispatchEvent(new Event('change'));
        }, 10);
    }

    updateTotal();
    document.getElementById('itemRequestModal').classList.add('open');
}

function recalcRow(itemId, unitPrice, maxQty) {
    var inp = document.getElementById('pqty-' + itemId);
    var val = parseInt(inp.value) || 1;
    if (val < 1) val = 1;
    if (val > maxQty) val = maxQty;
    inp.value = val;
    var total = (parseFloat(unitPrice) * val).toFixed(2);
    document.getElementById('pqty-total-' + itemId).textContent = '= ₹' + total;
    document.getElementById('row-price-' + itemId).textContent  = '₹' + total;
    inp.closest('.item-req-row').setAttribute('data-selected-total', total);
    updateTotal();
}

/* ════════════════════════════════════════════
   UPDATE TOTAL — includes delivery charge
   when ALL items selected for REFUND
════════════════════════════════════════════ */
function updateTotal() {
    var total        = 0;
    var checkedCount = 0;

    document.querySelectorAll('#itemReqList .item-req-row').forEach(function(row) {
        var cb = row.querySelector('input[type="checkbox"]');
        if (cb && cb.checked) {
            checkedCount++;
            var sel = parseFloat(row.getAttribute('data-selected-total'));
            total += isNaN(sel) ? parseFloat(row.getAttribute('data-line-total') || 0) : sel;
        }
    });

    var type = document.getElementById('itemReqType').value;

    // Include delivery charge ONLY for REFUND when ALL active items are selected
    var allItemsSelected = (checkedCount > 0) && (checkedCount === _totalItems);
    var includeDelivery  = (type === 'REFUND') && (_deliveryCharge > 0) && allItemsSelected;

    var deliveryRow = document.getElementById('deliveryChargeRow');

    if (includeDelivery) {
        total += _deliveryCharge;
        if (!deliveryRow) {
            var bar = document.querySelector('.req-total-bar');
            var dr  = document.createElement('div');
            dr.id   = 'deliveryChargeRow';
            dr.style.cssText =
                'display:flex;justify-content:space-between;align-items:center;' +
                'background:#e8f5f3;border:1px solid #b2dbd7;border-radius:8px;' +
                'padding:8px 14px;margin-bottom:6px;font-size:.82rem;';
            dr.innerHTML =
                '<span style="color:var(--muted);font-weight:500;">' +
                '🚚 Delivery charge <span style="font-size:.72rem;">(included — all items refunded)</span></span>' +
                '<span style="font-weight:700;color:var(--teal);">+₹' +
                _deliveryCharge.toFixed(2) + '</span>';
            bar.parentNode.insertBefore(dr, bar);
        }
    } else {
        if (deliveryRow) deliveryRow.remove();
    }

    document.getElementById('reqTotalVal').textContent = '₹' + total.toFixed(2);
}

function toggleSelectAll() {
    _allSelected = !_allSelected;
    document.querySelectorAll('#itemReqList input[type="checkbox"]').forEach(function(cb) {
        if (!cb.disabled) {
            cb.checked = _allSelected;
            cb.closest('.item-req-row').classList.toggle('checked', _allSelected);
        }
    });
    document.getElementById('selectAllBtn').textContent = _allSelected ? 'Deselect All' : 'Select All';
    updateTotal();
}

function escHtml(str) {
    var d = document.createElement('div');
    d.appendChild(document.createTextNode(str));
    return d.innerHTML;
}

/* ════════════════════════════════════════════
   GENERIC MODAL HELPERS
════════════════════════════════════════════ */
function closeModal(id) {
    document.getElementById(id).classList.remove('open');
    // Clean up delivery row when closing
    var dr = document.getElementById('deliveryChargeRow');
    if (dr) dr.remove();
}

document.querySelectorAll('.modal-overlay').forEach(function(el) {
    el.addEventListener('click', function(e) {
        if (e.target === el) {
            el.classList.remove('open');
            var dr = document.getElementById('deliveryChargeRow');
            if (dr) dr.remove();
        }
    });
});

/* ════════════════════════════════════════════
   PAYMENT FAILURE HELPERS
════════════════════════════════════════════ */
function goToDashboard() {
    var p = document.getElementById('payFailPopup');
    if (p) p.classList.remove('open');
    window.location.href = 'customerDashboard.jsp';
}

function cancelAndDashboard(billId) {
    if (!confirm('Cancel this unpaid order?')) return;
    var params = new URLSearchParams();
    params.append('action',  'cancel');
    params.append('orderId', billId);
    params.append('payType', 'UNPAID');
    params.append('reason',  'Customer cancelled after payment failure');
    fetch('orderRequest', { method: 'POST', body: params })
        .then(function() { window.location.href = 'customerDashboard.jsp'; })
        .catch(function() { window.location.href = 'customerDashboard.jsp'; });
}

var payPopup = document.getElementById('payFailPopup');
if (payPopup) {
    payPopup.addEventListener('click', function(e) {
        if (e.target === payPopup) payPopup.classList.remove('open');
    });
}
</script>

</body>
</html>
