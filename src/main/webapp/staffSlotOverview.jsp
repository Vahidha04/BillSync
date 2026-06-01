<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equals("admin") && !role.equals("staff"))) {
        response.sendRedirect(request.getContextPath() + "/login");
        return;
    }
    boolean isAdmin = role.equals("admin");
    String backLink = isAdmin
        ? request.getContextPath() + "/adminDashboard.jsp"
        : request.getContextPath() + "/staffDashboard.jsp";
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Delivery Slot Overview</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:ital,wght@0,400;0,500;0,600;0,700;1,400&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f7f6;
  --surface:#ffffff;
  --border:#dde8e5;
  --border-bright:#b8d4cf;
  --primary:#0a7e74;
  --primary-dim:#085c55;
  --primary-glow:rgba(10,126,116,0.08);
  --accent:#f0c040;
  --accent-dim:#c9a020;
  --text:#1a2e2c;
  --muted:#6b8f8b;
  --purple:#7c5cbf;
  --blue:#185fa5;
  --red:#c0392b;
  --red-bg:rgba(192,57,43,0.08);
  --red-border:rgba(192,57,43,0.25);
  --radius:12px;
}
html,body{height:100%;font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);min-height:100vh}

/* ── Topbar ── */
.topbar{display:flex;align-items:center;justify-content:space-between;padding:14px 28px;background:var(--surface);border-bottom:1px solid var(--border);position:sticky;top:0;z-index:100;box-shadow:0 1px 6px rgba(10,126,116,0.07)}
.topbar-left{display:flex;align-items:center;gap:14px}
.logo{font-family:'Playfair Display',serif;font-size:1.2rem;font-weight:700;color:var(--primary)}
.logo span{color:var(--accent-dim)}
.page-title{font-size:.82rem;font-weight:600;color:var(--muted);border-left:1px solid var(--border);padding-left:14px}
.topbar-right{display:flex;align-items:center;gap:12px}
.live-pill{display:inline-flex;align-items:center;gap:6px;background:rgba(10,126,116,.08);border:1px solid rgba(10,126,116,.25);border-radius:20px;padding:5px 12px;font-size:.72rem;font-weight:700;color:var(--primary)}
@keyframes pulse{0%,100%{opacity:1}50%{opacity:.3}}
.live-dot{width:7px;height:7px;border-radius:50%;background:var(--primary);animation:pulse 1.4s ease-in-out infinite}
.clock-badge{font-size:.82rem;color:var(--muted);font-family:monospace}
.back-link{font-size:.8rem;color:var(--muted);text-decoration:none;padding:6px 14px;border:1px solid var(--border);border-radius:8px;transition:all .2s}
.back-link:hover{color:var(--primary);border-color:var(--primary);background:var(--primary-glow)}

/* ── Main ── */
.main{padding:24px 28px;max-width:1200px;margin:0 auto;width:100%}

/* ── Controls ── */
.controls{display:flex;align-items:center;gap:14px;margin-bottom:22px;flex-wrap:wrap}
.date-label-ctrl{font-size:.76rem;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.06em}
input[type="date"]{background:var(--surface);border:1.5px solid var(--border);border-radius:8px;color:var(--text);padding:7px 12px;font-size:.82rem;cursor:pointer;outline:none;transition:border-color .2s}
input[type="date"]:hover,input[type="date"]:focus{border-color:var(--primary)}
.refresh-btn{display:inline-flex;align-items:center;gap:6px;background:var(--surface);border:1.5px solid var(--border);color:var(--muted);border-radius:8px;padding:7px 16px;font-size:.8rem;cursor:pointer;transition:all .2s;font-family:'DM Sans',sans-serif}
.refresh-btn:hover{border-color:var(--primary);color:var(--primary);background:var(--primary-glow)}
.spin{display:inline-block;transition:transform .5s}

/* ── Summary cards ── */
.summary-strip{display:grid;grid-template-columns:repeat(4,1fr);gap:14px;margin-bottom:24px}
@media(max-width:700px){.summary-strip{grid-template-columns:1fr 1fr}}
.sum-card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:18px 20px;position:relative;overflow:hidden;transition:box-shadow .2s,border-color .2s}
.sum-card:hover{border-color:var(--border-bright);box-shadow:0 4px 20px rgba(10,126,116,.09)}
.sum-card::before{content:'';position:absolute;top:0;left:0;right:0;height:3px;border-radius:var(--radius) var(--radius) 0 0}
.sum-card:nth-child(1)::before{background:linear-gradient(90deg,var(--blue),#60a5fa)}
.sum-card:nth-child(2)::before{background:linear-gradient(90deg,var(--primary),#4db8af)}
.sum-card:nth-child(3)::before{background:linear-gradient(90deg,var(--accent-dim),var(--accent))}
.sum-card:nth-child(4)::before{background:linear-gradient(90deg,var(--purple),#c084fc)}
.sum-val{font-size:2rem;font-weight:700;color:var(--primary);line-height:1;margin-bottom:6px}
.sum-val.gold{color:var(--accent-dim)}
.sum-val.purple{color:var(--purple)}
.sum-val.blue{color:var(--blue)}
.sum-lbl{font-size:.68rem;color:var(--muted);text-transform:uppercase;letter-spacing:.08em;font-weight:600}

/* ── Table card ── */
.table-card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);overflow:hidden;box-shadow:0 2px 14px rgba(10,126,116,.06)}
.table-card-head{padding:14px 20px;border-bottom:1px solid var(--border);display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:8px;background:linear-gradient(135deg,rgba(10,126,116,.05),rgba(10,126,116,.02))}
.table-card-head h2{font-size:.92rem;font-weight:700;color:var(--text)}
.table-date-label{font-size:.76rem;color:var(--muted);font-weight:500}
table{width:100%;border-collapse:collapse}
thead tr{background:#f0f6f5}
th{padding:11px 16px;font-size:.67rem;color:var(--primary);text-transform:uppercase;letter-spacing:.08em;font-weight:700;text-align:left;border-bottom:1px solid var(--border)}
td{padding:14px 16px;font-size:.84rem;border-bottom:1px solid var(--border);vertical-align:middle;color:var(--text)}
tr:last-child td{border-bottom:none}
tr.row-live{background:rgba(10,126,116,.05)}
tr.row-live td:first-child{border-left:3px solid var(--primary)}
tr:not(.row-live):hover td{background:#f8fffe}
tr.row-blocked-any td:first-child{border-left:3px solid var(--red)}

/* ── Cell styles ── */
.slot-num{font-size:.75rem;color:var(--muted);font-weight:600}
.slot-time{font-size:.86rem;font-weight:600;color:var(--text)}
.badge{display:inline-flex;align-items:center;gap:5px;border-radius:20px;padding:4px 11px;font-size:.69rem;font-weight:700;letter-spacing:.04em}
.badge-live{background:rgba(10,126,116,.1);border:1px solid rgba(10,126,116,.3);color:var(--primary)}
.badge-done{background:#f0f0f0;border:1px solid #ddd;color:#888}
.badge-upcoming{background:transparent;border:1.5px solid var(--border);color:var(--muted)}
.staff-num{font-size:1rem;font-weight:700;color:var(--blue)}
.del-num{font-size:1rem;font-weight:700;color:var(--primary)}
.bonus-val{font-size:.9rem;font-weight:700;color:var(--accent-dim)}
.bonus-zero{color:#bbb}
.prog-wrap{display:flex;align-items:center;gap:8px;margin-top:4px}
.prog-bar{width:68px;height:5px;border-radius:4px;background:#e8eeed;overflow:hidden;flex-shrink:0}
.prog-fill{height:100%;border-radius:4px;background:var(--primary);transition:width .5s ease}
.prog-pct{font-size:.68rem;color:var(--muted)}

/* ── Staff sub-rows ── */
.staff-sub-row{display:flex;align-items:center;justify-content:space-between;gap:8px;padding:6px 0;border-bottom:1px solid var(--border)}
.staff-sub-row:last-child{border-bottom:none}
.staff-sub-row.is-blocked{background:rgba(192,57,43,.03);border-radius:6px;padding:6px 6px;margin:2px -6px}
.sub-staff-name{font-size:.78rem;font-weight:600;color:var(--text)}
.sub-staff-meta{font-size:.70rem;color:var(--muted);margin-top:2px;display:flex;align-items:center;gap:6px;flex-wrap:wrap}

/* ── Status pills inside sub-rows ── */
.pill{display:inline-block;padding:1px 8px;font-size:.62rem;font-weight:700;border-radius:10px;white-space:nowrap}
.pill-blocked{background:var(--red-bg);border:1px solid var(--red-border);color:var(--red)}
.pill-active{background:rgba(10,126,116,.1);border:1px solid rgba(10,126,116,.3);color:var(--primary)}
.pill-completed{background:#f0f0f0;border:1px solid #ddd;color:#888}
.pill-booked{background:rgba(24,95,165,.08);border:1px solid rgba(24,95,165,.25);color:var(--blue)}

/* ── Deliveries counter ── */
.del-counter{font-weight:700}
.del-counter.full{color:var(--primary)}
.del-counter.partial{color:var(--muted)}
.break-warn{color:var(--red);font-size:.68rem}

/* ── Buttons ── */
.btn-credit{padding:4px 10px;font-size:.72rem;font-weight:600;border-radius:6px;border:1.5px solid var(--border);background:var(--surface);color:var(--text);cursor:pointer;white-space:nowrap;font-family:'DM Sans',sans-serif;transition:all .2s}
.btn-credit:hover:not([disabled]){border-color:var(--primary);color:var(--primary);background:var(--primary-glow)}
.btn-credit.warn{border-color:var(--red-border);color:var(--red)}
.btn-credit.warn:hover:not([disabled]){background:var(--red-bg)}
.btn-credit-disabled{opacity:.4;cursor:not-allowed}
.btn-paid{display:inline-block;padding:4px 10px;font-size:.72rem;font-weight:600;border-radius:6px;border:1.5px solid rgba(10,126,116,.3);background:rgba(10,126,116,.08);color:var(--primary);white-space:nowrap}

/* ── States ── */
.loading-row td{text-align:center;padding:36px;color:var(--muted);font-size:.84rem}
@keyframes shimmer{0%{opacity:.3}50%{opacity:1}100%{opacity:.3}}
.loading-dot{animation:shimmer 1.2s ease-in-out infinite}
.empty-row td{text-align:center;padding:28px;color:var(--muted);font-size:.84rem}

@media(max-width:900px){.main{padding:16px}th,td{padding:10px 12px}}
@media(max-width:600px){.topbar{padding:12px 16px}.topbar .page-title{display:none}th:nth-child(6),td:nth-child(6){display:none}}
</style>
</head>
<body>

<header class="topbar">
  <div class="topbar-left">
    <div class="logo">Bill<span>Sync</span></div>
    <div class="page-title">Delivery Slot Overview</div>
  </div>
  <div class="topbar-right">
    <div class="live-pill"><div class="live-dot"></div>Auto-refresh 30s</div>
    <div class="clock-badge" id="clock">--:--:--</div>
    <a href="<%= backLink %>" class="back-link">← Dashboard</a>
  </div>
</header>

<main class="main">

  <div class="controls">
    <div style="display:flex;align-items:center;gap:8px">
      <span class="date-label-ctrl">DATE</span>
      <input type="date" id="date-picker" value="">
    </div>
    <button class="refresh-btn" id="refresh-btn" onclick="triggerRefresh()">
      <span class="spin" id="spin-icon">⟳</span> Refresh
    </button>
  </div>

  <div class="summary-strip">
    <div class="sum-card"><div class="sum-val blue" id="s-staff">—</div><div class="sum-lbl">Staff Working Today</div></div>
    <div class="sum-card"><div class="sum-val" id="s-deliveries">—</div><div class="sum-lbl">Total Deliveries</div></div>
    <div class="sum-card"><div class="sum-val gold" id="s-bonus">—</div><div class="sum-lbl">Total Bonuses Paid</div></div>
    <div class="sum-card"><div class="sum-val purple" id="s-active-slot">—</div><div class="sum-lbl">Current Active Slot</div></div>
  </div>

  <div class="table-card">
    <div class="table-card-head">
      <h2>All 12 Delivery Slots</h2>
      <span class="table-date-label" id="table-date-label">Loading…</span>
    </div>
    <table>
      <thead>
        <tr>
          <th>#</th>
          <th>Time Window</th>
          <th>Status</th>
          <th>Staff</th>
          <th>Deliveries</th>
          <th>Staff / Actions</th>
          <th>Bonus (₹50 / 5 del.)</th>
        </tr>
      </thead>
      <tbody id="slots-tbody">
        <tr class="loading-row"><td colspan="7"><span class="loading-dot">Loading slots…</span></td></tr>
      </tbody>
    </table>
  </div>

</main>

<script>
var CTX      = '<%= request.getContextPath() %>';
var todayStr = new Date().toISOString().split('T')[0];

var dp = document.getElementById('date-picker');
dp.value = todayStr;
dp.addEventListener('change', function(){ loadSlots(this.value); });

function updateClock(){
  var n = new Date();
  document.getElementById('clock').textContent =
    n.toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit',second:'2-digit'}) + ' IST';
}
updateClock();
setInterval(updateClock, 1000);

function triggerRefresh(){
  var icon = document.getElementById('spin-icon');
  icon.style.transform = 'rotate(360deg)';
  setTimeout(function(){ icon.style.transform = ''; }, 500);
  loadSlots(dp.value);
}

function loadSlots(dateStr) {
  document.getElementById('table-date-label').textContent = formatDateLabel(dateStr);
  document.getElementById('slots-tbody').innerHTML =
    '<tr class="loading-row"><td colspan="7"><span class="loading-dot">Loading slots…</span></td></tr>';

  fetch(CTX + '/delivery/slots?action=admin&date=' + dateStr)
    .then(function(r){
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return r.text();
    })
    .then(function(raw){
      var data;
      try { data = JSON.parse(raw); }
      catch(e){
        document.getElementById('slots-tbody').innerHTML =
          '<tr><td colspan="7" style="padding:20px;text-align:center;color:#e05050;font-family:monospace">'
          + '❌ Server error — check Tomcat logs.<br><small>'
          + raw.substring(0,300).replace(/</g,'&lt;') + '</small></td></tr>';
        return;
      }
      if (!data.success){
        document.getElementById('slots-tbody').innerHTML =
          '<tr><td colspan="7" style="padding:20px;text-align:center;color:#e05050">'
          + '❌ ' + (data.error || data.message || 'Unknown error') + '</td></tr>';
        return;
      }
      renderSlots(data.slots, dateStr, data.currentSlot);
    })
    .catch(function(err){
      document.getElementById('slots-tbody').innerHTML =
        '<tr><td colspan="7" style="padding:20px;text-align:center;color:#e05050">❌ ' + err.message + '</td></tr>';
    });
}

/* ═══════════════════════════════════════════════════════════════════
   FIX 2 — renderSlots: shows BLOCKED badge, always shows deliveries
   ═══════════════════════════════════════════════════════════════════ */
function renderSlots(slots, dateStr, currentSlot) {
  var isPast  = dateStr < todayStr;
  var isToday = dateStr === todayStr;

  var totalDel = 0, totalBonus = 0;
  var staffSet = new Set();
  var activeLabel = '—';
  var html = '';

  slots.forEach(function(s){
    var isLive = isToday && (s.slotNumber === currentSlot);
    if (isLive) activeLabel = s.label;
    totalDel   += (s.deliveriesTotal || 0);
    totalBonus += (s.bonusTotal || 0);

    if (s.staffNames) {
      s.staffNames.split(',').forEach(function(n){ var t=n.trim(); if(t) staffSet.add(t); });
    }

    /* Slot status badge */
    var badgeHtml;
    if (isLive) {
      badgeHtml = '<span class="badge badge-live">'
        + '<span style="width:6px;height:6px;display:inline-block;border-radius:50%;'
        + 'background:var(--primary);animation:pulse 1.4s ease-in-out infinite"></span>LIVE</span>';
    } else if (isPast || (isToday && s.slotNumber < currentSlot)) {
      badgeHtml = '<span class="badge badge-done">Completed</span>';
    } else {
      badgeHtml = '<span class="badge badge-upcoming">Upcoming</span>';
    }

    /* Delivery progress bar */
    var staffCount = s.staffCount || 0;
    var target     = staffCount > 0 ? staffCount * 5 : 5;
    var pct        = Math.min(((s.deliveriesTotal || 0) / target) * 100, 100);
    var progBar    =
      '<div class="prog-wrap">'
      + '<div class="prog-bar"><div class="prog-fill" style="width:' + pct.toFixed(0) + '%"></div></div>'
      + '<span class="prog-pct">' + pct.toFixed(0) + '%</span>'
      + '</div>';

    var bonusHtml = s.bonusTotal > 0
      ? '<span class="bonus-val">₹' + Number(s.bonusTotal).toFixed(0) + '</span>'
      : '<span class="bonus-val bonus-zero">—</span>';

    /* ── FIX 2: Per-staff sub-rows — always show data, show BLOCKED badge ── */
    var hasBlocked    = false;
    var staffDetailHtml = '';

    if (s.staffDetail && s.staffDetail.length > 0) {
      s.staffDetail.forEach(function(sd) {
        var status       = sd.status || 'BOOKED';
        var deliveries   = sd.deliveries || 0;
        var breakMinutes = sd.breakMinutes || 0;
        var isBlocked    = status === 'BLOCKED';
        if (isBlocked) hasBlocked = true;

        /* -- Status pill (always visible) -- */
        var statusPill = '';
        if (isBlocked) {
          statusPill = '<span class="pill pill-blocked">🚫 BLOCKED</span>';
        } else if (status === 'ACTIVE') {
          statusPill = '<span class="pill pill-active">● ACTIVE</span>';
        } else if (status === 'COMPLETED') {
          statusPill = '<span class="pill pill-completed">✓ DONE</span>';
        } else if (status === 'BOOKED') {
          statusPill = '<span class="pill pill-booked">📋 BOOKED</span>';
        }

        /* -- Deliveries counter (always visible even when BLOCKED) -- */
        var delClass   = deliveries >= 5 ? 'del-counter full' : 'del-counter partial';
        var delDisplay = '<span class="' + delClass + '">' + deliveries + '/5 del</span>';

        /* -- Break warning (shows if > 0) -- */
        var breakDisplay = '';
        if (breakMinutes > 0) {
          var breakClass = breakMinutes > 10 ? 'break-warn' : '';
          breakDisplay = '<span class="' + breakClass + '">⏸ ' + breakMinutes + 'min break</span>';
        }

        /* -- Credit bonus button logic -- */
        var btnHtml;
        if (sd.bonusPaid) {
          btnHtml = '<span class="btn-paid">✓ Paid</span>';
        } else if (isBlocked && deliveries >= 5) {
        	  /* BLOCKED but still hit 5 deliveries — admin can manually override */
        	  btnHtml = '<button class="btn-credit warn" '
        	          + 'title="Blocked (break > 10 min). Hit 5 deliveries but bonus not auto-awarded. Admin can override."'
        	          + ' onclick="creditBonus(' + sd.bookingId + ',' + sd.staffId + ',this)">'
        	          + '⚠ Credit ₹50</button>';
        	} else if (!isBlocked && deliveries >= 5) {
          btnHtml = '<button class="btn-credit" '
                  + 'onclick="creditBonus(' + sd.bookingId + ',' + sd.staffId + ',this)">'
                  + 'Credit ₹50</button>';
        } else {
          btnHtml = '<button class="btn-credit btn-credit-disabled" disabled '
                  + 'title="Need ' + (5 - deliveries) + ' more deliveries for bonus">'
                  + 'Credit ₹50</button>';
        }

        staffDetailHtml +=
          '<div class="staff-sub-row' + (isBlocked ? ' is-blocked' : '') + '">'
          + '<div style="flex:1;min-width:0">'
          +   '<div class="sub-staff-name">' + escHtml(sd.staffName) + ' ' + statusPill + '</div>'
          +   '<div class="sub-staff-meta">'
          +     delDisplay
          +     ' · <span style="color:var(--muted)">#' + sd.bookingId + '</span>'
          +     (breakMinutes > 0 ? ' · ' + breakDisplay : '')
          +   '</div>'
          + '</div>'
          + '<div style="flex-shrink:0">' + btnHtml + '</div>'
          + '</div>';
      });
    } else {
      staffDetailHtml = '<span style="color:var(--muted);font-size:.75rem;font-style:italic">No staff booked</span>';
    }

    /* Highlight row left border red if any staff is BLOCKED */
    var rowClass = isLive ? 'row-live' : (hasBlocked ? 'row-blocked-any' : '');

    html +=
      '<tr class="' + rowClass + '">'
      + '<td><span class="slot-num">' + s.slotNumber + '</span></td>'
      + '<td><span class="slot-time">' + escHtml(s.label) + '</span></td>'
      + '<td>' + badgeHtml + '</td>'
      + '<td><span class="staff-num">' + staffCount + '</span></td>'
      + '<td><span class="del-num">' + (s.deliveriesTotal || 0) + '</span>' + progBar + '</td>'
      + '<td>' + staffDetailHtml + '</td>'
      + '<td>' + bonusHtml + '</td>'
      + '</tr>';
  });

  document.getElementById('slots-tbody').innerHTML =
    html || '<tr class="empty-row"><td colspan="7">No data for this date.</td></tr>';

  document.getElementById('s-staff').textContent      = isToday ? staffSet.size : '—';
  document.getElementById('s-deliveries').textContent  = totalDel;
  document.getElementById('s-bonus').textContent       = '₹' + totalBonus.toFixed(0);
  document.getElementById('s-active-slot').textContent = isToday ? activeLabel : '—';
}

function creditBonus(bookingId, staffId, btn) {
  btn.disabled = true;
  btn.textContent = 'Crediting…';

  fetch(CTX + '/delivery/slots', {
    method: 'POST',
    headers: {'Content-Type': 'application/x-www-form-urlencoded'},
    body: 'action=creditbonus&bookingId=' + bookingId + '&staffId=' + staffId
  })
  .then(function(r) { return r.json(); })
  .then(function(data) {
    if (data.success) {
      btn.outerHTML = '<span class="btn-paid">✓ Paid</span>';
      loadSlots(dp.value);
    } else {
      btn.disabled = false;
      btn.textContent = 'Credit ₹50';
      alert(data.message || data.error || 'Failed to credit bonus');
    }
  })
  .catch(function(e) {
    btn.disabled = false;
    btn.textContent = 'Credit ₹50';
    alert('Network error: ' + e.message);
  });
}

function formatDateLabel(dateStr){
  return new Date(dateStr+'T00:00:00').toLocaleDateString('en-IN',
    {weekday:'short',year:'numeric',month:'short',day:'numeric'});
}
function escHtml(s){
  if(!s) return '';
  return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

setInterval(function(){ if(dp.value === todayStr) loadSlots(todayStr); }, 30000);
loadSlots(todayStr);
</script>
</body>
</html>
