<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="com.sibs.dao.DBConnection" %>
<%@ page import="com.sibs.servlet.WalletServlet" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.text.SimpleDateFormat" %>
<%@ page import="java.util.*" %>
<%
    HttpSession sess = request.getSession(false);
    Integer customerId = (sess != null) ? (Integer) sess.getAttribute("customerId") : null;
    if (customerId == null) { response.sendRedirect("login.jsp?msg=session_expired"); return; }

    String fullName = (String) sess.getAttribute("fullName");
    if (fullName == null) fullName = "Customer";

    double walletBalance = WalletServlet.getBalance(customerId);

    // Fetch transactions — wallet_transactions stores both CREDIT and DEBIT rows.
    // Some older refunds may have only updated customer_wallet.balance without
    // inserting a wallet_transactions row; those won't appear in the list but
    // are still reflected in the balance shown above.
    List<Map<String, Object>> transactions = new ArrayList<>();
    String txnError = null;
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT txn_id, amount, type, remark, created_at " +
             "FROM wallet_transactions WHERE customer_id = ? " +
             "ORDER BY created_at DESC LIMIT 200")) {
        ps.setInt(1, customerId);
        try (ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("id",         rs.getInt("txn_id"));
                row.put("amount",     rs.getDouble("amount"));
                row.put("type",       rs.getString("type"));
                row.put("remark",     rs.getString("remark"));
                row.put("created_at", rs.getTimestamp("created_at"));
                transactions.add(row);
            }
        }
    } catch (Exception e) {
        e.printStackTrace();
        txnError = e.getMessage();
    }

    // Compute totals from transaction rows
    double totalCredit = 0, totalDebit = 0;
    for (Map<String, Object> t : transactions) {
        String type = (String) t.get("type");
        double amt  = (Double)  t.get("amount");
        if ("CREDIT".equalsIgnoreCase(type)) totalCredit += amt;
        else                                  totalDebit  += amt;
    }

    // If balance > (credits - debits), there are credits not recorded as rows
    // (e.g. admin top-ups directly to customer_wallet table).
    double unrecordedCredit = walletBalance - (totalCredit - totalDebit);
    boolean hasUnrecordedBalance = (unrecordedCredit > 0.009 && transactions.isEmpty());
    // If there are NO transaction rows at all but balance > 0, synthesise a
    // display-only opening balance row so the user sees something meaningful.
    if (transactions.isEmpty() && walletBalance > 0) {
        Map<String, Object> synthetic = new LinkedHashMap<>();
        synthetic.put("id",         0);
        synthetic.put("amount",     walletBalance);
        synthetic.put("type",       "CREDIT");
        synthetic.put("remark",     "Opening / deposited balance");
        synthetic.put("created_at", null);
        synthetic.put("synthetic",  true);
        transactions.add(synthetic);
        totalCredit = walletBalance;
    }

    SimpleDateFormat sdf = new SimpleDateFormat("dd MMM yyyy, hh:mm a");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>Wallet & Transactions — BillSync</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:ital,wght@0,400;0,500;0,600;0,700;1,400&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
:root {
  --teal:       #0a7e74;
  --teal-dk:    #085c55;
  --teal-lt:    #e8f5f3;
  --gold:       #f0c040;
  --gold-dk:    #c9a020;
  --bg:         #f4f6f5;
  --surface:    #ffffff;
  --border:     #dde8e6;
  --text:       #1a2e2c;
  --muted:      #6b8f8b;
  --green:      #1a8a45;
  --green-lt:   #e6f5ec;
  --green-bd:   #a8d5b5;
  --red:        #c0392b;
  --red-lt:     #fdf0ee;
  --red-bd:     #e8b4ad;
  --purple:     #7c3aed;
  --purple-lt:  #f5f3ff;
  --purple-bd:  #c4b5fd;
  --sw:         260px;
}
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
body {
  font-family: 'DM Sans', sans-serif;
  background: var(--bg);
  color: var(--text);
  min-height: 100vh;
  display: flex;
}

/* ── SIDEBAR (same as dashboard) ──────────────────────── */
.sidebar {
  width: var(--sw);
  min-height: 100vh;
  background: var(--teal);
  position: fixed;
  top: 0; left: 0; bottom: 0;
  z-index: 100;
  display: flex;
  flex-direction: column;
  box-shadow: 2px 0 16px rgba(10,126,116,.15);
}
.sb-brand {
  padding: 1.4rem 1.2rem;
  border-bottom: 1px solid rgba(255,255,255,.12);
  display: flex; align-items: center; gap: .65rem;
}
.sb-icon { width:38px;height:38px;border-radius:10px;background:var(--gold);display:flex;align-items:center;justify-content:center;font-size:1rem; }
.sb-name { font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff; }
.sb-name span { color:var(--gold); }
.sb-user { padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,.10);display:flex;align-items:center;gap:.65rem; }
.sb-avatar { width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,.25);border:2px solid rgba(240,192,64,.5);display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--gold);flex-shrink:0; }
.sb-uname { font-size:.88rem;font-weight:600;color:#fff; }
.sb-role { font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,.85); }
.sb-nav { flex:1;padding:.75rem 0;overflow-y:auto; }
.nav-lbl { font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;color:rgba(255,255,255,.45);padding:.8rem 1.3rem .3rem; }
.nav-a {
  display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;
  font-size:.87rem;font-weight:500;color:rgba(255,255,255,.82);text-decoration:none;
  border-left:3px solid transparent;transition:all .18s;
}
.nav-a:hover { color:#fff;background:rgba(255,255,255,.08); }
.nav-a.active { color:#fff;background:rgba(255,255,255,.13);border-left-color:var(--gold);font-weight:600; }
.ni { font-size:.95rem;width:18px;text-align:center; }
.sb-foot { padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,.1); }
.btn-out { display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;background:rgba(224,80,80,.12);border:1px solid rgba(224,80,80,.3);border-radius:8px;color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s; }
.btn-out:hover { background:rgba(224,80,80,.22); }

/* ── MAIN ──────────────────────────────────────────────── */
.main { margin-left: var(--sw); flex:1; display:flex; flex-direction:column; min-height:100vh; }
.topbar {
  background: var(--surface);
  border-bottom: 1px solid var(--border);
  padding: .9rem 1.8rem;
  display: flex; align-items: center; justify-content: space-between;
  position: sticky; top:0; z-index:50;
  box-shadow: 0 1px 4px rgba(10,126,116,.06);
}
.tb-title { font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text); }
.tb-title span { color:var(--gold); }
.tb-right { display:flex;align-items:center;gap:.75rem; }
.tb-clock { padding:.28rem .75rem;background:var(--teal-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted); }
.customer-chip { padding:.28rem .75rem;background:#fff3cd;border:1px solid var(--gold);border-radius:20px;font-size:.72rem;font-weight:600;color:#8a6000; }

.content { padding: 1.75rem; flex:1; }

/* ── PAGE HEADER ───────────────────────────────────────── */
.page-hero {
  background: linear-gradient(135deg, var(--purple) 0%, #5b21b6 100%);
  border-radius: 16px;
  padding: 1.8rem 2rem;
  margin-bottom: 1.75rem;
  display: flex;
  align-items: center;
  justify-content: space-between;
  position: relative;
  overflow: hidden;
}
.page-hero::before {
  content: '';
  position: absolute;
  top: -40px; right: -40px;
  width: 200px; height: 200px;
  border-radius: 50%;
  background: rgba(240,192,64,.1);
}
.page-hero::after {
  content: '';
  position: absolute;
  bottom: -60px; left: 30%;
  width: 150px; height: 150px;
  border-radius: 50%;
  background: rgba(255,255,255,.05);
}
.hero-left h1 { font-family:'Playfair Display',serif;font-size:1.6rem;color:#fff;margin-bottom:.3rem; }
.hero-left p  { font-size:.84rem;color:rgba(255,255,255,.65); }
.hero-balance {
  text-align: right;
  position: relative; z-index:1;
}
.hero-balance .lbl { font-size:.7rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;color:rgba(255,255,255,.6);margin-bottom:.25rem; }
.hero-balance .amt { font-family:'Playfair Display',serif;font-size:2.4rem;font-weight:700;color:#fff; }
.hero-balance .sub { font-size:.75rem;color:rgba(255,255,255,.55);margin-top:.15rem; }

/* ── STAT CARDS ────────────────────────────────────────── */
.stat-row { display:grid;grid-template-columns:repeat(3,1fr);gap:1.1rem;margin-bottom:1.75rem; }
.stat-card {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 13px;
  padding: 1.2rem 1.4rem;
  position: relative;
  overflow: hidden;
}
.stat-card .top-bar { position:absolute;top:0;left:0;right:0;height:3px;border-radius:13px 13px 0 0; }
.stat-card .s-icon { font-size:1.4rem;margin-bottom:.5rem; }
.stat-card .s-val { font-family:'Playfair Display',serif;font-size:1.7rem;font-weight:700; }
.stat-card .s-lbl { font-size:.74rem;color:var(--muted);margin-top:.1rem; }

/* ── FILTER / SEARCH BAR ────────────────────────────────── */
.toolbar {
  background: var(--teal-lt);
  border: 1px solid var(--border);
  border-radius: 11px;
  padding: .85rem 1.1rem;
  margin-bottom: 1rem;
  display: flex;
  align-items: center;
  gap: .85rem;
  flex-wrap: wrap;
}
.search-box {
  position: relative;
  flex: 1;
  min-width: 200px;
}
.search-box input {
  width: 100%;
  padding: .55rem 1rem .55rem 2.2rem;
  border: 1.5px solid var(--border);
  border-radius: 8px;
  font-family: 'DM Sans', sans-serif;
  font-size: .85rem;
  color: var(--text);
  background: #fff;
  outline: none;
  transition: border-color .2s;
}
.search-box input:focus { border-color: var(--teal); }
.search-ico { position:absolute;left:.7rem;top:50%;transform:translateY(-50%);font-size:.85rem;color:var(--muted); }
.filter-chips { display:flex;gap:.5rem;flex-wrap:wrap; }
.chip {
  padding: .38rem .9rem;
  border-radius: 20px;
  border: 1.5px solid var(--border);
  background: #fff;
  font-size: .78rem;
  font-weight: 600;
  color: var(--muted);
  cursor: pointer;
  transition: all .18s;
  font-family: 'DM Sans', sans-serif;
}
.chip:hover { border-color: var(--teal); color: var(--teal); }
.chip.active-all    { background: var(--teal); color:#fff; border-color:var(--teal); }
.chip.active-credit { background: var(--green); color:#fff; border-color:var(--green); }
.chip.active-debit  { background: var(--red);   color:#fff; border-color:var(--red); }
.export-btn {
  padding: .45rem 1rem;
  background: var(--teal);
  color: #fff;
  border: none;
  border-radius: 8px;
  font-size: .8rem;
  font-weight: 700;
  cursor: pointer;
  font-family: 'DM Sans', sans-serif;
  transition: opacity .2s;
  display: flex; align-items: center; gap: .4rem;
}
.export-btn:hover { opacity: .85; }

/* ── TRANSACTION TABLE ──────────────────────────────────── */
.table-wrap {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 14px;
  overflow: hidden;
  box-shadow: 0 2px 12px rgba(10,126,116,.07);
}
.txn-table { width:100%; border-collapse:collapse; }
.txn-table thead tr { background: var(--teal-lt); }
.txn-table th {
  padding: .85rem 1.2rem;
  font-size: .7rem;
  text-transform: uppercase;
  letter-spacing: .07em;
  color: var(--teal);
  font-weight: 700;
  text-align: left;
  border-bottom: 1px solid var(--border);
}
.txn-table th:last-child { text-align: right; }
.txn-table td {
  padding: .9rem 1.2rem;
  font-size: .86rem;
  color: var(--text);
  border-bottom: 1px solid var(--border);
  vertical-align: middle;
}
.txn-table tr:last-child td { border-bottom: none; }
.txn-table tbody tr { transition: background .15s; }
.txn-table tbody tr:hover td { background: var(--teal-lt); }

/* icon cell */
.txn-icon-cell { width: 44px; }
.txn-icon {
  width: 38px; height: 38px;
  border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  font-size: 1rem;
}
.txn-icon.credit { background: var(--green-lt); }
.txn-icon.debit  { background: var(--red-lt); }

/* type badge */
.txn-badge {
  display: inline-block;
  padding: .22rem .65rem;
  border-radius: 12px;
  font-size: .7rem;
  font-weight: 700;
  letter-spacing: .03em;
}
.txn-badge.credit { background: var(--green-lt); color: var(--green); border: 1px solid var(--green-bd); }
.txn-badge.debit  { background: var(--red-lt);   color: var(--red);   border: 1px solid var(--red-bd); }

/* amount */
.amt-credit { font-size: .95rem; font-weight: 700; color: var(--green); }
.amt-debit  { font-size: .95rem; font-weight: 700; color: var(--red); }
.amt-col    { text-align: right !important; }

/* remark */
.remark-text { color: var(--muted); font-size: .82rem; max-width: 280px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }

/* empty state */
.empty-state {
  text-align: center;
  padding: 3.5rem 1rem;
}
.empty-state .es-icon { font-size: 3rem; margin-bottom: .75rem; }
.empty-state h3 { font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--text);margin-bottom:.4rem; }
.empty-state p  { font-size:.84rem;color:var(--muted); }

/* pagination */
.pagination {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: .9rem 1.2rem;
  border-top: 1px solid var(--border);
  font-size: .8rem;
  color: var(--muted);
}
.page-btns { display:flex;gap:.4rem; }
.pg-btn {
  padding: .3rem .7rem;
  border: 1.5px solid var(--border);
  border-radius: 6px;
  background: #fff;
  cursor: pointer;
  font-size: .78rem;
  color: var(--text);
  font-family: 'DM Sans', sans-serif;
  transition: all .15s;
}
.pg-btn:hover { border-color: var(--teal); color: var(--teal); }
.pg-btn.active-pg { background: var(--teal); color: #fff; border-color: var(--teal); font-weight: 700; }
.pg-btn:disabled { opacity: .4; cursor: not-allowed; }

/* back link */
.back-link {
  display: inline-flex;
  align-items: center;
  gap: .4rem;
  color: var(--teal);
  font-size: .84rem;
  font-weight: 600;
  text-decoration: none;
  margin-bottom: 1.2rem;
  transition: gap .2s;
}
.back-link:hover { gap: .6rem; }

/* responsive */
@media (max-width: 900px) {
  .main { margin-left: 0; }
  .sidebar { display: none; }
  .stat-row { grid-template-columns: 1fr 1fr; }
  .page-hero { flex-direction: column; gap: 1rem; }
  .hero-balance { text-align: left; }
}
@media (max-width: 600px) {
  .stat-row { grid-template-columns: 1fr; }
  .txn-table th:nth-child(4),
  .txn-table td:nth-child(4) { display: none; }
}
</style>
</head>
<body>

<!-- ── SIDEBAR ─────────────────────────────────────────── -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= fullName.substring(0,1).toUpperCase() %></div>
    <div>
      <div class="sb-uname"><%= fullName %></div>
      <div class="sb-role">Customer</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Overview</div>
    <a class="nav-a" href="customerDashboard.jsp"><span class="ni">📊</span>Dashboard</a>
    <div class="nav-lbl">Shopping</div>
    <a class="nav-a" href="customerDashboard.jsp?tab=products"><span class="ni">📦</span>View Products</a>
    <a class="nav-a" href="customerDashboard.jsp?tab=bills"><span class="ni">🧾</span>My Bills</a>
    <div class="nav-lbl">Orders</div>
    <a class="nav-a" href="myOrders.jsp"><span class="ni">📦</span>My Orders</a>
    <a class="nav-a active" href="walletTransactions.jsp"><span class="ni">💳</span>Wallet &amp; Refunds</a>
    <a class="nav-a" href="paymentHistory.jsp"><span class="ni">💳</span>Payment History</a>
    <a class="nav-a" href="customerHelpdesk.jsp"><span class="ni">🎧</span>Help Desk</a>
  </nav>
  <div class="sb-foot">
    <a class="btn-out" href="LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<!-- ── MAIN ────────────────────────────────────────────── -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Wallet</div>
    <div class="tb-right">
      <div id="clk" class="tb-clock"></div>
      <div class="customer-chip">💗 CUSTOMER</div>
    </div>
  </div>

  <div class="content">
    <a class="back-link" href="customerDashboard.jsp">← Back to Dashboard</a>

    <!-- ── HERO ── -->
    <div class="page-hero">
      <div class="hero-left">
        <h1>💳 My Wallet</h1>
        <p>Track all your credits, debits, and refunds in one place.</p>
      </div>
      <div class="hero-balance">
        <div class="lbl">Available Balance</div>
        <div class="amt">₹<%= String.format("%.2f", walletBalance) %></div>
        <div class="sub"><%= transactions.size() %> transaction<%= transactions.size() != 1 ? "s" : "" %> total</div>
      </div>
    </div>

    <!-- ── STATS ── -->
    <div class="stat-row">
      <div class="stat-card">
        <div class="top-bar" style="background:linear-gradient(90deg,var(--purple),#c084fc)"></div>
        <div class="s-icon">💳</div>
        <div class="s-val" style="color:var(--purple)">₹<%= String.format("%.2f", walletBalance) %></div>
        <div class="s-lbl">Current Balance</div>
      </div>
      <div class="stat-card">
        <div class="top-bar" style="background:linear-gradient(90deg,var(--green),#50c878)"></div>
        <div class="s-icon">⬆️</div>
        <div class="s-val" style="color:var(--green)">₹<%= String.format("%.2f", totalCredit) %></div>
        <div class="s-lbl">Total Credits</div>
      </div>
      <div class="stat-card">
        <div class="top-bar" style="background:linear-gradient(90deg,var(--red),#e88080)"></div>
        <div class="s-icon">⬇️</div>
        <div class="s-val" style="color:var(--red)">₹<%= String.format("%.2f", totalDebit) %></div>
        <div class="s-lbl">Total Debits (Used)</div>
      </div>
    </div>

    <!-- ── TOOLBAR ── -->
    <div class="toolbar">
      <div class="search-box">
        <span class="search-ico">🔍</span>
        <input type="text" id="txnSearch" placeholder="Search by remark or amount…" oninput="filterTxns()">
      </div>
      <div class="filter-chips">
        <button class="chip active-all" id="chip-all"    onclick="setFilter('all',this)">All</button>
        <button class="chip"            id="chip-credit" onclick="setFilter('CREDIT',this)">Credits ↑</button>
        <button class="chip"            id="chip-debit"  onclick="setFilter('DEBIT',this)">Debits ↓</button>
      </div>
      <button class="export-btn" onclick="exportCSV()">⬇ Export CSV</button>
    </div>

    <!-- ── TABLE ── -->
    <div class="table-wrap">
      <% if (txnError != null) { %>
      <div style="background:#fdf0ee;border:1px solid #e8b4ad;border-radius:10px;padding:1rem 1.2rem;margin-bottom:1rem;font-size:.85rem;color:#8b2010;">
        ⚠️ Could not load transactions: <%= txnError %>
      </div>
      <% } %>

      <% if (unrecordedCredit > 0.009) { %>
      <div style="background:#fff8e0;border:1px solid #f0c040;border-radius:10px;padding:.85rem 1.1rem;margin-bottom:1rem;font-size:.82rem;color:#8a6000;display:flex;align-items:center;gap:.6rem;">
        ℹ️ Your balance includes <strong>₹<%= String.format("%.2f", unrecordedCredit) %></strong> that was credited directly (admin top-up or system credit) without a transaction log entry.
      </div>
      <% } %>

      <% if (transactions.isEmpty()) { %>
      <div class="empty-state">
        <div class="es-icon">💸</div>
        <h3>No Transactions Yet</h3>
        <p>Your wallet activity will appear here once you make a payment or receive a refund.</p>
      </div>
      <% } else { %>
      <table class="txn-table" id="txnTable">
        <thead>
          <tr>
            <th class="txn-icon-cell"></th>
            <th>Type</th>
            <th>Remark / Description</th>
            <th>Date &amp; Time</th>
            <th style="text-align:right;">Amount</th>
          </tr>
        </thead>
        <tbody id="txnBody">
          <%
            for (Map<String, Object> txn : transactions) {
              String type    = (String) txn.get("type");
              double amt     = (Double) txn.get("amount");
              String remark  = txn.get("remark") != null ? (String) txn.get("remark") : "—";
              Timestamp ts   = (Timestamp) txn.get("created_at");
              String dateStr = ts != null ? sdf.format(ts) : "—";
              boolean isSynthetic = txn.containsKey("synthetic");
              boolean isCredit = "CREDIT".equalsIgnoreCase(type);
              String rowCls  = isCredit ? "credit" : "debit";
          %>
          <tr data-type="<%= type %>" data-remark="<%= remark.toLowerCase() %>" data-amount="<%= String.format("%.2f", amt) %>"
              style="<%= isSynthetic ? "opacity:.7;font-style:italic;" : "" %>">
            <td class="txn-icon-cell">
              <div class="txn-icon <%= rowCls %>"><%= isCredit ? "⬆️" : "⬇️" %></div>
            </td>
            <td>
              <span class="txn-badge <%= rowCls %>"><%= isCredit ? "Credit" : "Debit" %></span>
            </td>
            <td>
              <div class="remark-text" title="<%= remark %>"><%= remark %></div>
            </td>
            <td style="color:var(--muted);font-size:.82rem;white-space:nowrap;"><%= dateStr %></td>
            <td class="amt-col">
              <span class="<%= isCredit ? "amt-credit" : "amt-debit" %>">
                <%= isCredit ? "+" : "−" %>₹<%= String.format("%.2f", amt) %>
              </span>
            </td>
          </tr>
          <% } %>
        </tbody>
      </table>

      <!-- Pagination info -->
      <div class="pagination">
        <span id="pgInfo">Showing <span id="pgShown"><%= transactions.size() %></span> of <%= transactions.size() %> transactions</span>
        <div class="page-btns" id="pgBtns"></div>
      </div>
      <% } %>
    </div>

  </div><!-- /content -->
</div><!-- /main -->

<script>
// Clock
function updateClock() {
  const now = new Date();
  document.getElementById('clk').textContent =
    now.toLocaleTimeString('en-US',{hour:'2-digit',minute:'2-digit'}) +
    ' · ' + now.toLocaleDateString('en-US',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock,1000);

// ── FILTER / SEARCH ───────────────────────────────────────
var currentFilter = 'all';
const ROWS_PER_PAGE = 20;
var currentPage = 1;

function setFilter(type, btn) {
  currentFilter = type;
  document.querySelectorAll('.chip').forEach(c => {
    c.className = 'chip';
  });
  if (type === 'all')    btn.classList.add('active-all');
  else if (type === 'CREDIT') btn.classList.add('active-credit');
  else                        btn.classList.add('active-debit');
  currentPage = 1;
  renderTable();
}

function filterTxns() {
  currentPage = 1;
  renderTable();
}

function getFilteredRows() {
  const search = (document.getElementById('txnSearch')?.value || '').toLowerCase();
  const rows   = Array.from(document.querySelectorAll('#txnBody tr'));
  return rows.filter(row => {
    const type   = row.getAttribute('data-type') || '';
    const remark = row.getAttribute('data-remark') || '';
    const amount = row.getAttribute('data-amount') || '';
    const matchType   = (currentFilter === 'all') || (type === currentFilter);
    const matchSearch = !search || remark.includes(search) || amount.includes(search);
    return matchType && matchSearch;
  });
}

function renderTable() {
  const allRows = Array.from(document.querySelectorAll('#txnBody tr'));
  // Hide all first
  allRows.forEach(r => r.style.display = 'none');

  const filtered = getFilteredRows();
  const total    = filtered.length;
  const start    = (currentPage - 1) * ROWS_PER_PAGE;
  const end      = Math.min(start + ROWS_PER_PAGE, total);

  filtered.slice(start, end).forEach(r => r.style.display = '');

  // Update info
  const info = document.getElementById('pgInfo');
  if (info) {
    const shown = document.getElementById('pgShown');
    if (shown) shown.textContent = (end - start);
    info.innerHTML = 'Showing <span id="pgShown">'+(end-start)+'</span> of '+total+' transactions';
  }

  // Pagination buttons
  const totalPages = Math.ceil(total / ROWS_PER_PAGE);
  const pgBtns = document.getElementById('pgBtns');
  if (pgBtns) {
    pgBtns.innerHTML = '';
    if (totalPages > 1) {
      // Prev
      const prev = document.createElement('button');
      prev.className = 'pg-btn';
      prev.textContent = '‹ Prev';
      prev.disabled = (currentPage === 1);
      prev.onclick = function() { currentPage--; renderTable(); };
      pgBtns.appendChild(prev);

      // Page numbers
      for (let i = 1; i <= totalPages; i++) {
        if (totalPages > 7 && Math.abs(i - currentPage) > 2 && i !== 1 && i !== totalPages) continue;
        const btn = document.createElement('button');
        btn.className = 'pg-btn' + (i === currentPage ? ' active-pg' : '');
        btn.textContent = i;
        btn.onclick = (function(pg){ return function(){ currentPage = pg; renderTable(); }; })(i);
        pgBtns.appendChild(btn);
      }

      // Next
      const next = document.createElement('button');
      next.className = 'pg-btn';
      next.textContent = 'Next ›';
      next.disabled = (currentPage === totalPages);
      next.onclick = function() { currentPage++; renderTable(); };
      pgBtns.appendChild(next);
    }
  }
}

// Initial render
renderTable();

// ── CSV EXPORT ────────────────────────────────────────────
function exportCSV() {
  const rows = getFilteredRows();
  let csv = 'Type,Amount,Remark,Date\n';
  rows.forEach(function(row) {
    const type   = row.getAttribute('data-type');
    const amount = row.getAttribute('data-amount');
    const remark = (row.getAttribute('data-remark') || '').replace(/,/g, ' ');
    const dateEl = row.querySelectorAll('td')[3];
    const date   = dateEl ? dateEl.textContent.trim() : '';
    csv += type + ',' + amount + ',"' + remark + '","' + date + '"\n';
  });
  const blob = new Blob([csv], { type: 'text/csv' });
  const url  = URL.createObjectURL(blob);
  const a    = document.createElement('a');
  a.href     = url;
  a.download = 'wallet_transactions.csv';
  a.click();
  URL.revokeObjectURL(url);
}
</script>
</body>
</html>
