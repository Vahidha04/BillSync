<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.List, java.util.Map, java.math.BigDecimal" %>
<%
    Integer staffId   = (Integer) session.getAttribute("deliveryStaffId");
    String  staffName = (String)  session.getAttribute("deliveryStaffName");
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    BigDecimal walletBalance = (BigDecimal) request.getAttribute("walletBalance");
    if (walletBalance == null) walletBalance = BigDecimal.ZERO;

    @SuppressWarnings("unchecked")
    List<Map<String, Object>> history = (List<Map<String, Object>>) request.getAttribute("walletHistory");
    if (history == null) history = new java.util.ArrayList<>();

    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — My Wallet</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{--bg:#f4f6f5;--surface:#fff;--border:#dde8e6;--primary:#0a7e74;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent)}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a.active,.nav-a:hover{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent)}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1);margin-top:auto}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;cursor:pointer;font-family:'DM Sans',sans-serif;text-decoration:none}

.main{margin-left:var(--sw);flex:1;padding:2rem}
.page-title{font-family:'Playfair Display',serif;font-size:1.5rem;color:var(--text);margin-bottom:1.4rem}

/* Wallet hero */
.wallet-hero{background:linear-gradient(135deg,#7c3aed,#a78bfa);border-radius:16px;
  padding:2rem;color:#fff;margin-bottom:1.5rem;display:flex;align-items:center;justify-content:space-between}
.wh-lbl{font-size:.82rem;opacity:.8;margin-bottom:.4rem;text-transform:uppercase;letter-spacing:.06em}
.wh-bal{font-family:'Playfair Display',serif;font-size:2.8rem;font-weight:700}
.wh-sub{font-size:.82rem;opacity:.65;margin-top:.3rem}

/* Transaction table */
.card{background:var(--surface);border:1px solid var(--border);border-radius:13px;overflow:hidden}
.card-header{padding:1rem 1.2rem;border-bottom:1px solid var(--border);font-size:.88rem;font-weight:600;color:var(--text)}
table{width:100%;border-collapse:collapse}
th{padding:.7rem 1.1rem;font-size:.73rem;color:var(--muted);text-transform:uppercase;letter-spacing:.05em;
  text-align:left;background:var(--primary-lt);border-bottom:1px solid var(--border)}
td{padding:.85rem 1.1rem;font-size:.85rem;border-bottom:1px solid var(--border)}
tr:last-child td{border-bottom:none}
tr:hover td{background:#f8fffe}
.badge{display:inline-block;padding:.2rem .6rem;border-radius:20px;font-size:.72rem;font-weight:600}
.b-credit{background:#e6f5ec;color:#155a30}
.b-debit{background:#fdf0ee;color:#8b2010}
.amt-credit{color:var(--green);font-weight:700}
.amt-debit{color:var(--red);font-weight:700}
.empty{text-align:center;padding:2rem;color:var(--muted)}
</style>
</head>
<body>

<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🚚</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= staffName %></div>
      <div class="sb-role">Delivery Partner</div>
    </div>
  </div>
  <nav style="padding:.75rem 0;flex:1">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery">📊 Dashboard</a>
    <a class="nav-a active" href="<%= request.getContextPath() %>/delivery?action=wallet">💰 Wallet</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance">🕐 Attendance</a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<div class="main">
  <div class="page-title">👛 My Wallet</div>

  <div class="wallet-hero">
    <div>
      <div class="wh-lbl">Current Balance</div>
      <div class="wh-bal">₹<%= walletBalance.toPlainString() %></div>
      <div class="wh-sub">You receive 70% commission on deliveries</div>
    </div>
    <div style="font-size:4rem;opacity:.3">💰</div>
  </div>

  <!-- WITHDRAW SECTION -->
  <div style="background:#fff;border:2px solid var(--primary);border-radius:16px; padding:1.5rem;margin-bottom:1.5rem">
    <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:1.2rem">
      <div>
        <div style="font-size:1rem;font-weight:700;color:var(--text)">🏦 Withdraw to Bank</div>
        <div style="font-size:.78rem;color:var(--muted);margin-top:.2rem">Transfer wallet balance to your bank account</div>
      </div>
      <div style="text-align:right">
        <div style="font-size:.72rem;color:var(--muted)">Available</div>
        <div style="font-size:1.3rem;font-weight:700;color:var(--green)">₹<%= walletBalance.toPlainString() %></div>
      </div>
    </div>

    <% if(walletBalance.compareTo(BigDecimal.ZERO) <= 0){ %>
      <div style="background:#fff8e6;border:1px solid #e8d4a0;border-radius:8px; padding:.75rem 1rem;font-size:.84rem;color:#7a5400">
        💸 No balance available to withdraw.
      </div>
    <% } else { %>
      <div style="margin-bottom:1rem">
        <label style="font-size:.78rem;font-weight:600;color:var(--muted);display:block;margin-bottom:.4rem">Withdraw Amount (₹)</label>
        <input type="number" id="withdrawAmount" placeholder="Enter amount" min="10" max="<%= walletBalance.toPlainString() %>" oninput="validateWithdrawAmount(this)" style="width:100%;padding:.85rem 1rem;border:2px solid var(--border);border-radius:10px;font-size:1rem;outline:none">
        <div id="withdrawAmtErr" style="color:var(--red);font-size:.75rem;margin-top:.3rem;display:none"></div>
      </div>

      <div style="background:var(--bg);border-radius:10px;padding:1rem;margin-bottom:1rem">
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:.75rem">
          <input type="text" id="bankName" placeholder="Account Holder Name" style="width:100%;padding:.7rem;border:1.5px solid var(--border);border-radius:8px;">
          <input type="text" id="bankAccNo" placeholder="Account Number" style="width:100%;padding:.7rem;border:1.5px solid var(--border);border-radius:8px;">
          <input type="text" id="bankIfsc" placeholder="IFSC Code" maxlength="11" style="width:100%;padding:.7rem;border:1.5px solid var(--border);border-radius:8px;">
          <input type="text" id="bankBankName" placeholder="Bank Name" style="width:100%;padding:.7rem;border:1.5px solid var(--border);border-radius:8px;">
        </div>
      </div>

      <div id="withdrawErr" style="color:#8b2010;font-size:.8rem;margin-bottom:.75rem;display:none; background:#fdf0ee;border:1px solid #e8b4ad;border-radius:8px;padding:.6rem .9rem"></div>

      <button type="button" id="withdrawBtn" onclick="submitWithdraw()" style="width:100%;padding:.9rem;background:var(--primary);color:#fff;border:none;border-radius:10px;font-size:.95rem;font-weight:700;cursor:pointer;">
        💸 Request Withdrawal
      </button>
    <% } %>
  </div>

  <div class="card">
    <div class="card-header">Transaction History (last 50)</div>
    <% if (history.isEmpty()) { %>
      <div class="empty">No transactions yet. Start delivering to earn!</div>
    <% } else { %>
      <table>
        <thead>
          <tr><th>Date</th><th>Type</th><th>Note</th><th>Amount</th><th>Balance After</th></tr>
        </thead>
        <tbody>
          <% for (Map<String, Object> t : history) {
              String type = (String) t.get("txn_type");
              boolean isCredit = type != null && type.contains("CREDIT");
          %>
          <tr>
            <td style="font-size:.78rem;color:var(--muted)"><%= t.get("created_at") %></td>
            <td><span class="badge <%= isCredit ? "b-credit" : "b-debit" %>"><%= type %></span></td>
            <td><%= t.get("note") %></td>
            <td class="<%= isCredit ? "amt-credit" : "amt-debit" %>">₹<%= t.get("amount") %></td>
            <td style="font-weight:600">₹<%= t.get("balance_after") %></td>
          </tr>
          <% } %>
        </tbody>
      </table>
    <% } %>
  </div>
</div>

<!-- MODALS -->
<div id="withdrawConfirmModal" style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.6); z-index:9999;align-items:center;justify-content:center;">
  <div style="background:#fff;border-radius:18px;padding:2rem;max-width:380px;width:90%;">
    <h2 style="font-family:'Playfair Display',serif;text-align:center;margin-bottom:1rem">Confirm Withdrawal</h2>
    <div style="background:#f4f6f5;border-radius:10px;padding:1rem;margin-bottom:1rem;font-size:.85rem">
        <p>Amount: <strong id="confirmWdAmount" style="color:var(--green)"></strong></p>
        <p>Name: <span id="confirmWdName"></span></p>
        <p>Acc: <span id="confirmWdAccNo"></span></p>
        <p>IFSC: <span id="confirmWdIfsc"></span></p>
        <p>Bank: <span id="confirmWdBank"></span></p>
    </div>
    <div style="display:flex;gap:.75rem">
      <button onclick="document.getElementById('withdrawConfirmModal').style.display='none'" style="flex:1;padding:.8rem;border-radius:9px;cursor:pointer">Cancel</button>
      <button onclick="confirmWithdrawSubmit()" style="flex:1;padding:.8rem;background:#0a7e74;color:#fff;border-radius:9px;cursor:pointer">✅ Confirm</button>
    </div>
  </div>
</div>

<div id="withdrawSuccessModal" style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.6); z-index:9999;align-items:center;justify-content:center;text-align:center">
  <div style="background:#fff;border-radius:18px;padding:2.5rem;max-width:360px;width:90%;">
    <div style="font-size:2rem;margin-bottom:1rem">✅</div>
    <h2 style="font-family:'Playfair Display',serif;margin-bottom:.5rem">Withdrawal Requested!</h2>
    <p style="font-size:.84rem;color:var(--muted);margin-bottom:1rem">Amount: <span id="successWdAmount" style="font-weight:700;color:var(--green)"></span></p>
    <p style="font-size:.72rem">Ref: <span id="successWdRef" style="font-weight:700"></span></p>
    <button onclick="location.reload()" style="width:100%;padding:.85rem;background:#0a7e74;color:#fff;border:none;border-radius:10px;margin-top:1rem;cursor:pointer">Done</button>
  </div>
</div>

<script>
var WALLET_BAL = parseFloat('<%= walletBalance.toPlainString() %>') || 0;
var WITHDRAW_CONTEXT = '<%= request.getContextPath() %>';

function setWithdrawAmount(amt) {
  document.getElementById('withdrawAmount').value = amt;
  document.getElementById('withdrawAmtErr').style.display = 'none';
}

function validateWithdrawAmount(inp) {
  var err = document.getElementById('withdrawAmtErr');
  var val = parseFloat(inp.value);
  if (!val || val <= 0)    { err.textContent = 'Enter a valid amount';  err.style.display = 'block'; return false; }
  if (val < 10)            { err.textContent = 'Minimum is ₹10';        err.style.display = 'block'; return false; }
  if (val > WALLET_BAL)    { err.textContent = 'Exceeds wallet balance'; err.style.display = 'block'; inp.value = WALLET_BAL; return false; }
  err.style.display = 'none'; return true;
}

function submitWithdraw() {
    var errDiv = document.getElementById('withdrawErr');
    errDiv.style.display = 'none';

    var amount = document.getElementById('withdrawAmount').value;
    var name = document.getElementById('bankName').value.trim();
    var accNo = document.getElementById('bankAccNo').value.trim();
    var ifsc = document.getElementById('bankIfsc').value.trim();
    var bankName = document.getElementById('bankBankName').value.trim();

    if (!amount || !name || !accNo || !ifsc || !bankName) {
        errDiv.textContent = 'Please fill all details';
        errDiv.style.display = 'block';
        return;
    }

    document.getElementById('confirmWdAmount').textContent = '₹' + parseFloat(amount).toFixed(2);
    document.getElementById('confirmWdName').textContent = name;
    document.getElementById('confirmWdAccNo').textContent = '••••' + accNo.slice(-4);
    document.getElementById('confirmWdIfsc').textContent = ifsc.toUpperCase();
    document.getElementById('confirmWdBank').textContent = bankName;
    document.getElementById('withdrawConfirmModal').style.display = 'flex';
}
function confirmWithdrawSubmit() {
    document.getElementById('withdrawConfirmModal').style.display = 'none';
    var btn = document.getElementById('withdrawBtn');
    btn.innerHTML = '⏳ Processing...';
    btn.style.pointerEvents = 'none';

    fetch(WITHDRAW_CONTEXT + '/delivery', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: 'action=requestWithdrawal&amount=' + document.getElementById('withdrawAmount').value +
              '&bankName=' + encodeURIComponent(document.getElementById('bankName').value) +
              '&accNo=' + encodeURIComponent(document.getElementById('bankAccNo').value) +
              '&ifsc=' + encodeURIComponent(document.getElementById('bankIfsc').value) +
              '&bankBankName=' + encodeURIComponent(document.getElementById('bankBankName').value)
    })
    .then(r => {
        if (!r.ok) throw new Error('Server error: ' + r.status);
        return r.json();
    })
    .then(data => {
        if (data.error) {
            var errDiv = document.getElementById('withdrawErr');
            errDiv.textContent = data.error;
            errDiv.style.display = 'block';
        } else {
            document.getElementById('successWdAmount').textContent = '₹' + data.amount;
            document.getElementById('successWdRef').textContent = data.reference;
            document.getElementById('withdrawSuccessModal').style.display = 'flex';
        }
    })
    .catch(err => {
        console.error('Withdrawal error:', err);
        alert('Something went wrong: ' + err.message);
    })
    .finally(() => {
        btn.innerHTML = '💸 Request Withdrawal';
        btn.style.pointerEvents = 'auto';
    });
}
</script>
</body>
</html>