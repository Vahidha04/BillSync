<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, com.sibs.dao.DBConnection" %>
<%
    Integer staffId   = (Integer) session.getAttribute("deliveryStaffId");
    String  staffName = (String)  session.getAttribute("deliveryStaffName");
    if (staffId == null) {
        response.sendRedirect(request.getContextPath() + "/delivery?action=login");
        return;
    }

    String submitted = request.getParameter("submitted");
    String submitErr = request.getParameter("submitErr");

    // ── Handle POST submission ──
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String billIdStr  = request.getParameter("orderId");      // field name kept as orderId for compatibility
        String reason     = request.getParameter("reason");
        String customNote = request.getParameter("customNote");

        if (reason == null || reason.trim().isEmpty()) {
        	response.sendRedirect(request.getContextPath() + "/deliveryHelpdesk.jsp?submitErr=Please+select+or+enter+a+reason.");
            return;
        }
        if ("others".equals(reason) && (customNote == null || customNote.trim().isEmpty())) {
        	response.sendRedirect(request.getContextPath() + "/deliveryHelpdesk.jsp?submitErr=Please+describe+your+issue.");
            return;
        }

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "INSERT INTO helpdesk_tickets (staff_id, order_id, reason, custom_note, status, created_at) " +
                 "VALUES (?, ?, ?, ?, 'OPEN', NOW())")) {
            ps.setInt(1, staffId);
            if (billIdStr != null && !billIdStr.trim().isEmpty()) {
                ps.setInt(2, Integer.parseInt(billIdStr.trim()));
            } else {
                ps.setNull(2, Types.INTEGER);
            }
            ps.setString(3, reason);
            ps.setString(4, customNote != null ? customNote.trim() : "");
            ps.executeUpdate();
            response.sendRedirect(request.getContextPath() + "/deliveryHelpdesk.jsp?submitted=1");
            return;
        } catch (Exception e) {
            e.printStackTrace();
            response.sendRedirect(request.getContextPath() + "/deliveryHelpdesk.jsp?submitErr=Something+went+wrong.+Please+try+again.");
            return;
        }
    }

    // ── Load this delivery staff's tickets ──
    java.util.List<java.util.Map<String,String>> tickets = new java.util.ArrayList<>();
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT t.id, t.order_id, t.reason, t.custom_note, t.status, t.admin_reply, " +
             "DATE_FORMAT(t.created_at,'%d %b %Y, %h:%i %p') AS created_fmt, " +
             "DATE_FORMAT(t.replied_at,'%d %b %Y, %h:%i %p') AS replied_fmt " +
             "FROM helpdesk_tickets t WHERE t.staff_id = ? ORDER BY t.created_at DESC")) {
        ps.setInt(1, staffId);
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String,String> row = new java.util.LinkedHashMap<>();
            row.put("id",          rs.getString("id"));
            row.put("order_id",    rs.getString("order_id"));
            row.put("reason",      rs.getString("reason"));
            row.put("custom_note", rs.getString("custom_note"));
            row.put("status",      rs.getString("status"));
            row.put("admin_reply", rs.getString("admin_reply"));
            row.put("created_fmt", rs.getString("created_fmt"));
            row.put("replied_fmt", rs.getString("replied_fmt"));
            tickets.add(row);
        }
    } catch (Exception e) { e.printStackTrace(); }

    String firstLetter = (staffName != null && !staffName.isEmpty()) ? staffName.substring(0,1).toUpperCase() : "D";
    String firstName   = (staffName != null) ? staffName.split(" ")[0] : "Partner";
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Help Desk</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:ital,wght@0,400;0,500;0,600;0,700;1,400&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#fff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* ── Sidebar ── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100;box-shadow:2px 0 16px rgba(10,126,116,.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#fff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,.25);border:2px solid rgba(240,192,64,.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s}
.nav-a:hover{color:#fff;background:rgba(255,255,255,.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,.1)}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,.12);border:1px solid rgba(224,80,80,.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,.22)}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.content{padding:1.75rem;flex:1;max-width:860px}

/* ── Page header ── */
.page-header{margin-bottom:1.6rem}
.page-header h1{font-family:'Playfair Display',serif;font-size:1.75rem;color:var(--text);margin-bottom:.3rem}
.page-header p{color:var(--muted);font-size:.88rem}

/* ── Alerts ── */
.alert{padding:.85rem 1.1rem;border-radius:10px;font-size:.88rem;margin-bottom:1.2rem}
.alert-success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.alert-danger{background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}

/* ── Form card ── */
.form-card{background:var(--surface);border:1.5px solid var(--border);border-radius:16px;
  padding:1.6rem;margin-bottom:2rem;box-shadow:0 2px 12px rgba(10,126,116,.06)}
.form-card h2{font-family:'Playfair Display',serif;font-size:1.1rem;color:var(--text);
  margin-bottom:1.2rem;display:flex;align-items:center;gap:.5rem}

.field{margin-bottom:1.1rem}
.field label{display:block;font-size:.82rem;font-weight:600;color:var(--text);margin-bottom:.4rem}
.field input[type=text],.field textarea{
  width:100%;padding:.7rem .9rem;border:1.5px solid var(--border);border-radius:9px;
  font-size:.9rem;font-family:'DM Sans',sans-serif;color:var(--text);
  background:#fafcfb;outline:none;transition:border-color .2s}
.field input[type=number]:focus,.field textarea:focus{border-color:var(--primary)}
.field .hint{font-size:.75rem;color:var(--muted);margin-top:.3rem}

/* ── Reason chips ── */
.reasons-label{font-size:.82rem;font-weight:600;color:var(--text);margin-bottom:.65rem}
.reasons-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:.55rem;margin-bottom:1.1rem}
.reason-chip input[type=radio]{display:none}
.reason-chip label{
  display:flex;align-items:center;gap:.6rem;padding:.7rem .9rem;
  border:1.5px solid var(--border);border-radius:10px;cursor:pointer;
  font-size:.85rem;font-weight:500;color:var(--text);background:#fafcfb;
  transition:all .18s;user-select:none}
.reason-chip label:hover{border-color:var(--primary);background:var(--primary-lt)}
.reason-chip input[type=radio]:checked + label{
  border-color:var(--primary);background:var(--primary-lt);color:var(--primary);font-weight:700}
.chip-icon{font-size:1.05rem;flex-shrink:0}
.reason-chip.others-chip label{border-style:dashed;color:var(--muted)}
.reason-chip.others-chip input[type=radio]:checked + label{
  border-color:var(--orange);background:#fff8ee;color:var(--orange)}

/* ── Others textarea ── */
.custom-note-wrap{overflow:hidden;transition:max-height .3s ease,opacity .3s ease;max-height:0;opacity:0}
.custom-note-wrap.visible{max-height:160px;opacity:1}

.btn-submit{display:inline-flex;align-items:center;gap:.5rem;padding:.75rem 1.6rem;
  background:var(--primary);color:#fff;border:none;border-radius:10px;
  font-size:.92rem;font-weight:700;cursor:pointer;font-family:'DM Sans',sans-serif;
  transition:background .2s,transform .15s}
.btn-submit:hover{background:var(--primary-dk);transform:translateY(-1px)}
.btn-submit:active{transform:translateY(0)}

/* ── Section heading ── */
.section-title{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--text);
  margin-bottom:1rem;display:flex;align-items:center;gap:.55rem}
.section-title::after{content:'';flex:1;height:1px;background:var(--border)}

/* ── Ticket cards ── */
.ticket-list{display:flex;flex-direction:column;gap:.85rem}
.ticket-card{background:var(--surface);border:1.5px solid var(--border);border-radius:13px;
  padding:1.2rem;box-shadow:0 1px 6px rgba(10,126,116,.05)}
.ticket-card.status-open{border-left:4px solid var(--orange)}
.ticket-card.status-approved{border-left:4px solid var(--green)}
.ticket-card.status-rejected{border-left:4px solid var(--red)}
.tc-top{display:flex;justify-content:space-between;align-items:flex-start;gap:1rem;flex-wrap:wrap;margin-bottom:.7rem}
.tc-id{font-size:.75rem;font-weight:700;color:var(--muted);font-family:'Playfair Display',serif}
.tc-order{font-size:.75rem;background:var(--primary-lt);color:var(--primary);
  padding:.18rem .65rem;border-radius:20px;font-weight:600}
.status-badge{padding:.22rem .75rem;border-radius:20px;font-size:.72rem;font-weight:700;white-space:nowrap}
.sb-open{background:#fff8e0;color:#7a5c00}
.sb-approved{background:#e6f5ec;color:#155a30}
.sb-rejected{background:#fdf0ee;color:#8b2010}
.tc-reason{font-size:.9rem;font-weight:600;color:var(--text);margin-bottom:.3rem}
.tc-note{font-size:.82rem;color:var(--muted);font-style:italic;margin-bottom:.5rem}
.tc-date{font-size:.74rem;color:var(--muted)}
.tc-reply{margin-top:.85rem;padding:.8rem 1rem;background:#f0faf5;border:1px solid #a8d5b8;
  border-radius:9px;font-size:.85rem;color:#155a30}
.tc-reply strong{display:block;font-size:.73rem;text-transform:uppercase;letter-spacing:.05em;margin-bottom:.3rem;color:#27a96c}

.empty-state{text-align:center;padding:2.5rem 1rem;color:var(--muted);
  background:var(--surface);border:1px dashed var(--border);border-radius:13px}
.empty-state .es-icon{font-size:2.5rem;margin-bottom:.65rem}

/* ── Pending badge in nav ── */
.nav-badge{margin-left:auto;background:var(--accent);color:#1a2e2c;font-size:.65rem;
  font-weight:800;padding:.1rem .5rem;border-radius:20px;min-width:20px;text-align:center}

@media(max-width:700px){.reasons-grid{grid-template-columns:1fr 1fr}}
@media(max-width:460px){.reasons-grid{grid-template-columns:1fr}}
</style>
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
      <div class="sb-uname"><%= staffName %></div>
      <div class="sb-role">🟢 Delivery Staff</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Navigation</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery"><span class="ni">📊</span>Dashboard</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=wallet"><span class="ni">💰</span>Wallet</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/delivery?action=attendance"><span class="ni">🕐</span>Attendance</a>
    <a class="nav-a" href="deliverySlot.jsp"><span class="ni">📅</span>My Slots</a>
    <a class="nav-a active" href="deliveryHelpdesk.jsp"><span class="ni">🎧</span>Help Desk</a>
    <a class="nav-a" href="deliveryProfile.jsp"><span class="ni">👤</span>My Profile</a>
  </nav>
  <div class="sb-foot">
    <form method="post" action="<%= request.getContextPath() %>/delivery" style="margin:0">
      <input type="hidden" name="action" value="logout">
      <button type="submit" class="btn-out">🚪 Sign Out</button>
    </form>
  </div>
</aside>

<!-- MAIN -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Help Desk</div>
    <div class="tb-right">
      <div id="clk" class="tb-clock"></div>
    </div>
  </div>

  <div class="content">
    <div class="page-header">
      <h1>🎧 Help Desk</h1>
      <p>Raise an issue with a delivery or bill. Your supervisor will review and respond shortly.</p>
    </div>

    <% if ("1".equals(submitted)) { %>
    <div class="alert alert-success">✅ Your ticket has been submitted! Your supervisor will review it and respond soon.</div>
    <% } %>
    <% if (submitErr != null && !submitErr.isEmpty()) { %>
    <div class="alert alert-danger">⚠ <%= submitErr %></div>
    <% } %>

    <!-- Submission Form -->
    <div class="form-card">
      <h2>📝 Raise a New Ticket</h2>
   <form method="post" action="<%= request.getContextPath() %>/deliveryHelpdesk.jsp" onsubmit="return validateForm()">

        <!-- Bill ID (mapped to order_id column) -->
        <div class="field">
          <label for="orderId">Bill ID <span style="color:var(--muted);font-weight:400">(optional — if this is about a specific bill)</span></label>
          <input type="text" id="orderId" name="orderId" placeholder="e.g. 1023"
       inputmode="numeric" pattern="[0-9]*"
       oninput="this.value=this.value.replace(/[^0-9]/g,'')">
          <div class="hint">Leave blank if your issue is not bill-specific.</div>
        </div>

        <!-- Reason chips -->
        <div class="reasons-label">Select a Reason *</div>
        <div class="reasons-grid">
          <div class="reason-chip">
            <input type="radio" name="reason" id="r1" value="Customer not picking up call">
            <label for="r1"><span class="chip-icon">📵</span>Customer not picking up call</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r2" value="Location too far">
            <label for="r2"><span class="chip-icon">📍</span>Location too far</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r3" value="Wrong location / address">
            <label for="r3"><span class="chip-icon">🗺️</span>Wrong location / address</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r4" value="Customer refused delivery">
            <label for="r4"><span class="chip-icon">🚫</span>Customer refused delivery</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r5" value="Damaged item / package">
            <label for="r5"><span class="chip-icon">📦</span>Damaged item / package</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r6" value="COD amount mismatch">
            <label for="r6"><span class="chip-icon">💵</span>COD amount mismatch</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r7" value="Unable to access building / gate">
            <label for="r7"><span class="chip-icon">🔒</span>Unable to access building / gate</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r8" value="Vehicle breakdown">
            <label for="r8"><span class="chip-icon">🛵</span>Vehicle breakdown</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r9" value="Wallet / payment issue">
            <label for="r9"><span class="chip-icon">💳</span>Wallet / payment issue</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r10" value="OTP not received">
            <label for="r10"><span class="chip-icon">🔑</span>OTP not received</label>
          </div>
          <div class="reason-chip">
            <input type="radio" name="reason" id="r11" value="App / technical issue">
            <label for="r11"><span class="chip-icon">📱</span>App / technical issue</label>
          </div>
          <div class="reason-chip others-chip">
            <input type="radio" name="reason" id="rOther" value="others">
            <label for="rOther"><span class="chip-icon">✏️</span>Others (describe below)</label>
          </div>
        </div>

        <!-- Always-visible additional note -->
        <div class="field" id="additionalNoteField">
          <label for="additionalNote">Additional Details <span style="color:var(--muted);font-weight:400">(optional)</span></label>
          <textarea id="additionalNote" name="customNote" rows="2"
            placeholder="Any extra info you'd like to share…" style="resize:vertical"></textarea>
        </div>

        <!-- Others-specific required note -->
        <div class="custom-note-wrap" id="otherWrap">
          <div class="field" style="margin-bottom:0">
            <label for="customNoteOther">Describe your issue *</label>
            <textarea id="customNoteOther" rows="3"
              placeholder="Please describe the issue in detail…"
              style="resize:vertical"></textarea>
          </div>
        </div>

        <div id="formErr" style="color:var(--red);font-size:.82rem;margin-bottom:.8rem;display:none"></div>
        <button type="submit" class="btn-submit">🎫 Submit Ticket</button>
      </form>
    </div>

    <!-- My Tickets -->
    <div class="section-title">🎫 My Tickets</div>

    <% if (tickets.isEmpty()) { %>
    <div class="empty-state">
      <div class="es-icon">🎧</div>
      <p>No tickets yet. Raise one above if you need help!</p>
    </div>
    <% } else { %>
    <div class="ticket-list">
      <% for (java.util.Map<String,String> t : tickets) {
        String status      = t.get("status") != null ? t.get("status") : "OPEN";
        String statusLower = status.toLowerCase();
        String badgeClass  = "APPROVED".equals(status) ? "sb-approved"
                           : "REJECTED".equals(status) ? "sb-rejected" : "sb-open";
        String statusIcon  = "APPROVED".equals(status) ? "✅" : "REJECTED".equals(status) ? "❌" : "⏳";
        String reasonText  = t.get("reason");
        if ("others".equals(reasonText)) reasonText = "Others";
        String note        = t.get("custom_note");
        String ordId       = t.get("order_id");
        String reply       = t.get("admin_reply");
      %>
      <div class="ticket-card status-<%= statusLower %>">
        <div class="tc-top">
          <div style="display:flex;align-items:center;gap:.6rem;flex-wrap:wrap">
            <span class="tc-id">#TKT-<%= String.format("%04d", Integer.parseInt(t.get("id"))) %></span>
            <% if (ordId != null && !ordId.isEmpty()) { %>
            <span class="tc-order">Bill #<%= ordId %></span>
            <% } %>
          </div>
          <span class="status-badge <%= badgeClass %>"><%= statusIcon %> <%= status %></span>
        </div>
        <div class="tc-reason"><%= reasonText != null ? reasonText : "—" %></div>
        <% if (note != null && !note.trim().isEmpty()) { %>
        <div class="tc-note">"<%= note %>"</div>
        <% } %>
        <div class="tc-date">🕐 Raised: <%= t.get("created_fmt") != null ? t.get("created_fmt") : "—" %></div>
        <% if (reply != null && !reply.trim().isEmpty()) { %>
        <div class="tc-reply">
          <strong>💬 Supervisor Reply — <%= t.get("replied_fmt") != null ? t.get("replied_fmt") : "" %></strong>
          <%= reply %>
        </div>
        <% } %>
      </div>
      <% } %>
    </div>
    <% } %>

  </div>
</div>

<script>
function updateClock(){
  var n=new Date();
  document.getElementById('clk').textContent=
    n.toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'})+' · '+
    n.toLocaleDateString('en-IN',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock,1000);

document.querySelectorAll('input[name="reason"]').forEach(function(r){
  r.addEventListener('change', function(){
    var isOther = (this.value === 'others');
    var wrap    = document.getElementById('otherWrap');
    var addFld  = document.getElementById('additionalNoteField');
    if (isOther) {
      wrap.classList.add('visible');
      addFld.style.display = 'none';
    } else {
      wrap.classList.remove('visible');
      addFld.style.display = 'block';
    }
  });
});

function validateForm() {
  var selected = document.querySelector('input[name="reason"]:checked');
  var errDiv   = document.getElementById('formErr');
  if (!selected) {
    errDiv.textContent = '⚠ Please select a reason before submitting.';
    errDiv.style.display = 'block';
    return false;
  }
  if (selected.value === 'others') {
    var note = document.getElementById('customNoteOther').value.trim();
    if (!note) {
      errDiv.textContent = '⚠ Please describe your issue in the text box.';
      errDiv.style.display = 'block';
      return false;
    }
    // Copy "others" note into the actual customNote field
    document.getElementById('additionalNote').value = note;
  }
  errDiv.style.display = 'none';
  return true;
}
</script>
</body>
</html>
