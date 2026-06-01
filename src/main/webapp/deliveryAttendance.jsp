<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.List, java.util.Map, java.math.BigDecimal" %>
<%
    Integer staffId   = (Integer) session.getAttribute("deliveryStaffId");
    String  staffName = (String)  session.getAttribute("deliveryStaffName");
    if (staffId == null) { response.sendRedirect(request.getContextPath() + "/delivery?action=login"); return; }

    BigDecimal todayHours = (BigDecimal) request.getAttribute("todayHours");
    if (todayHours == null) todayHours = BigDecimal.ZERO;

    @SuppressWarnings("unchecked")
    List<Map<String, Object>> attendance = (List<Map<String, Object>>) request.getAttribute("attendance");
    if (attendance == null) attendance = new java.util.ArrayList<>();

    // Fetch break records for this staff member
    // break_logs table: id, staff_id, break_start, break_end, break_minutes, work_date
    java.util.Map<String, java.util.List<Map<String, Object>>> breaksByDate = new java.util.LinkedHashMap<>();
    try (java.sql.Connection _bc = com.sibs.dao.DBConnection.getConnection();
         java.sql.PreparedStatement _bp = _bc.prepareStatement(
             "SELECT DATE(break_start) AS work_date, break_start, break_end, " +
             "TIMESTAMPDIFF(MINUTE, break_start, COALESCE(break_end, NOW())) AS break_minutes " +
             "FROM break_logs WHERE staff_id = ? ORDER BY break_start DESC")) {
        _bp.setInt(1, staffId);
        java.sql.ResultSet _br = _bp.executeQuery();
        while (_br.next()) {
            String dateKey = _br.getString("work_date");
            if (dateKey == null) continue;
            breaksByDate.computeIfAbsent(dateKey, k -> new java.util.ArrayList<>())
                        .add(java.util.Map.of(
                            "break_start",   _br.getTimestamp("break_start"),
                            "break_end",     _br.getTimestamp("break_end") != null ? _br.getTimestamp("break_end") : null,
                            "break_minutes", _br.getInt("break_minutes")
                        ));
        }
    } catch(Exception _bex) { /* break_logs table may not exist yet — silently skip */ }

    BigDecimal totalHours = BigDecimal.ZERO;
    for (Map<String, Object> row : attendance) {
        BigDecimal h = (BigDecimal) row.get("hours_worked");
        if (h != null) totalHours = totalHours.add(h);
    }

    // Count total break sessions across all days
    int totalBreaks = 0;
    for (java.util.List<Map<String, Object>> bl : breaksByDate.values()) totalBreaks += bl.size();

    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";

    java.text.SimpleDateFormat dtf = new java.text.SimpleDateFormat("dd MMM yyyy");
    java.text.SimpleDateFormat tf  = new java.text.SimpleDateFormat("hh:mm a");
    java.text.SimpleDateFormat keyFmt = new java.text.SimpleDateFormat("yyyy-MM-dd");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Attendance</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f2f5f4;
  --surface:#ffffff;
  --border:#e0eae8;
  --border-md:#c8ddd9;
  --primary:#0a7e74;
  --primary-lt:#e8f5f3;
  --primary-dim:#085c55;
  --accent:#f0c040;
  --accent-dim:#c9a020;
  --text:#1a2e2c;
  --muted:#6b8f8b;
  --sw:240px;
  --red:#c0392b;
  --red-lt:rgba(192,57,43,.08);
  --blue:#185fa5;
  --radius:12px;
  --radius-lg:16px;
}
html,body{height:100%;font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text)}
body{display:flex;min-height:100vh}

/* ── Sidebar ── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100}
.sb-brand{padding:1.2rem 1rem;border-bottom:1px solid rgba(255,255,255,.1);display:flex;align-items:center;gap:.6rem}
.sb-icon{width:34px;height:34px;border-radius:9px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1.1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:1.15rem;font-weight:700;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.8rem 1rem;border-bottom:1px solid rgba(255,255,255,.08);display:flex;align-items:center;gap:.6rem}
.sb-avatar{width:34px;height:34px;border-radius:50%;background:rgba(240,192,64,.2);border:1.5px solid rgba(240,192,64,.4);
  display:flex;align-items:center;justify-content:center;font-size:.85rem;font-weight:700;color:var(--accent)}
.sb-uname{font-size:.84rem;font-weight:600;color:#fff}
.sb-role{font-size:.65rem;text-transform:uppercase;letter-spacing:.07em;color:rgba(240,192,64,.8)}
.nav-a{display:flex;align-items:center;gap:.65rem;padding:.6rem 1.2rem;font-size:.84rem;font-weight:500;
  color:rgba(255,255,255,.78);text-decoration:none;border-left:3px solid transparent;transition:all .16s}
.nav-a.active,.nav-a:hover{color:#fff;background:rgba(255,255,255,.12);border-left-color:var(--accent)}
.nav-lbl{font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,.4);padding:.75rem 1.2rem .25rem}
.sb-foot{padding:.8rem 1rem;border-top:1px solid rgba(255,255,255,.08);margin-top:auto}
.btn-out{display:flex;align-items:center;gap:.5rem;width:100%;padding:.55rem .85rem;
  background:rgba(224,80,80,.1);border:1px solid rgba(224,80,80,.28);border-radius:8px;
  color:#ff8a8a;font-size:.8rem;cursor:pointer;font-family:'DM Sans',sans-serif;text-decoration:none}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;padding:1.75rem 2rem;max-width:calc(100vw - var(--sw))}
.page-header{margin-bottom:1.5rem}
.page-title{font-family:'Playfair Display',serif;font-size:1.45rem;color:var(--text);margin-bottom:.2rem}
.page-sub{font-size:.78rem;color:var(--muted)}

/* ── Summary strip ── */
.sum-strip{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin-bottom:1.5rem}
.sum-card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:1rem 1.1rem;
  position:relative;overflow:hidden}
.sum-card::after{content:'';position:absolute;bottom:0;left:0;right:0;height:3px}
.sum-card:nth-child(1)::after{background:var(--primary)}
.sum-card:nth-child(2)::after{background:var(--blue)}
.sum-card:nth-child(3)::after{background:var(--primary)}
.sum-card:nth-child(4)::after{background:var(--accent-dim)}
.sum-val{font-size:1.85rem;font-weight:700;color:var(--primary);line-height:1;margin-bottom:.25rem;font-family:'Playfair Display',serif}
.sum-val.blue{color:var(--blue)}
.sum-val.orange{color:var(--accent-dim)}
.sum-lbl{font-size:.66rem;color:var(--muted);text-transform:uppercase;letter-spacing:.07em;font-weight:600}

/* ── Two-column layout ── */
.content-grid{display:grid;grid-template-columns:1fr 340px;gap:1.25rem;align-items:start}
@media(max-width:1100px){.content-grid{grid-template-columns:1fr}}

/* ── Calendar card ── */
.cal-card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius-lg);overflow:hidden}
.cal-head{display:flex;align-items:center;justify-content:space-between;padding:14px 18px;border-bottom:1px solid var(--border)}
.cal-head-left{display:flex;align-items:center;gap:8px}
.cal-head-icon{width:30px;height:30px;background:var(--primary-lt);border-radius:8px;display:flex;align-items:center;justify-content:center;font-size:.95rem}
.cal-head h3{font-size:.9rem;font-weight:700;color:var(--text)}
.cal-nav{display:flex;align-items:center;gap:6px}
.cal-nav-btn{background:none;border:1.5px solid var(--border);border-radius:7px;width:28px;height:28px;
  cursor:pointer;font-size:.85rem;color:var(--muted);transition:all .18s;display:flex;align-items:center;justify-content:center;line-height:1}
.cal-nav-btn:hover{border-color:var(--primary);color:var(--primary);background:var(--primary-lt)}
.cal-month{font-size:.82rem;font-weight:700;color:var(--text);min-width:100px;text-align:center}
.cal-body{padding:10px 14px}
.cal-dow{display:grid;grid-template-columns:repeat(7,1fr);margin-bottom:4px}
.cal-dow span{text-align:center;font-size:.6rem;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.05em;padding:3px 0}
.cal-days{display:grid;grid-template-columns:repeat(7,1fr);gap:3px}
.cal-cell{height:36px;border-radius:7px;display:flex;flex-direction:column;align-items:center;justify-content:center;
  font-size:.76rem;font-weight:500;cursor:pointer;position:relative;transition:background .13s,border-color .13s;
  border:1.5px solid transparent;user-select:none}
.cal-cell.empty,.cal-cell.other{cursor:default;color:#d0dbd9}
.cal-cell.other{color:#c8d8d6}
.cal-cell:not(.empty):not(.other):hover{background:var(--primary-lt);border-color:var(--primary-lt)}
.cal-cell.has-punch{background:rgba(10,126,116,.07)}
.cal-cell.today{border-color:var(--primary);font-weight:700;color:var(--primary)}
.cal-cell.selected{background:var(--primary)!important;color:#fff!important;border-color:var(--primary)!important}
.cal-cell.has-punch::after{content:'';position:absolute;bottom:2px;width:3px;height:3px;border-radius:50%;background:var(--primary)}
.cal-cell.selected::after{background:rgba(255,255,255,.7)}

/* ── Day detail panel ── */
.day-detail{display:none;border-top:1px solid var(--border);background:#fafefe}
.day-detail.open{display:block}
.detail-head{padding:12px 18px;display:flex;align-items:center;justify-content:space-between}
.detail-date{font-size:.84rem;font-weight:700;color:var(--text)}
.detail-close{background:none;border:none;cursor:pointer;color:var(--muted);font-size:1.1rem;line-height:1;padding:2px}
.detail-close:hover{color:var(--text)}
.detail-section-lbl{font-size:.64rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;
  color:var(--muted);padding:0 18px 6px;display:block}
.detail-row{display:flex;align-items:center;gap:10px;padding:10px 18px;border-top:1px solid var(--border)}
.d-icon{width:30px;height:30px;border-radius:8px;display:flex;align-items:center;justify-content:center;font-size:.85rem;flex-shrink:0}
.d-icon.punch{background:var(--primary-lt)}
.d-icon.slot{background:rgba(24,95,165,.08)}
.d-label{font-size:.72rem;color:var(--muted);margin-bottom:1px}
.d-val{font-size:.84rem;font-weight:600;color:var(--text)}
.d-right{margin-left:auto;font-size:.8rem;font-weight:700;color:var(--primary);white-space:nowrap}
.detail-empty{padding:14px 18px;font-size:.78rem;color:var(--muted);font-style:italic}
.detail-loading{padding:14px 18px;font-size:.78rem;color:var(--muted)}

/* ── Right column ── */
.right-col{display:flex;flex-direction:column;gap:1.25rem}

/* ── Punch history card ── */
.card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius-lg);overflow:hidden}
.card-head{padding:13px 18px;border-bottom:1px solid var(--border);display:flex;align-items:center;gap:8px}
.card-head-icon{width:28px;height:28px;background:var(--primary-lt);border-radius:7px;display:flex;align-items:center;justify-content:center;font-size:.85rem}
.card-head h3{font-size:.87rem;font-weight:700;color:var(--text)}
table{width:100%;border-collapse:collapse}
th{padding:8px 14px;font-size:.63rem;color:var(--primary);text-transform:uppercase;letter-spacing:.07em;
  text-align:left;background:var(--primary-lt);border-bottom:1px solid var(--border);font-weight:700}
td{padding:.75rem 14px;font-size:.82rem;border-bottom:1px solid var(--border);vertical-align:top;color:var(--text)}
tr:last-child td{border-bottom:none}
tr:hover td{background:#f8fffe}
.break-pill{display:inline-flex;align-items:center;gap:.25rem;background:#fff8e6;border:1px solid #f0d080;
  color:#7a5400;border-radius:20px;padding:.15rem .55rem;font-size:.68rem;font-weight:600;
  margin:.12rem .1rem .12rem 0;white-space:nowrap}
.break-pill.active{background:#fdf0ee;border-color:#e8b4ad;color:#8b2010}
.no-breaks{font-size:.75rem;color:var(--muted)}
.badge-open{background:#fff3cd;border:1px solid #ffd96e;color:#7a5000;
  display:inline-block;padding:.15rem .55rem;border-radius:20px;font-size:.68rem;font-weight:600}
.badge-done{background:#e4f5ec;border:1px solid #9fd4b6;color:#14532d;
  display:inline-block;padding:.15rem .55rem;border-radius:20px;font-size:.68rem;font-weight:600}
.empty-state{text-align:center;padding:2rem;color:var(--muted);font-size:.82rem}

/* ── Slot activity card ── */
.slot-card{background:var(--surface);border:1px solid var(--border);border-radius:var(--radius-lg);overflow:hidden}
.slot-card-head{padding:13px 18px;border-bottom:1px solid var(--border);display:flex;align-items:center;justify-content:space-between}
.slot-card-head-left{display:flex;align-items:center;gap:8px}
.slot-card-head-icon{width:28px;height:28px;background:rgba(24,95,165,.08);border-radius:7px;display:flex;align-items:center;justify-content:center;font-size:.85rem}
.slot-card-head h3{font-size:.87rem;font-weight:700;color:var(--text)}
.slot-date-badge{font-size:.7rem;color:var(--muted);background:var(--bg);border:1px solid var(--border);padding:3px 10px;border-radius:20px}
.slot-row{display:flex;align-items:center;gap:10px;padding:11px 16px;border-bottom:1px solid var(--border)}
.slot-row:last-child{border-bottom:none}
.slot-row.is-blocked{background:rgba(192,57,43,.04)}
.slot-row.is-active{background:rgba(10,126,116,.04)}
.slot-time{font-size:.8rem;font-weight:700;color:var(--text);min-width:100px}
.slot-time small{display:block;font-size:.65rem;font-weight:400;color:var(--muted);margin-top:1px}
.slot-mid{flex:1;display:flex;flex-direction:column;gap:4px}
.del-track{display:flex;align-items:center;gap:6px}
.del-bar{width:52px;height:4px;border-radius:3px;background:#e8eeed;overflow:hidden;flex-shrink:0}
.del-fill{height:100%;border-radius:3px;background:var(--primary);transition:width .4s}
.del-fill.blocked-fill{background:var(--red)}
.del-txt{font-size:.76rem;font-weight:700}
.del-txt.hit{color:var(--primary)}
.del-txt.miss{color:var(--muted)}
.break-note{font-size:.66rem}
.break-note.warn{color:var(--red);font-weight:600}
.break-note.ok{color:var(--muted)}
.slot-right{display:flex;flex-direction:column;align-items:flex-end;gap:4px}
.bonus-paid{font-size:.75rem;font-weight:700;color:var(--primary)}
.bonus-pending{font-size:.72rem;color:var(--accent-dim)}
.bonus-none{font-size:.72rem;color:#ccc}
.slot-loading-msg{padding:16px 18px;font-size:.8rem;color:var(--muted);text-align:center;font-style:italic}

/* Status pills */
.spill{display:inline-block;padding:2px 8px;font-size:.61rem;font-weight:700;border-radius:20px;white-space:nowrap;line-height:1.5}
.spill-active{background:rgba(10,126,116,.1);border:1px solid rgba(10,126,116,.28);color:var(--primary)}
.spill-blocked{background:rgba(192,57,43,.09);border:1px solid rgba(192,57,43,.28);color:var(--red)}
.spill-done{background:#f0f0f0;border:1px solid #ddd;color:#888}
.spill-booked{background:rgba(24,95,165,.07);border:1px solid rgba(24,95,165,.22);color:var(--blue)}

@media(max-width:900px){.sum-strip{grid-template-columns:repeat(2,1fr)}.main{padding:1rem 1.1rem}}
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
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet">💰 Wallet</a>
    <a class="nav-a active" href="<%= request.getContextPath() %>/delivery?action=attendance">🕐 Attendance</a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>
<div class="main">
  <div class="page-header">
    <div class="page-title">🕐 My Attendance</div>
    <div class="page-sub">Track your work sessions, breaks and slot activity</div>
  </div>

  <!-- Summary strip -->
  <div class="sum-strip">
    <div class="sum-card">
      <div class="sum-val"><%= todayHours.setScale(1, java.math.RoundingMode.HALF_UP) %></div>
      <div class="sum-lbl">Today's Hours</div>
    </div>
    <div class="sum-card">
      <div class="sum-val blue"><%= attendance.size() %></div>
      <div class="sum-lbl">Total Sessions</div>
    </div>
    <div class="sum-card">
      <div class="sum-val"><%= totalHours.setScale(1, java.math.RoundingMode.HALF_UP) %></div>
      <div class="sum-lbl">Total Hours</div>
    </div>
    <div class="sum-card">
      <div class="sum-val orange"><%= totalBreaks %></div>
      <div class="sum-lbl">Break Sessions</div>
    </div>
  </div>

  <!-- Two-column grid -->
  <div class="content-grid">

    <!-- LEFT: Calendar + Punch History -->
    <div style="display:flex;flex-direction:column;gap:1.25rem">

      <!-- Calendar -->
      <div class="cal-card">
        <div class="cal-head">
          <div class="cal-head-left">
            <div class="cal-head-icon">📅</div>
            <h3>Attendance Calendar</h3>
          </div>
          <div class="cal-nav">
            <button class="cal-nav-btn" onclick="calPrev()">‹</button>
            <span class="cal-month" id="cal-month">—</span>
            <button class="cal-nav-btn" onclick="calNext()">›</button>
          </div>
        </div>
        <div class="cal-body">
          <div class="cal-dow">
            <span>Sun</span><span>Mon</span><span>Tue</span><span>Wed</span>
            <span>Thu</span><span>Fri</span><span>Sat</span>
          </div>
          <div class="cal-days" id="cal-days"></div>
        </div>
        <!-- Day detail panel -->
        <div class="day-detail" id="day-detail">
          <div class="detail-head">
            <span class="detail-date" id="detail-date">—</span>
            <button class="detail-close" onclick="closeDetail()">×</button>
          </div>
          <span class="detail-section-lbl">Punch record</span>
          <div id="detail-punch"></div>
          <span class="detail-section-lbl" style="margin-top:8px">Slot activity</span>
          <div id="detail-slots"><div class="detail-loading">Loading…</div></div>
        </div>
      </div>

      <!-- Punch History table -->
      <div class="card">
        <div class="card-head">
          <div class="card-head-icon">📋</div>
          <h3>Punch History</h3>
        </div>
        <% if (attendance.isEmpty()) { %>
        <div class="empty-state">No attendance records yet. Go Online from the Dashboard to start tracking.</div>
        <% } else { %>
        <table>
          <thead>
            <tr><th>Date</th><th>In</th><th>Out</th><th>Hours</th><th>Breaks</th><th>Status</th></tr>
          </thead>
          <tbody>
          <%
            for (Map<String, Object> row : attendance) {
              java.sql.Timestamp punchIn  = (java.sql.Timestamp) row.get("punch_in");
              java.sql.Timestamp punchOut = (java.sql.Timestamp) row.get("punch_out");
              java.math.BigDecimal hrs    = (java.math.BigDecimal) row.get("hours_worked");
              java.sql.Date workDate      = (java.sql.Date) row.get("work_date");
              boolean open = punchOut == null;
              String dateKey = workDate != null ? keyFmt.format(workDate) : "";
              java.util.List<Map<String, Object>> dayBreaks =
                breaksByDate.getOrDefault(dateKey, java.util.Collections.emptyList());
          %>
          <tr>
            <td style="font-weight:600;white-space:nowrap"><%= workDate != null ? dtf.format(workDate) : "—" %></td>
            <td style="white-space:nowrap"><%= punchIn  != null ? tf.format(punchIn)  : "—" %></td>
            <td style="white-space:nowrap"><%= punchOut != null ? tf.format(punchOut) : "—" %></td>
            <td style="font-weight:600;color:var(--primary)">
              <%= hrs != null ? hrs.setScale(2, java.math.RoundingMode.HALF_UP) + " hrs" : open ? "In progress" : "—" %>
            </td>
            <td>
              <% if (dayBreaks.isEmpty()) { %>
                <span class="no-breaks">—</span>
              <% } else { for (Map<String, Object> br : dayBreaks) {
                   java.sql.Timestamp bStart = (java.sql.Timestamp) br.get("break_start");
                   Object bEndObj = br.get("break_end");
                   int bMins = (int) br.get("break_minutes");
                   boolean bActive = (bEndObj == null); %>
                <span class="break-pill <%= bActive ? "active" : "" %>">
                  ⏸ <%= bStart != null ? tf.format(bStart) : "?" %>
                  <% if (!bActive && bEndObj instanceof java.sql.Timestamp) { %>→ <%= tf.format((java.sql.Timestamp)bEndObj) %><% } else if (bActive) { %>→ now<% } %>
                  · <%= bMins %>m
                </span>
              <% } } %>
            </td>
            <td>
              <% if (open) { %><span class="badge-open">🟡 Active</span>
              <% } else { %><span class="badge-done">✅ Done</span><% } %>
            </td>
          </tr>
          <% } %>
          </tbody>
        </table>
        <% } %>
      </div>
    </div>

    <!-- RIGHT: Today's Slot Activity -->
    <div class="right-col">
      <div class="slot-card" id="slot-activity-section">
        <div class="slot-card-head">
          <div class="slot-card-head-left">
            <div class="slot-card-head-icon">📦</div>
            <h3>Today's Slots</h3>
          </div>
          <span class="slot-date-badge" id="slot-activity-date">—</span>
        </div>
        <div id="slot-activity-body">
          <div class="slot-loading-msg">Loading…</div>
        </div>
      </div>
    </div>

  </div><!-- /content-grid -->
</div>
<script>
var CTX      = '<%= request.getContextPath() %>';
var todayStr = new Date().toISOString().split('T')[0];

/* punch data from server */
var punchMap = {};
<%
  java.text.SimpleDateFormat isoFmt = new java.text.SimpleDateFormat("yyyy-MM-dd");
  for (Map<String, Object> row : attendance) {
    java.sql.Date wd   = (java.sql.Date) row.get("work_date");
    java.sql.Timestamp pi  = (java.sql.Timestamp) row.get("punch_in");
    java.sql.Timestamp po  = (java.sql.Timestamp) row.get("punch_out");
    java.math.BigDecimal h = (java.math.BigDecimal) row.get("hours_worked");
    if (wd == null) continue;
    String dk = isoFmt.format(wd);
%>
  if (!punchMap['<%= dk %>']) punchMap['<%= dk %>'] = [];
  punchMap['<%= dk %>'].push({
    punchIn:  '<%= pi != null ? tf.format(pi)  : "" %>',
    punchOut: '<%= po != null ? tf.format(po)  : "" %>',
    hours:    '<%= h  != null ? h.setScale(2,java.math.RoundingMode.HALF_UP).toPlainString() : "0.00" %>',
    open:     <%= po == null ? "true" : "false" %>
  });
<% } %>

/* ── Calendar ── */
var calYear, calMonth, selectedDate = null, slotCache = {};

function calInit() {
  var n = new Date();
  calYear = n.getFullYear(); calMonth = n.getMonth();
  renderCal();
}
function calPrev(){ calMonth--; if(calMonth<0){calMonth=11;calYear--;} renderCal(); }
function calNext(){ calMonth++; if(calMonth>11){calMonth=0;calYear++;} renderCal(); }

function renderCal(){
  var months=['January','February','March','April','May','June',
              'July','August','September','October','November','December'];
  document.getElementById('cal-month').textContent = months[calMonth]+' '+calYear;
  var first = new Date(calYear,calMonth,1).getDay();
  var days  = new Date(calYear,calMonth+1,0).getDate();
  var prev  = new Date(calYear,calMonth,0).getDate();
  var html  = '';
  for(var i=0;i<first;i++){
    html += '<div class="cal-cell other">'+(prev-first+1+i)+'</div>';
  }
  for(var d=1;d<=days;d++){
    var mm  = String(calMonth+1).padStart(2,'0');
    var dd  = String(d).padStart(2,'0');
    var ds  = calYear+'-'+mm+'-'+dd;
    var cls = 'cal-cell';
    if(punchMap[ds])     cls += ' has-punch';
    if(ds===todayStr)    cls += ' today';
    if(ds===selectedDate) cls += ' selected';
    html += '<div class="'+cls+'" onclick="selectDate(\''+ds+'\')" title="'+ds+'">'+d+'</div>';
  }
  var rem = (7-(( first+days)%7))%7;
  for(var i=1;i<=rem;i++) html += '<div class="cal-cell other">'+i+'</div>';
  document.getElementById('cal-days').innerHTML = html;
}

function selectDate(ds){
  selectedDate = ds; renderCal(); openDetail(ds);
}
function closeDetail(){
  selectedDate = null; renderCal();
  document.getElementById('day-detail').classList.remove('open');
}

function openDetail(ds){
  var panel = document.getElementById('day-detail');
  panel.classList.add('open');
  var d = new Date(ds+'T00:00:00');
  document.getElementById('detail-date').textContent =
    d.toLocaleDateString('en-IN',{weekday:'long',day:'numeric',month:'long',year:'numeric'});

  /* punch rows */
  var punches = punchMap[ds] || [];
  var ph = '';
  if(!punches.length){
    ph = '<div class="detail-empty">No punch record for this day.</div>';
  } else {
    punches.forEach(function(p){
      var outStr = p.punchOut || (p.open ? '<span style="color:var(--primary)">Active</span>' : '—');
      ph += '<div class="detail-row">'
          + '<div class="d-icon punch">🕐</div>'
          + '<div style="flex:1"><div class="d-label">Punch in → out</div>'
          + '<div class="d-val">'+(p.punchIn||'—')+' → '+outStr+'</div></div>'
          + '<div class="d-right">'+p.hours+' hrs</div>'
          + '</div>';
    });
  }
  document.getElementById('detail-punch').innerHTML = ph;
  document.getElementById('detail-slots').innerHTML = '<div class="detail-loading">Loading…</div>';
  fetchSlotDetail(ds);
}

function fetchSlotDetail(ds){
  var url = ds===todayStr
    ? CTX+'/delivery?action=slotSummary'
    : CTX+'/delivery?action=slotHistory&date='+ds;

  if(slotCache[ds]){ renderDetailSlots(slotCache[ds]); return; }
  fetch(url).then(function(r){return r.json();})
    .then(function(data){
      slotCache[ds] = data.slots||[];
      renderDetailSlots(slotCache[ds]);
    }).catch(function(){ renderDetailSlots([]); });
}

function renderDetailSlots(slots){
  var el = document.getElementById('detail-slots');
  if(!el) return;
  if(!slots||!slots.length){ el.innerHTML='<div class="detail-empty">No slot bookings.</div>'; return; }
  var html='';
  slots.forEach(function(s){
    var isB = s.status==='BLOCKED';
    var d   = s.deliveriesDone||0;
    var pct = Math.min((d/5)*100,100);
    var pill = isB
      ? '<span class="spill spill-blocked">🚫 Blocked</span>'
      : s.status==='ACTIVE'     ? '<span class="spill spill-active">● Active</span>'
      : s.status==='COMPLETED'  ? '<span class="spill spill-done">✓ Done</span>'
      : '<span class="spill spill-booked">📋 Booked</span>';
    var bm = s.breakMinutes||0;
    var brk = bm>0 ? ' · <span style="font-size:.68rem;color:'+(bm>10?'var(--red)':'var(--muted)')+'">⏸'+bm+'m'+(bm>10?' ⚠':'')+'</span>' : '';
    var bon = s.bonusPaid
      ? '<span style="color:var(--primary);font-size:.75rem;font-weight:700">+₹50 ✓</span>'
      : (d>=5&&!isB ? '<span style="color:var(--accent-dim);font-size:.72rem">₹50 pending</span>' : '');
    html += '<div class="detail-row">'
          + '<div class="d-icon slot">📦</div>'
          + '<div style="flex:1"><div class="d-label">'+esc(s.label)+' '+pill+'</div>'
          + '<div style="display:flex;align-items:center;gap:6px;margin-top:3px">'
          + '<div style="width:44px;height:4px;border-radius:3px;background:#e8eeed;overflow:hidden">'
          + '<div style="width:'+pct+'%;height:100%;border-radius:3px;background:'+(isB?'var(--red)':'var(--primary)')+'"></div></div>'
          + '<span style="font-size:.74rem;font-weight:700;color:'+(d>=5?'var(--primary)':'var(--muted)')+'">'+d+'/5</span>'
          + brk+'</div></div>'
          + '<div>'+bon+'</div>'
          + '</div>';
  });
  el.innerHTML = html;
}

/* ── Right column: today's slot activity ── */
function loadSlotActivity(){
  document.getElementById('slot-activity-date').textContent =
    new Date().toLocaleDateString('en-IN',{weekday:'short',day:'numeric',month:'short'});

  fetch(CTX+'/delivery?action=slotSummary')
    .then(function(r){return r.json();})
    .then(function(data){
      var body = document.getElementById('slot-activity-body');
      if(!data.success||!data.slots||!data.slots.length){
        body.innerHTML='<div class="slot-loading-msg">No slot bookings for today.</div>';
        return;
      }
      var html='';
      data.slots.forEach(function(s){
        var isB = s.status==='BLOCKED';
        var isA = s.status==='ACTIVE';
        var d   = s.deliveriesDone||0;
        var pct = Math.min((d/5)*100,100);
        var pill = isB  ? '<span class="spill spill-blocked">🚫 Blocked</span>'
                 : isA  ? '<span class="spill spill-active">● Active</span>'
                 : s.status==='COMPLETED' ? '<span class="spill spill-done">✓ Done</span>'
                 : '<span class="spill spill-booked">📋 Booked</span>';
        var bm = s.breakMinutes||0;
        var brk = bm>0
          ? '<span class="break-note'+(bm>10?' warn':' ok')+'">⏸ '+bm+'min'+(bm>10?' ⚠':'')+'</span>'
          : '';
        var bon = s.bonusPaid
          ? '<span class="bonus-paid">+₹50 ✓</span>'
          : (d>=5&&!isB ? '<span class="bonus-pending">₹50 pending</span>' : '<span class="bonus-none">—</span>');

        html += '<div class="slot-row'+(isB?' is-blocked':isA?' is-active':'')+'">'
              + '<div class="slot-time">'+esc(s.label)
              + '<small>'+s.startTime.substring(0,5)+' – '+s.endTime.substring(0,5)+'</small></div>'
              + '<div class="slot-mid">'
              + '  <div>'+pill+'</div>'
              + '  <div class="del-track">'
              + '    <div class="del-bar"><div class="del-fill'+(isB?' blocked-fill':'')+'" style="width:'+pct+'%"></div></div>'
              + '    <span class="del-txt '+(d>=5?'hit':'miss')+'">'+d+'/5</span>'
              + '    '+(brk||'')
              + '  </div>'
              + '</div>'
              + '<div class="slot-right">'+bon+'</div>'
              + '</div>';
      });
      body.innerHTML = html;
    })
    .catch(function(){ document.getElementById('slot-activity-body').innerHTML='<div class="slot-loading-msg">Could not load slots.</div>'; });
}

function esc(s){ return s?s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;'):''; }

calInit();
loadSlotActivity();
</script>
</body>
</html>
