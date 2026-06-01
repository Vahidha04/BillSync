<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, com.sibs.dao.DBConnection" %>
<%
    Integer customerId = (Integer) session.getAttribute("customerId");
    String  fullName   = (String)  session.getAttribute("fullName");
    if (customerId == null) {
        response.sendRedirect(request.getContextPath() + "/login.jsp");
        return;
    }

    /* ── Handle POST: submit new ticket ── */
if ("POST".equalsIgnoreCase(request.getMethod())) {
        String orderIdStr = request.getParameter("orderId");
        String reason     = request.getParameter("reason");
        String customNote = request.getParameter("customNote");

        if (customerId == null) {
            response.setContentType("application/json");
            response.setStatus(401);
            response.getWriter().print("{\"success\":false,\"error\":\"SESSION_EXPIRED\"}");
            return;
        }

        if (reason != null && !reason.trim().isEmpty()) {
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(
                     "INSERT INTO helpdesk_tickets " +
                     "(customer_id, customer_id_fk, order_id, reason, custom_note, ticket_source, submitted_by, status, created_at) " +
                     "VALUES (?, ?, ?, ?, ?, 'CUSTOMER', 'customer', 'OPEN', NOW())")) {
                ps.setInt(1, customerId);
                ps.setInt(2, customerId);
                if (orderIdStr != null && !orderIdStr.trim().isEmpty()) {
                    try { ps.setInt(3, Integer.parseInt(orderIdStr.trim())); }
                    catch (NumberFormatException ex) { ps.setNull(3, Types.INTEGER); }
                } else {
                    ps.setNull(3, Types.INTEGER);
                }
                ps.setString(4, reason.trim());
                ps.setString(5, customNote != null ? customNote.trim() : "");
                ps.executeUpdate();
            } catch (Exception e) {
                e.printStackTrace();
                response.setContentType("application/json");
                response.getWriter().print("{\"success\":false,\"error\":\"" + e.getMessage() + "\"}");
                return;
            }
        }

        String xr = request.getHeader("X-Requested-With");
        if ("fetch".equals(xr)) {
            response.setContentType("application/json");
            response.getWriter().print("{\"success\":true}");
        } else {
            response.sendRedirect(request.getContextPath() + "/customerHelpdesk.jsp?submitted=1");
        }
        return;
    }

    /* ── Load 5 most recent orders ── */
    java.util.List<java.util.Map<String,String>> orders = new java.util.ArrayList<>();
    try (Connection conn = DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT b.bill_id AS id, b.order_status, b.total_amount, b.bill_date AS created_at " +
             "FROM bills b WHERE b.customer_id=? ORDER BY b.bill_date DESC LIMIT 5")) {
        ps.setInt(1, customerId);
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String,String> r = new java.util.LinkedHashMap<>();
            r.put("id",     rs.getString("id"));
            r.put("status", rs.getString("order_status"));
            r.put("amount", rs.getString("total_amount"));
            r.put("date",   rs.getString("created_at") != null
                ? rs.getString("created_at").substring(0, Math.min(10, rs.getString("created_at").length())) : "");
            orders.add(r);
        }
    } catch (Exception e) { e.printStackTrace(); }

    /* ── Load existing tickets ── */
  java.util.List<java.util.Map<String,String>> tickets = new java.util.ArrayList<>();
try (Connection conn = DBConnection.getConnection();
     PreparedStatement ps = conn.prepareStatement(
         "SELECT t.id, t.order_id, t.reason, t.custom_note, t.status, t.admin_reply, " +
         "DATE_FORMAT(t.created_at,'%d %b %Y, %h:%i %p') AS created_fmt, " +
         "DATE_FORMAT(t.replied_at,'%d %b %Y, %h:%i %p') AS replied_fmt " +
         "FROM helpdesk_tickets t " +
         "WHERE (t.customer_id = ? OR t.customer_id_fk = ?) AND t.ticket_source = 'CUSTOMER' " +
         "ORDER BY t.created_at DESC")) {
    ps.setInt(1, customerId);
    ResultSet rs = ps.executeQuery();
    while (rs.next()) {
        java.util.Map<String,String> r = new java.util.LinkedHashMap<>();
        r.put("id",          rs.getString("id"));
        r.put("order_id",    rs.getString("order_id"));
        r.put("reason",      rs.getString("reason"));
        r.put("custom_note", rs.getString("custom_note"));
        r.put("status",      rs.getString("status"));
        r.put("admin_reply", rs.getString("admin_reply"));
        r.put("created_fmt", rs.getString("created_fmt"));
        r.put("replied_fmt", rs.getString("replied_fmt"));
        tickets.add(r);
    }
} catch (Exception e) { e.printStackTrace(); }

    String firstLetter = (fullName != null && !fullName.isEmpty())
        ? fullName.substring(0,1).toUpperCase() : "C";
    String firstName = (fullName != null && fullName.trim().length() > 0)
        ? fullName.trim().split("\\s+")[0] : "there";
    String ctx = request.getContextPath();
    String submitted = request.getParameter("submitted");
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Help Desk</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:wght@400;500;600;700&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#fff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* SIDEBAR */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);display:flex;flex-direction:column;
  position:fixed;top:0;left:0;bottom:0;z-index:100;box-shadow:2px 0 16px rgba(10,126,116,.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:1.4rem;font-weight:600;color:#fff}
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
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none}
.btn-out:hover{background:rgba(224,80,80,.22)}

/* MAIN */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.content{padding:1.75rem;flex:1;display:grid;grid-template-columns:1fr 380px;gap:1.5rem}

/* CHAT BOX */
.chat-wrap{display:flex;flex-direction:column}
.chat-card{background:var(--surface);border:1.5px solid var(--border);border-radius:16px;
  overflow:hidden;display:flex;flex-direction:column;min-height:600px}
.chat-hd{background:var(--primary);padding:1rem 1.2rem;display:flex;align-items:center;gap:.75rem}
.chat-hd-avatar{width:40px;height:40px;border-radius:50%;background:rgba(240,192,64,.3);
  border:2px solid rgba(240,192,64,.6);display:flex;align-items:center;justify-content:center;font-size:1.2rem;flex-shrink:0}
.chat-hd-info{flex:1}
.chat-hd-name{font-weight:700;color:#fff;font-size:.92rem}
.chat-hd-status{font-size:.72rem;color:rgba(255,255,255,.7)}
.chat-body{flex:1;overflow-y:auto;padding:1.2rem;display:flex;flex-direction:column;gap:.85rem;
  background:#f8fffe;scroll-behavior:smooth;min-height:400px}
.chat-msg{display:flex;gap:.6rem;max-width:92%;animation:fadeUp .25s ease}
@keyframes fadeUp{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:translateY(0)}}
.chat-msg.bot{align-self:flex-start}
.chat-msg.user{align-self:flex-end;flex-direction:row-reverse}
.chat-bubble{padding:.75rem 1rem;border-radius:16px;font-size:.86rem;line-height:1.55}
.chat-msg.bot .chat-bubble{background:var(--surface);border:1px solid var(--border);color:var(--text);
  border-radius:4px 16px 16px 16px}
.chat-msg.user .chat-bubble{background:var(--primary);color:#fff;border-radius:16px 4px 16px 16px}
.chat-avatar-sm{width:32px;height:32px;border-radius:50%;flex-shrink:0;display:flex;
  align-items:center;justify-content:center;font-size:.8rem;font-weight:700}
.bot-av{background:var(--primary-lt);color:var(--primary)}
.user-av{background:var(--primary);color:#fff}
.chat-hint{font-size:.7rem;color:var(--muted);text-align:center;padding:.35rem;
  background:#f0faf5;border-radius:20px;margin:.15rem 0}

/* OPTION CHIPS */
.chat-options{display:flex;flex-wrap:wrap;gap:.5rem;margin-top:.4rem}
.chat-chip{padding:.45rem .95rem;border-radius:20px;border:1.5px solid var(--primary);
  background:#fff;color:var(--primary);font-size:.82rem;font-weight:600;cursor:pointer;
  transition:all .18s;font-family:'DM Sans',sans-serif}
.chat-chip:hover,.chat-chip.selected{background:var(--primary);color:#fff}
.chat-chip.order-chip{border-color:var(--border);color:var(--text)}
.chat-chip.order-chip:hover,.chat-chip.order-chip.selected{border-color:var(--primary);color:var(--primary);background:#fff}

/* TYPING INDICATOR */
.typing-indicator{display:flex;gap:4px;padding:.6rem .9rem;background:var(--surface);
  border:1px solid var(--border);border-radius:4px 16px 16px 16px;width:fit-content}
.typing-dot{width:7px;height:7px;border-radius:50%;background:var(--muted);animation:typingBounce 1.2s infinite}
.typing-dot:nth-child(2){animation-delay:.2s}
.typing-dot:nth-child(3){animation-delay:.4s}
@keyframes typingBounce{0%,60%,100%{transform:translateY(0)}30%{transform:translateY(-5px)}}

/* TEXTAREA INPUT */
.chat-input-area{padding:.85rem 1rem;border-top:1px solid var(--border);background:var(--surface)}
.chat-input-row{display:flex;gap:.5rem;align-items:flex-end}
.chat-textarea{flex:1;padding:.6rem .85rem;border:1.5px solid var(--border);border-radius:12px;
  font-size:.86rem;font-family:'DM Sans',sans-serif;resize:none;outline:none;
  transition:border-color .2s;max-height:120px;min-height:42px;line-height:1.4}
.chat-textarea:focus{border-color:var(--primary)}
.chat-send-btn{padding:.55rem 1.1rem;background:var(--primary);color:#fff;border:none;border-radius:10px;
  font-family:'DM Sans',sans-serif;font-weight:700;font-size:.84rem;cursor:pointer;
  transition:background .2s;white-space:nowrap;height:42px}
.chat-send-btn:hover{background:var(--primary-dk)}
.chat-send-btn:disabled{opacity:.5;cursor:not-allowed}

/* SUCCESS STATE */
.success-bubble{background:linear-gradient(135deg,#e8f5f3,#d4edda);border:1.5px solid #a8d5b8;
  border-radius:12px;padding:1.1rem;text-align:center;margin:.5rem 0}
.success-bubble .si{font-size:1.8rem;margin-bottom:.4rem}
.success-bubble h3{font-size:.9rem;font-weight:700;color:#155a30;margin-bottom:.2rem}
.success-bubble p{font-size:.78rem;color:#27a96c}

/* TICKETS PANEL */
.tickets-panel{display:flex;flex-direction:column;gap:1rem}
.panel-title{font-family:'Playfair Display',serif;font-size:1rem;color:var(--text);
  margin-bottom:.5rem;display:flex;align-items:center;gap:.5rem}
.panel-title::after{content:'';flex:1;height:1px;background:var(--border)}
.tc{background:var(--surface);border:1.5px solid var(--border);border-radius:12px;padding:1rem;position:relative}
.tc.open{border-left:4px solid var(--orange)}
.tc.approved{border-left:4px solid var(--green)}
.tc.rejected{border-left:4px solid var(--red)}
.tc-top{display:flex;justify-content:space-between;align-items:center;margin-bottom:.5rem;flex-wrap:wrap;gap:.4rem}
.tc-id{font-size:.75rem;font-weight:700;color:var(--muted)}
.tc-status{padding:.18rem .65rem;border-radius:20px;font-size:.68rem;font-weight:700}
.tc-status.open{background:#fff8e0;color:#7a5c00}
.tc-status.approved{background:#e6f5ec;color:#155a30}
.tc-status.rejected{background:#fdf0ee;color:#8b2010}
.tc-reason{font-size:.84rem;font-weight:600;color:var(--text);margin-bottom:.2rem}
.tc-note{font-size:.78rem;color:var(--muted);margin-bottom:.3rem;font-style:italic}
.tc-date{font-size:.72rem;color:var(--muted)}
.tc-reply{margin-top:.65rem;padding:.6rem .8rem;background:#f0faf5;border:1px solid #a8d5b8;
  border-radius:8px;font-size:.8rem;color:#155a30}
.tc-reply strong{display:block;font-size:.68rem;text-transform:uppercase;letter-spacing:.04em;
  margin-bottom:.2rem;color:#27a96c}
.empty-state{text-align:center;padding:2rem 1rem;color:var(--muted);
  background:var(--surface);border:1px dashed var(--border);border-radius:12px;font-size:.84rem}

@media(max-width:900px){.content{grid-template-columns:1fr}.chat-card{min-height:500px}}
</style>
</head>
<body>

<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= fullName %></div>
      <div class="sb-role">💗 Customer</div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Overview</div>
    <a class="nav-a" href="<%= ctx %>/customerDashboard.jsp">📊 Dashboard</a>
    <div class="nav-lbl">Shopping</div>
    <a class="nav-a" href="<%= ctx %>/customerDashboard.jsp?tab=products">📦 View Products</a>
    <a class="nav-a" href="<%= ctx %>/customerDashboard.jsp?tab=bills">🧾 My Bills</a>
    <div class="nav-lbl">Orders</div>
    <a class="nav-a" href="<%= ctx %>/myOrders.jsp">📦 My Orders</a>
    <a class="nav-a" href="<%= ctx %>/paymentHistory.jsp">💳 Payment History</a>
    <a class="nav-a active" href="<%= ctx %>/customerHelpdesk.jsp">🎧 Help Desk</a>
  </nav>
  <div class="sb-foot">
    <a class="btn-out" href="<%= ctx %>/LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Help Desk</div>
    <div id="clk" class="tb-clock"></div>
  </div>

  <div class="content">
    <!-- CHAT BOX -->
    <div class="chat-wrap">
      <div class="chat-card">
        <div class="chat-hd">
          <div class="chat-hd-avatar">🎧</div>
          <div class="chat-hd-info">
            <div class="chat-hd-name">BillSync Support</div>
            <div class="chat-hd-status">🟢 We typically reply within minutes</div>
          </div>
        </div>
        <div class="chat-body" id="chatBody"></div>
        <!-- Text input area — shown when needed -->
        <div class="chat-input-area" id="chatInputArea" style="display:none">
          <div class="chat-input-row">
            <textarea id="userInput" class="chat-textarea" rows="2"
              placeholder="Type your message here…"
              onkeydown="handleKey(event)"></textarea>
            <button class="chat-send-btn" onclick="handleSend()">Send ➤</button>
          </div>
        </div>
      </div>
    </div>
<details style="margin-top:1rem">
  <summary style="cursor:pointer;font-size:.85rem;color:var(--muted);padding:.5rem 0">
    📝 Or use the quick form instead
  </summary>
  <form method="post" action="<%= ctx %>/customerHelpdesk.jsp" style="margin-top:.75rem;background:var(--surface);border:1.5px solid var(--border);border-radius:12px;padding:1rem">
    <label style="font-size:.78rem;font-weight:700;color:var(--muted);text-transform:uppercase;display:block;margin-bottom:.35rem">Order (optional)</label>
    <select name="orderId" style="width:100%;padding:.5rem .75rem;border:1.5px solid var(--border);border-radius:8px;font-family:'DM Sans',sans-serif;margin-bottom:.75rem">
      <option value="">— No specific order —</option>
      <% for (java.util.Map<String,String> o : orders) { %>
      <option value="<%= o.get("id") %>">Order #<%= o.get("id") %> — ₹<%= o.get("amount") %> (<%= o.get("status") %>)</option>
      <% } %>
    </select>
    <label style="font-size:.78rem;font-weight:700;color:var(--muted);text-transform:uppercase;display:block;margin-bottom:.35rem">Issue</label>
    <input type="text" name="reason" required placeholder="Describe your issue…"
      style="width:100%;padding:.5rem .75rem;border:1.5px solid var(--border);border-radius:8px;font-family:'DM Sans',sans-serif;margin-bottom:.75rem">
    <label style="font-size:.78rem;font-weight:700;color:var(--muted);text-transform:uppercase;display:block;margin-bottom:.35rem">Additional details (optional)</label>
    <textarea name="customNote" rows="3" placeholder="Any extra information…"
      style="width:100%;padding:.5rem .75rem;border:1.5px solid var(--border);border-radius:8px;font-family:'DM Sans',sans-serif;resize:vertical;margin-bottom:.75rem"></textarea>
    <button type="submit"
      style="padding:.55rem 1.2rem;background:var(--primary);color:#fff;border:none;border-radius:8px;font-family:'DM Sans',sans-serif;font-weight:700;cursor:pointer">
      Submit Ticket
    </button>
  </form>
</details>
    <!-- TICKETS PANEL -->
    <div class="tickets-panel">
      <div class="panel-title">🎫 My Tickets</div>
      <% if (tickets.isEmpty()) { %>
      <div class="empty-state">No tickets yet.<br>Raise one using the chat →</div>
      <% } else {
        for (java.util.Map<String,String> t : tickets) {
          String status   = t.get("status") != null ? t.get("status") : "OPEN";
          String statusLC = status.toLowerCase();
          String reply    = t.get("admin_reply");
          String note     = t.get("custom_note");
          String ordId    = t.get("order_id");
          String reason   = t.get("reason");
      %>
      <div class="tc <%= statusLC %>">
        <div class="tc-top">
          <span class="tc-id">#TKT-<%= String.format("%04d", Integer.parseInt(t.get("id"))) %>
            <% if (ordId != null && !ordId.isEmpty()) { %>&nbsp;· Order #<%= ordId %><% } %>
          </span>
          <span class="tc-status <%= statusLC %>">
            <%= "APPROVED".equals(status) ? "✅" : "REJECTED".equals(status) ? "❌" : "⏳" %> <%= status %>
          </span>
        </div>
        <div class="tc-reason"><%= reason != null ? reason : "General Query" %></div>
        <% if (note != null && !note.trim().isEmpty()) { %>
        <div class="tc-note">"<%= note %>"</div>
        <% } %>
        <div class="tc-date">🕐 <%= t.get("created_fmt") %></div>
        <% if (reply != null && !reply.trim().isEmpty()) { %>
        <div class="tc-reply">
          <strong>💬 Staff Reply
            <%= t.get("replied_fmt") != null && !t.get("replied_fmt").isEmpty()
                ? "— " + t.get("replied_fmt") : "" %>
          </strong>
          <%= reply %>
        </div>
        <% } %>
      </div>
      <% } } %>
    </div>
  </div>
</div>

<script>
var ORDERS = [
  <% for (int i = 0; i < orders.size(); i++) {
       java.util.Map<String,String> o = orders.get(i); %>
  {id:'<%= o.get("id") %>',status:'<%= o.get("status") %>',amount:'<%= o.get("amount") %>',date:'<%= o.get("date") %>'}
  <%= i < orders.size()-1 ? "," : "" %>
  <% } %>
];

var QUICK_REASONS = [
  'Order not delivered',
  'Wrong items delivered',
  'Damaged or spoiled items',
  'Refund not received',
  'Payment issue',
  'Delivery delayed',
  'Missing items in order',
  'Cancellation request',
  'Wrong charge / bill amount'
];

var CTX = '<%= ctx %>';
var FIRST_NAME = '<%= firstName %>';
var FIRST_LETTER = '<%= firstLetter %>';

var chatBody = document.getElementById('chatBody');
var inputArea = document.getElementById('chatInputArea');
var userInput = document.getElementById('userInput');

/* ─── CHAT STATE ─── */
var state = {
  step: 'order',      // order → reason → note → done
  selectedOrder: null,
  selectedReason: null,
  customNote: null
};

/* ─── HELPERS ─── */
function scrollBottom() {
  chatBody.scrollTop = chatBody.scrollHeight;
}

function removeOptions() {
  var ob = document.getElementById('optionsBlock');
  if (ob) ob.remove();
}

function removeTyping() {
  var ti = document.getElementById('typingIndicator');
  if (ti) ti.remove();
}

function addMsg(html, type, delay) {
  delay = delay || 0;
  setTimeout(function() {
    removeTyping();
    var wrap = document.createElement('div');
    wrap.className = 'chat-msg ' + (type || 'bot');

    var av = document.createElement('div');
    av.className = 'chat-avatar-sm ' + (type === 'user' ? 'user-av' : 'bot-av');
    av.textContent = type === 'user' ? FIRST_LETTER : '🎧';

    var bubble = document.createElement('div');
    bubble.className = 'chat-bubble';
    bubble.innerHTML = html;

    if (type === 'user') { wrap.appendChild(bubble); wrap.appendChild(av); }
    else                 { wrap.appendChild(av); wrap.appendChild(bubble); }

    chatBody.appendChild(wrap);
    scrollBottom();
  }, delay);
}

function showTyping(delay) {
  delay = delay || 0;
  setTimeout(function() {
    var wrap = document.createElement('div');
    wrap.className = 'chat-msg bot';
    wrap.id = 'typingIndicator';
    var av = document.createElement('div');
    av.className = 'chat-avatar-sm bot-av';
    av.textContent = '🎧';
    var ind = document.createElement('div');
    ind.className = 'typing-indicator';
    ind.innerHTML = '<div class="typing-dot"></div><div class="typing-dot"></div><div class="typing-dot"></div>';
    wrap.appendChild(av);
    wrap.appendChild(ind);
    chatBody.appendChild(wrap);
    scrollBottom();
  }, delay);
}

function addChips(opts, type, delay) {
  delay = delay || 0;
  setTimeout(function() {
    removeTyping();
    var wrap = document.createElement('div');
    wrap.className = 'chat-msg bot';
    wrap.id = 'optionsBlock';

    var av = document.createElement('div');
    av.className = 'chat-avatar-sm bot-av';
    av.textContent = '🎧';

    var chips = document.createElement('div');
    chips.className = 'chat-options';

    opts.forEach(function(o) {
      var btn = document.createElement('button');
      btn.className = 'chat-chip' + (type === 'order' ? ' order-chip' : '');
      btn.textContent = o.label;
      btn.onclick = function() {
        document.querySelectorAll('#optionsBlock .chat-chip').forEach(function(c) { c.classList.remove('selected'); });
        btn.classList.add('selected');
        if (type === 'order') pickOrder(o.val, o.label);
        else pickReason(o.val, o.label);
      };
      chips.appendChild(btn);
    });

    wrap.appendChild(av);
    wrap.appendChild(chips);
    chatBody.appendChild(wrap);
    scrollBottom();
  }, delay);
}

/* ─── STEP: PICK ORDER ─── */
function pickOrder(orderId, label) {
  if (state.step !== 'order') return;
  state.selectedOrder = orderId || null;
  state.step = 'reason';
  removeOptions();
  addMsg(label, 'user');
  showTyping(400);

  var prompt = orderId
    ? 'Got it! You selected <strong>Order #' + orderId + '</strong>.<br><br>What seems to be the issue? Pick from common problems below, or describe it yourself in the box.'
    : 'Sure! What is your query? Pick the closest option or type your own below.';

  addMsg(prompt, 'bot', 900);

  /* Show quick-select chips */
  var reasonOpts = QUICK_REASONS.map(function(r) { return {val: r, label: r}; });
  addChips(reasonOpts, 'reason', 1200);

  /* Show text input for custom reason */
  setTimeout(function() {
    inputArea.style.display = 'block';
    userInput.placeholder = 'Or type your issue here and press Send…';
    userInput.dataset.mode = 'reason';
    scrollBottom();
  }, 1300);
}

/* ─── STEP: PICK REASON (chip) ─── */
function pickReason(reason, label) {
  if (state.step !== 'reason') return;
  state.selectedReason = reason;
  state.step = 'note';
  removeOptions();
  inputArea.style.display = 'none';
  addMsg(label, 'user');
  showTyping(400);
  addMsg('Got it. Any additional details you\'d like to add? (e.g. time, amount, what happened)<br><br>' +
         'Type below and press <strong>Send</strong>, or press <strong>Skip</strong> to submit now.', 'bot', 900);

  setTimeout(function() {
    inputArea.style.display = 'block';
    userInput.value = '';
    userInput.placeholder = 'Optional details (or click Skip)…';
    userInput.dataset.mode = 'note';

    /* Add a skip button next to send */
    var existing = document.getElementById('skipBtn');
    if (existing) existing.remove();
    var skipBtn = document.createElement('button');
    skipBtn.id = 'skipBtn';
    skipBtn.textContent = 'Skip';
    skipBtn.style.cssText = 'padding:.55rem .9rem;background:transparent;border:1.5px solid var(--border);border-radius:10px;font-family:DM Sans,sans-serif;font-size:.84rem;cursor:pointer;height:42px;color:var(--muted)';
    skipBtn.onclick = function() { submitTicket(''); };
    document.querySelector('.chat-input-row').insertBefore(skipBtn, userInput.nextSibling);
    scrollBottom();
  }, 1000);
}

/* ─── HANDLE SEND BUTTON / ENTER ─── */
function handleKey(e) {
  if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); handleSend(); }
}

function handleSend() {
  var text = userInput.value.trim();
  var mode = userInput.dataset.mode;

  if (mode === 'reason') {
    if (!text) return;
    state.selectedReason = text;
    state.step = 'note';
    removeOptions();
    inputArea.style.display = 'none';
    addMsg(text, 'user');
    showTyping(400);
    addMsg('Thanks! Any additional details? Type below and press <strong>Send</strong>, or <strong>Skip</strong>.', 'bot', 900);
    setTimeout(function() {
      inputArea.style.display = 'block';
      userInput.value = '';
      userInput.placeholder = 'Optional details (or click Skip)…';
      userInput.dataset.mode = 'note';
      var skipBtn = document.createElement('button');
      skipBtn.id = 'skipBtn';
      skipBtn.textContent = 'Skip';
      skipBtn.style.cssText = 'padding:.55rem .9rem;background:transparent;border:1.5px solid var(--border);border-radius:10px;font-family:DM Sans,sans-serif;font-size:.84rem;cursor:pointer;height:42px;color:var(--muted)';
      skipBtn.onclick = function() { submitTicket(''); };
      var existing = document.getElementById('skipBtn');
      if (existing) existing.remove();
      document.querySelector('.chat-input-row').insertBefore(skipBtn, userInput.nextSibling);
      scrollBottom();
    }, 1000);
    userInput.value = '';

  } else if (mode === 'note') {
    submitTicket(text);
  }
}

/* ─── SUBMIT TICKET ─── */
function submitTicket(note) {
  if (!state.selectedReason) { addMsg('Please select or type an issue first.', 'bot'); return; }
  state.step = 'done';
  inputArea.style.display = 'none';
  removeOptions();

  var skipBtn = document.getElementById('skipBtn');
  if (skipBtn) skipBtn.remove();

  if (note) addMsg(note, 'user');

  showTyping(300);

//AFTER
  var params = new URLSearchParams();
  params.append('orderId',    state.selectedOrder || '');
  params.append('reason',     state.selectedReason);
  params.append('customNote', note || '');
  fetch(CTX + '/customerHelpdesk.jsp', {
	    method: 'POST',
	    credentials: 'same-origin',
	    headers: {
	        'Content-Type': 'application/x-www-form-urlencoded',
	        'X-Requested-With': 'fetch'          // ← ADD THIS
	    },
	    body: params.toString()
	})
	.then(function(res) {
	    if (res.status === 401) {
	        addMsg('⚠ Session expired. Please <a href="login.jsp">log in again</a>.', 'bot');
	        return;
	    }
	    return res.json();
	})
	.then(function(data) {
	    if (data && data.success) { showSuccess(); }
	    else if (data) { addMsg('⚠ Could not save ticket. Please try the quick form below.', 'bot'); }
	})
	.catch(function() { addMsg('⚠ Network error. Please try again.', 'bot'); });
}

/* ─── SUCCESS ─── */
function showSuccess() {
  removeTyping();
  var wrap = document.createElement('div');
  wrap.className = 'chat-msg bot';
  var av = document.createElement('div');
  av.className = 'chat-avatar-sm bot-av';
  av.textContent = '🎧';
  var bubble = document.createElement('div');
  bubble.className = 'chat-bubble';
  bubble.innerHTML =
    '<div class="success-bubble">' +
    '<div class="si">✅</div>' +
    '<h3>Ticket Submitted!</h3>' +
    '<p>Our staff will review and get back to you shortly.<br>Check status on the right →</p>' +
    '</div><br>' +
    '<button onclick="resetChat()" style="padding:.4rem .9rem;border:1.5px solid var(--primary);' +
    'border-radius:20px;background:transparent;color:var(--primary);font-weight:600;cursor:pointer;' +
    'font-family:DM Sans,sans-serif;font-size:.8rem">🔄 Raise Another Ticket</button>';
  wrap.appendChild(av);
  wrap.appendChild(bubble);
  chatBody.appendChild(wrap);
  scrollBottom();
  setTimeout(function() { location.reload(); }, 2500);
}

/* ─── RESET ─── */
function resetChat() {
  state = { step: 'order', selectedOrder: null, selectedReason: null, customNote: null };
  chatBody.innerHTML = '';
  inputArea.style.display = 'none';
  userInput.value = '';
  var sb = document.getElementById('skipBtn');
  if (sb) sb.remove();
  startChat();
}

/* ─── START CHAT ─── */
function startChat() {
  addMsg(
    '👋 Hi <strong>' + FIRST_NAME + '</strong>! Welcome to BillSync Support.<br><br>' +
    'I can help you with your recent orders. Which one needs attention?',
    'bot', 300);

  if (ORDERS.length === 0) {
    addMsg('It looks like you don\'t have any orders yet. Place an order first and come back if you need help!', 'bot', 900);
    return;
  }

  setTimeout(function() {
    var hint = document.createElement('div');
    hint.className = 'chat-hint';
    hint.textContent = 'Showing your 5 most recent orders';
    chatBody.appendChild(hint);
    scrollBottom();
  }, 800);

  var orderOpts = ORDERS.map(function(o) {
    return { val: o.id, label: 'Order #' + o.id + ' — ₹' + o.amount + ' (' + o.status + ')' };
  });
  orderOpts.push({ val: '', label: '❓ General query (no specific order)' });
  addChips(orderOpts, 'order', 950);
}

/* ─── CLOCK ─── */
function updateClock() {
  var n = new Date();
  document.getElementById('clk').textContent =
    n.toLocaleTimeString('en-IN', {hour:'2-digit', minute:'2-digit'}) + ' · ' +
    n.toLocaleDateString('en-IN', {day:'2-digit', month:'short'});
}
updateClock();
setInterval(updateClock, 1000);

/* ─── BOOT ─── */
<% if ("1".equals(submitted)) { %>
addMsg('✅ Your ticket has been submitted! Our staff will review it and respond shortly. Check the status panel on the right.', 'bot', 300);
<% } else { %>
startChat();
<% } %>
</script>
</body>
</html>
