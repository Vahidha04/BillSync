<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%
    Integer staffId   = (Integer) session.getAttribute("deliveryStaffId");
    String  staffName = (String)  session.getAttribute("deliveryStaffName");
    if (staffId == null) {
        response.sendRedirect(request.getContextPath() + "/delivery?action=login");
        return;
    }
    String firstLetter = (staffName != null && !staffName.isEmpty())
            ? staffName.substring(0, 1).toUpperCase() : "D";
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — My Slots</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f7f6;--surface:#fff;--border:#dde8e5;--border-bright:#b8d4cf;
  --primary:#0a7e74;--primary-dim:#085c55;--primary-lt:#e8f5f3;
  --primary-glow:rgba(10,126,116,0.10);
  --accent:#f0c040;--accent-dim:#c9a020;
  --text:#1a2e2c;--muted:#6b8f8b;--text2:#3d5c58;
  --green:#27a96c;--green-lt:#d4edda;
  --red:#e05050;--amber:#d4872a;--purple:#7c5cbf;--blue:#185fa5;
  --sw:255px;--radius:12px;
}
html,body{min-height:100vh;font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text)}
body{display:flex}

/* ══ Sidebar ══ */
.sidebar{
  width:var(--sw);min-height:100vh;background:var(--primary);
  display:flex;flex-direction:column;position:fixed;top:0;left:0;bottom:0;z-index:100;
  box-shadow:2px 0 16px rgba(10,126,116,.15);
}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1.1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:1.5rem;font-weight:700;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{
  width:36px;height:36px;border-radius:50%;
  background:rgba(240,192,64,.25);border:2px solid rgba(240,192,64,.5);
  display:flex;align-items:center;justify-content:center;
  font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0;
}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;color:rgba(255,255,255,.45);padding:.8rem 1.3rem .3rem}
.nav-a{
  display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;
  font-size:.87rem;font-weight:500;color:rgba(255,255,255,.82);
  text-decoration:none;border-left:3px solid transparent;transition:all .18s;
}
.nav-a:hover{color:#fff;background:rgba(255,255,255,.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,.1)}
.btn-out{
  display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,.12);border:1px solid rgba(224,80,80,.3);
  border-radius:8px;color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;
  cursor:pointer;text-decoration:none;transition:background .2s;
}
.btn-out:hover{background:rgba(224,80,80,.22)}

/* ══ Main ══ */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column;min-height:100vh}
.topbar{
  background:var(--surface);border-bottom:1px solid var(--border);
  padding:.9rem 1.8rem;display:flex;align-items:center;justify-content:space-between;
  position:sticky;top:0;z-index:50;box-shadow:0 1px 4px rgba(10,126,116,.06);
}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent-dim)}
.live-chip{
  display:inline-flex;align-items:center;gap:5px;
  background:rgba(10,126,116,.08);border:1px solid rgba(10,126,116,.25);
  border-radius:20px;padding:4px 10px;font-size:.72rem;font-weight:700;color:var(--primary);
}
@keyframes pulse{0%,100%{opacity:1}50%{opacity:.3}}
.live-dot{width:7px;height:7px;border-radius:50%;background:var(--primary);animation:pulse 1.4s ease-in-out infinite}

.content{padding:1.5rem 1.75rem;flex:1}

/* ── Info banner ── */
.info-banner{
  display:flex;align-items:flex-start;gap:1rem;
  background:var(--primary-lt);border:1px solid rgba(10,126,116,.25);
  border-radius:var(--radius);padding:1rem 1.2rem;margin-bottom:1.4rem;
}
.ib-icon{font-size:1.4rem}
.info-rules{list-style:none;display:flex;flex-direction:column;gap:.35rem}
.info-rules li{font-size:.82rem;color:var(--text2)}

/* ── Page header ── */
.page-hdr{display:flex;align-items:center;justify-content:space-between;margin-bottom:1.2rem;flex-wrap:wrap;gap:.75rem}
.page-hdr h1{font-family:'Playfair Display',serif;font-size:1.3rem;color:var(--text)}
.date-nav{display:flex;align-items:center;gap:.6rem}
.btn-date{
  padding:.4rem .9rem;border-radius:8px;border:1.5px solid var(--border);
  background:var(--surface);color:var(--text2);font-size:.8rem;font-family:'DM Sans',sans-serif;
  cursor:pointer;transition:all .2s;
}
.btn-date:hover{border-color:var(--primary);color:var(--primary);background:var(--primary-glow)}
.date-label{font-size:.9rem;font-weight:600;color:var(--text);min-width:200px;text-align:center}

/* ── Section title ── */
.st{font-family:'Playfair Display',serif;font-size:1rem;color:var(--text);margin-bottom:.85rem;display:flex;align-items:center;gap:.5rem}
.st::after{content:'';flex:1;height:1px;background:var(--border)}

/* ── Slots grid ── */
#slots-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:1rem}
.loading-msg{grid-column:1/-1;text-align:center;padding:2rem;color:var(--muted)}

/* ── Slot card ── */
.slot-card{
  background:var(--surface);border:1.5px solid var(--border);border-radius:var(--radius);
  padding:1rem 1.1rem;display:flex;flex-direction:column;gap:.7rem;
  transition:box-shadow .2s,border-color .2s;position:relative;
}
.slot-card:hover{box-shadow:0 3px 16px rgba(10,126,116,.10)}
.sc-active{border-color:var(--primary)!important;box-shadow:0 0 0 2px rgba(10,126,116,.12)}
.sc-booked{border-color:var(--green)!important}
.sc-blocked{border-color:var(--red)!important;background:#fff8f8}
.sc-completed{background:#f8fffe;opacity:.85}
.sc-cancelled{opacity:.55;border-style:dashed}
.sc-past{opacity:.7}

.sc-header{display:flex;align-items:center;justify-content:space-between;gap:.5rem}
.sc-time{font-size:.9rem;font-weight:700;color:var(--text)}
.sc-badge{
  display:inline-flex;align-items:center;gap:4px;border-radius:20px;
  padding:3px 9px;font-size:.68rem;font-weight:700;letter-spacing:.04em;white-space:nowrap;
}
.badge-active   {background:rgba(10,126,116,.12);border:1px solid rgba(10,126,116,.3);color:var(--primary)}
.badge-booked   {background:#e8f0fb;border:1px solid #aac4f0;color:var(--blue)}
.badge-blocked  {background:#fde;border:1px solid #f1aeb5;color:var(--red)}
.badge-completed{background:var(--green-lt);border:1px solid #b8dfc5;color:#155724}
.badge-cancelled{background:#f0f0f0;border:1px solid #ddd;color:#888}
.badge-available{background:#f4f4f4;border:1.5px solid var(--border);color:var(--muted)}
.badge-past     {background:#f0f0f0;border:1px solid #ddd;color:#aaa}

.sc-meta{display:flex;gap:1rem;font-size:.78rem;color:var(--muted)}
.sc-meta strong{color:var(--text2)}

/* ── Delivery progress ── */
.delivery-progress{display:flex;flex-direction:column;gap:.35rem}
.dp-label{display:flex;justify-content:space-between;font-size:.76rem;color:var(--muted)}
.dp-label strong{color:var(--text)}
.dp-bar{height:6px;border-radius:4px;background:#e8eeed;overflow:hidden}
.dp-fill{height:100%;border-radius:4px;background:var(--primary);transition:width .4s ease}
.dp-fill.complete{background:var(--green)}

/* ── Bonus badge ── */
.bonus-badge{
  background:linear-gradient(90deg,#fff8e1,#fffde7);
  border:1px solid var(--accent);border-radius:8px;
  padding:.4rem .7rem;font-size:.78rem;font-weight:700;color:var(--accent-dim);
  text-align:center;
}

/* ── Break warning ── */
.break-warn{
  background:#fff1f0;border:1px solid #f1aeb5;border-radius:8px;
  padding:.4rem .7rem;font-size:.76rem;color:var(--red);
}

/* ── Actions ── */
.sc-actions{display:flex;gap:.5rem;flex-wrap:wrap;margin-top:.1rem}
.btn-book{
  padding:.42rem 1rem;border-radius:8px;border:none;cursor:pointer;
  background:var(--primary);color:#fff;font-size:.8rem;font-weight:600;
  font-family:'DM Sans',sans-serif;transition:background .2s;
}
.btn-book:hover{background:var(--primary-dim)}
.btn-book:disabled{opacity:.5;cursor:not-allowed}
.btn-cancel-slot{
  padding:.42rem 1rem;border-radius:8px;cursor:pointer;
  background:#fff;border:1.5px solid var(--red);color:var(--red);
  font-size:.8rem;font-weight:600;font-family:'DM Sans',sans-serif;transition:all .2s;
}
.btn-cancel-slot:hover{background:#fde;border-color:#c0392b}
.btn-sync{
  padding:.42rem 1rem;border-radius:8px;border:none;cursor:pointer;
  background:var(--purple);color:#fff;font-size:.8rem;font-weight:600;
  font-family:'DM Sans',sans-serif;transition:background .2s;
}
.btn-sync:hover{background:#6a4cad}

/* ── Live timer chip ── */
.live-chip-timer{
  display:inline-flex;align-items:center;gap:4px;
  background:rgba(10,126,116,.08);border:1px solid rgba(10,126,116,.2);
  border-radius:20px;padding:2px 8px;font-size:.7rem;font-weight:600;
  color:var(--primary);font-family:monospace;
}

/* ── Toast ── */
#toast{
  position:fixed;bottom:1.5rem;left:50%;transform:translateX(-50%) translateY(10px);
  background:#1a2e2c;color:#fff;padding:.6rem 1.3rem;border-radius:10px;
  font-size:.84rem;opacity:0;transition:opacity .3s,transform .3s;
  z-index:9999;pointer-events:none;white-space:nowrap;max-width:90vw;
}
#toast.show{opacity:1;transform:translateX(-50%) translateY(0)}
#toast.toast-success{background:var(--green)}
#toast.toast-error{background:var(--red)}
#toast.toast-info{background:var(--primary)}

/* ── Responsive ── */
@media(max-width:768px){
  body{flex-direction:column}
  .sidebar{position:relative;width:100%;min-height:auto;flex-direction:row;overflow-x:auto}
  .main{margin-left:0}
  .sb-nav{display:flex;flex-direction:row;padding:.4rem}
  .nav-lbl{display:none}
  .sb-brand,.sb-user{padding:.7rem .9rem}
  .sb-foot{padding:.5rem .9rem}
  #slots-grid{grid-template-columns:1fr}
}
</style>
</head>
<body>

<!-- ══ SIDEBAR ══ -->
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
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery">
      <span class="ni">📊</span>Dashboard
    </a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet">
      <span class="ni">💰</span>Wallet
    </a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance">
      <span class="ni">🕐</span>Attendance
    </a>
    <a class="nav-a active" href="deliverySlots.jsp">
      <span class="ni">📅</span>My Slots
    </a>
    <a class="nav-a" href="deliveryNotifications.jsp">
      <span class="ni">🔔</span>Notifications
    </a>
    <a class="nav-a" href="deliveryProfile.jsp">
      <span class="ni">👤</span>My Profile
    </a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<!-- ══ MAIN ══ -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — My Slots</div>
    <div style="display:flex;align-items:center;gap:.75rem">
      <div id="live-time" style="font-size:.8rem;color:var(--muted);font-family:monospace"></div>
      <div class="live-chip"><div class="live-dot"></div>LIVE</div>
    </div>
  </div>

  <div class="content">

    <!-- Info banner -->
    <div class="info-banner">
      <div class="ib-icon">🎯</div>
      <div>
        <ul class="info-rules">
          <li>📅 Book any <strong>future slot</strong> — cancel any time before it starts</li>
          <li>🚚 Complete <strong>5 deliveries</strong> in a slot → earn <strong>₹50 bonus</strong> instantly</li>
          <li>☕ Taking a break > <strong>10 min</strong> inside a slot blocks your bonus for that slot</li>
        </ul>
      </div>
    </div>

  <div class="page-hdr">
  <h1>📅 Slot Booking</h1>
  <div class="date-nav">
    <button class="btn-date" onclick="changeDate(-1)">← Prev</button>
    <div style="position:relative">
      <div class="date-label" id="date-label" onclick="toggleCal()" style="cursor:pointer;user-select:none">Today ▾</div>
      <div id="cal-popup" style="display:none;position:absolute;top:110%;right:0;z-index:200;
        background:#fff;border:1.5px solid var(--border);border-radius:var(--radius);
        box-shadow:0 8px 32px rgba(10,126,116,.15);padding:1rem;min-width:280px;">
        <div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:.75rem">
          <button onclick="calMonthShift(-1)" style="background:none;border:none;font-size:1.1rem;cursor:pointer;color:var(--primary);padding:.2rem .5rem">‹</button>
          <span id="cal-month-label" style="font-weight:700;font-size:.9rem;color:var(--text)"></span>
          <button onclick="calMonthShift(1)"  style="background:none;border:none;font-size:1.1rem;cursor:pointer;color:var(--primary);padding:.2rem .5rem">›</button>
        </div>
        <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:2px;margin-bottom:.4rem">
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Su</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Mo</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Tu</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">We</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Th</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Fr</div>
          <div style="text-align:center;font-size:.68rem;font-weight:700;color:var(--muted);padding:.2rem">Sa</div>
        </div>
        <div id="cal-days" style="display:grid;grid-template-columns:repeat(7,1fr);gap:2px"></div>
        <div style="margin-top:.75rem;border-top:1px solid var(--border);padding-top:.6rem;display:flex;gap:.5rem">
          <button onclick="jumpToday()" style="flex:1;padding:.4rem;background:var(--primary-lt);border:1px solid rgba(10,126,116,.25);border-radius:7px;color:var(--primary);font-size:.78rem;font-weight:600;cursor:pointer;font-family:'DM Sans',sans-serif">Today</button>
          <button onclick="jumpTomorrow()" style="flex:1;padding:.4rem;background:var(--primary-lt);border:1px solid rgba(10,126,116,.25);border-radius:7px;color:var(--primary);font-size:.78rem;font-weight:600;cursor:pointer;font-family:'DM Sans',sans-serif">Tomorrow</button>
        </div>
      </div>
    </div>
    <button class="btn-date" onclick="changeDate(1)">Next →</button>
  </div>
</div>

    <div class="st" id="grid-title">Today's Slots</div>
    <div id="slots-grid">
      <div class="loading-msg">⏳ Loading slots…</div>
    </div>

  </div><!-- /content -->
</div><!-- /main -->

<div id="toast"></div>

<script>
var CTX = '<%= request.getContextPath() %>';

/* ── Date state ── */
var today    = new Date(); today.setHours(0,0,0,0);
var viewDate = new Date(today);
var calMonth = new Date(today.getFullYear(), today.getMonth(), 1);

function fmtISO(d){
  return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');
}
function fmtLabel(d){
  var diff = Math.round((d - today) / 864e5);
  var base = d.toLocaleDateString('en-IN',{weekday:'short',day:'2-digit',month:'short'});
  if (diff === 0)  return '📅 Today — ' + base + ' ▾';
  if (diff === 1)  return '⏭ Tomorrow — ' + base + ' ▾';
  if (diff === -1) return '⏮ Yesterday — ' + base + ' ▾';
  return base + ' ▾';
}
function changeDate(delta){
  viewDate = new Date(viewDate.getTime() + delta * 864e5);
  calMonth = new Date(viewDate.getFullYear(), viewDate.getMonth(), 1);
  renderDate();
}
function renderDate(){
  document.getElementById('date-label').textContent = fmtLabel(viewDate);
  var isToday = fmtISO(viewDate) === fmtISO(today);
  document.getElementById('grid-title').childNodes[0].nodeValue =
    isToday ? "Today's Slots" :
    "Slots for " + viewDate.toLocaleDateString('en-IN',{weekday:'long',day:'2-digit',month:'short'});
  loadSlots(fmtISO(viewDate));
}

/* ── Calendar popup ── */
var calOpen = false;
function toggleCal(){
  calOpen = !calOpen;
  var popup = document.getElementById('cal-popup');
  popup.style.display = calOpen ? 'block' : 'none';
  if (calOpen) renderCal();
}
document.addEventListener('click', function(e){
  if (!document.querySelector('.date-nav').contains(e.target)){
    calOpen = false;
    document.getElementById('cal-popup').style.display = 'none';
  }
});
function calMonthShift(delta){
  calMonth = new Date(calMonth.getFullYear(), calMonth.getMonth() + delta, 1);
  renderCal();
}
function renderCal(){
  var months = ['January','February','March','April','May','June',
                'July','August','September','October','November','December'];
  document.getElementById('cal-month-label').textContent =
    months[calMonth.getMonth()] + ' ' + calMonth.getFullYear();

  var firstDay = calMonth.getDay(); // 0=Sun
  var daysInMonth = new Date(calMonth.getFullYear(), calMonth.getMonth()+1, 0).getDate();
  var todayISO = fmtISO(today);
  var viewISO  = fmtISO(viewDate);

  var html = '';
  // Empty cells before first day
  for (var i = 0; i < firstDay; i++){
    html += '<div></div>';
  }
  for (var d = 1; d <= daysInMonth; d++){
    var dd   = new Date(calMonth.getFullYear(), calMonth.getMonth(), d);
    var iso  = fmtISO(dd);
    var isT  = iso === todayISO;
    var isSel= iso === viewISO;

    var bg   = isSel ? 'var(--primary)' : isT ? 'var(--primary-lt)' : 'transparent';
    var col  = isSel ? '#fff' : isT ? 'var(--primary)' : 'var(--text)';
    var fw   = (isSel || isT) ? '700' : '400';
    var br   = '6px';

    html += '<div onclick="selectCalDate(\'' + iso + '\')" '
      + 'style="text-align:center;padding:.28rem .1rem;cursor:pointer;border-radius:' + br + ';'
      + 'background:' + bg + ';color:' + col + ';font-weight:' + fw + ';font-size:.82rem;'
      + 'transition:background .15s" '
      + 'onmouseover="if(this.style.background===\'transparent\')this.style.background=\'var(--primary-lt)\'" '
      + 'onmouseout="if(this.style.background===\'var(--primary-lt)\''
      + '&&\'' + iso + '\'!==\'' + viewISO + '\''
      + '&&\'' + iso + '\'!==\'' + todayISO + '\')this.style.background=\'transparent\'">'
      + d + '</div>';
  }
  document.getElementById('cal-days').innerHTML = html;
}
function selectCalDate(iso){
  viewDate = new Date(iso + 'T00:00:00');
  calMonth = new Date(viewDate.getFullYear(), viewDate.getMonth(), 1);
  calOpen  = false;
  document.getElementById('cal-popup').style.display = 'none';
  renderDate();
}
function jumpToday()    { selectCalDate(fmtISO(today)); }
function jumpTomorrow() { var t = new Date(today.getTime()+864e5); selectCalDate(fmtISO(t)); }

/* ── Clock ── */
function updateClock(){
  document.getElementById('live-time').textContent =
    new Date().toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit',second:'2-digit'});
}
updateClock(); setInterval(updateClock, 1000);

/* ── Load slots ── */
function loadSlots(dateStr){
  document.getElementById('slots-grid').innerHTML = '<div class="loading-msg">⏳ Loading slots…</div>';
  fetch(CTX + '/delivery/slots?action=list&date=' + dateStr)
    .then(function(r){ return r.json(); })
    .then(function(data){
      if (!data.success){ showToast(data.error || 'Failed to load slots', 'error'); return; }
      renderSlots(data.slots, dateStr);
    })
    .catch(function(){ showToast('Network error loading slots', 'error'); });
}

/* ── Render slots ── */
function renderSlots(slots, dateStr){
  var grid = document.getElementById('slots-grid');
  if (!slots || !slots.length){
    grid.innerHTML = '<div class="loading-msg">No slots found.</div>';
    return;
  }

  var html = '';
  slots.forEach(function(s){
    var cardCls = 'slot-card';
    if (s.isActive) cardCls += ' sc-active';
    if (s.isPast)   cardCls += ' sc-past';

    var badgeHtml = '', delivHtml = '', bonusHtml = '', breakHtml = '', actionHtml = '';

    if (s.booked) {
      var st = s.status;
      if      (st === 'ACTIVE')    { cardCls += ' sc-booked sc-active'; badgeHtml = mkBadge('🟢 Active',   'badge-active'); }
      else if (st === 'BOOKED')    { cardCls += ' sc-booked';           badgeHtml = mkBadge('📌 Booked',   'badge-booked'); }
      else if (st === 'BLOCKED')   { cardCls += ' sc-blocked';          badgeHtml = mkBadge('🚫 Blocked',  'badge-blocked'); }
      else if (st === 'COMPLETED') { cardCls += ' sc-completed';        badgeHtml = mkBadge('✅ Done',     'badge-completed'); }
      else if (st === 'CANCELLED') { cardCls += ' sc-cancelled';        badgeHtml = mkBadge('✖ Cancelled','badge-cancelled'); }

      if (st !== 'CANCELLED') {
        var pct      = Math.min(((s.deliveries || 0) / 5) * 100, 100);
        var complete = (s.deliveries || 0) >= 5;
        delivHtml =
          '<div class="delivery-progress">'
          + '<div class="dp-label">'
          + '<span>Deliveries: <strong>' + (s.deliveries || 0) + ' / 5</strong></span>'
          + (complete
              ? '<span style="color:var(--green);font-weight:700">🎯 Bonus unlocked!</span>'
              : '<span>' + (5 - (s.deliveries || 0)) + ' more to bonus</span>')
          + '</div>'
          + '<div class="dp-bar"><div class="dp-fill' + (complete ? ' complete' : '') + '" style="width:' + pct + '%"></div></div>'
          + '</div>';
      }
      if (s.bonusPaid) bonusHtml = '<div class="bonus-badge">🏆 ₹50 Bonus Earned!</div>';
      if (st === 'BLOCKED') {
        breakHtml = '<div class="break-warn">⚠ Break exceeded 10 min (' + (s.breakMinutes || 0) + ' min) — bonus blocked.</div>';
      } else if ((s.breakMinutes || 0) >= 7 && (st === 'ACTIVE' || st === 'BOOKED')) {
        breakHtml = '<div class="break-warn" style="background:#fffbeb;border-color:#fcd34d;color:#78350f">⏱ ' + s.breakMinutes + '/10 min break used — be careful!</div>';
      }
      var canCancel = (st === 'BOOKED') && !s.isActive && !s.isPast;
      if (canCancel) actionHtml += '<button class="btn-cancel-slot" onclick="cancelSlot(' + s.bookingId + ')">✖ Cancel</button>';
      if ((st === 'ACTIVE' || st === 'BOOKED') && s.isActive) actionHtml += '<button class="btn-sync" onclick="syncSlot()">🔄 Sync</button>';
    } else {
      if      (s.isActive) badgeHtml = mkBadge('⚡ LIVE NOW', 'badge-active');
      else if (s.isPast)   badgeHtml = mkBadge('Past',        'badge-past');
      else                 badgeHtml = mkBadge('Available',   'badge-available');
      if (s.bookable) actionHtml = '<button class="btn-book" onclick="bookSlot(' + s.slotId + ',\'' + dateStr + '\',this)">📅 Book This Slot</button>';
    }

    var liveChip = s.isActive
      ? '<span class="live-chip-timer" id="timer-' + s.slotId + '"><span class="live-dot"></span>--:--</span>'
      : '';

    html +=
      '<div class="' + cardCls + '" id="card-' + s.slotId + '">'
      + '<div class="sc-header">'
      +   '<div class="sc-time">⏰ ' + escHtml(s.label) + '</div>'
      +   '<div style="display:flex;align-items:center;gap:.4rem">' + liveChip + badgeHtml + '</div>'
      + '</div>'
      + '<div class="sc-meta">'
      +   '<span>👥 <strong>' + (s.staffCount || 0) + '</strong> staff booked</span>'
      +   '<span>📦 <strong>' + (s.deliveryCount || 0) + '</strong> deliveries</span>'
      + '</div>'
      + delivHtml + bonusHtml + breakHtml
      + (actionHtml ? '<div class="sc-actions">' + actionHtml + '</div>' : '')
      + '</div>';
  });

  grid.innerHTML = html;
  slots.forEach(function(s){
    if (s.isActive) startCountdown('timer-' + s.slotId, s.endTime);
  });
}

function mkBadge(label, cls){
  return '<span class="sc-badge ' + cls + '">' + label + '</span>';
}

/* ── Countdown ── */
function startCountdown(elemId, endTimeStr){
  function tick(){
    var el = document.getElementById(elemId);
    if (!el) return;
    var parts = endTimeStr.match(/(\d+):(\d+)\s*(AM|PM)/i);
    if (!parts) return;
    var h = parseInt(parts[1]), m = parseInt(parts[2]);
    if (parts[3].toUpperCase() === 'PM' && h !== 12) h += 12;
    if (parts[3].toUpperCase() === 'AM' && h === 12) h = 0;
    var end  = new Date(); end.setHours(h, m, 0, 0);
    var diff = Math.floor((end - new Date()) / 1000);
    if (diff <= 0){ el.innerHTML = '<span class="live-dot"></span>Ending'; return; }
    var mm = Math.floor(diff / 60), ss = diff % 60;
    el.innerHTML = '<span class="live-dot"></span>' + String(mm).padStart(2,'0') + ':' + String(ss).padStart(2,'0') + ' left';
  }
  tick(); setInterval(tick, 1000);
}

/* ── Book / Cancel / Sync ── */
function bookSlot(slotId, dateStr, btn){
  btn.disabled = true; btn.textContent = '⏳ Booking…';
  fetch(CTX + '/delivery/slots', {
    method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'},
    body:'action=book&slotId='+slotId+'&date='+dateStr
  }).then(function(r){ return r.json(); }).then(function(data){
    if (data.success){ showToast('✅ Slot booked!','success'); loadSlots(dateStr); }
    else { showToast(data.error||'Could not book slot','error'); btn.disabled=false; btn.textContent='📅 Book This Slot'; }
  }).catch(function(){ showToast('Network error','error'); btn.disabled=false; btn.textContent='📅 Book This Slot'; });
}
function cancelSlot(bookingId){
  if (!confirm('Cancel this slot booking?')) return;
  fetch(CTX + '/delivery/slots', {
    method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'},
    body:'action=cancel&bookingId='+bookingId
  }).then(function(r){ return r.json(); }).then(function(data){
    showToast(data.success ? 'Booking cancelled.' : (data.error||'Could not cancel'), data.success?'info':'error');
    if (data.success) loadSlots(fmtISO(viewDate));
  }).catch(function(){ showToast('Network error','error'); });
}
function syncSlot(){
  fetch(CTX + '/delivery/slots', {
    method:'POST', headers:{'Content-Type':'application/x-www-form-urlencoded'},
    body:'action=sync'
  }).then(function(r){ return r.json(); }).then(function(data){
    showToast(data.bonusAwarded?'🏆 ₹50 bonus credited!':(data.message||'Synced!'), data.bonusAwarded?'success':'info');
    loadSlots(fmtISO(viewDate));
  }).catch(function(){ showToast('Network error','error'); });
}

/* ── Toast ── */
var toastTimer;
function showToast(msg, type){
  var t = document.getElementById('toast');
  t.textContent = msg;
  t.className = 'show toast-' + (type||'info');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(function(){ t.className=''; }, 3500);
}
function escHtml(s){
  if (!s) return '';
  return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

/* ── Auto-refresh every 30s when viewing today ── */
setInterval(function(){ if (fmtISO(viewDate)===fmtISO(today)) loadSlots(fmtISO(today)); }, 30000);

/* ── Init ── */
renderDate();
</script>
</body>
</html>
