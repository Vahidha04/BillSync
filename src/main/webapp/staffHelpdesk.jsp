<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*, com.sibs.dao.DBConnection" %>
<%
    /* ── Auth check ── */
    String role = (String) session.getAttribute("role");
    if (role == null || (!role.equalsIgnoreCase("staff") && !role.equalsIgnoreCase("admin") && !role.equalsIgnoreCase("viewer"))) {
        response.sendRedirect(request.getContextPath() + "/login.jsp");
        return;
    }
    String staffName = (String) session.getAttribute("fullName");
    if (staffName == null) staffName = "Staff";

    /* ── Check-in gate ── */
    boolean staffCheckedIn = false;
    String  checkinTimeStr = "";
    Object uid = session.getAttribute("userId");
    if (uid != null) {
        int staffUserId = (Integer) uid;
        try (Connection ac = DBConnection.getConnection();
             PreparedStatement ap = ac.prepareStatement(
                 "SELECT punch_in FROM attendance_logs " +
                 "WHERE user_id = ? AND log_date = CURDATE() AND punch_out IS NULL " +
                 "ORDER BY log_id DESC LIMIT 1")) {
            ap.setInt(1, staffUserId);
            ResultSet ars = ap.executeQuery();
            if (ars.next()) {
                staffCheckedIn = true;
                if (ars.getTimestamp("punch_in") != null)
                    checkinTimeStr = new java.text.SimpleDateFormat("hh:mm a")
                                         .format(ars.getTimestamp("punch_in"));
            }
        } catch (Exception ignored) {}
    }


    /* ── Handle admin reply POST ── */
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String ticketIdStr = request.getParameter("ticketId");
        String newStatus   = request.getParameter("newStatus");
        String adminReply  = request.getParameter("adminReply");
        if (ticketIdStr != null && newStatus != null && adminReply != null) {
            try (Connection conn = DBConnection.getConnection()) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE helpdesk_tickets SET status=?, admin_reply=?, replied_at=NOW() WHERE id=?")) {
                    ps.setString(1, newStatus.trim().toUpperCase());
                    ps.setString(2, adminReply.trim());
                    ps.setInt(3, Integer.parseInt(ticketIdStr.trim()));
                    ps.executeUpdate();
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT staff_id, customer_id, customer_id_fk, order_id, ticket_source FROM helpdesk_tickets WHERE id=?")) {
                    ps.setInt(1, Integer.parseInt(ticketIdStr.trim()));
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) {
                        String ticketSource = rs.getString("ticket_source");
                        int recipientId;
                        if ("CUSTOMER".equals(ticketSource)) {
                            int cid = rs.getInt("customer_id_fk");
                            if (rs.wasNull()) cid = rs.getInt("customer_id");
                            recipientId = cid;
                        } else {
                            recipientId = rs.getInt("staff_id");
                        }
                        String title = "Reply on your Help Desk ticket #" + ticketIdStr;
                        String msg   = adminReply.trim();
                        String notifTable = "CUSTOMER".equals(ticketSource) ? "customer_notifications" : "delivery_notifications";
                        try (PreparedStatement np = conn.prepareStatement(
                                "INSERT INTO " + notifTable + " (user_id,title,message,type,is_read) VALUES (?,?,?,?,0)")) {
                            np.setInt(1, recipientId);
                            np.setString(2, title);
                            np.setString(3, msg);
                            np.setString(4, "HELPDESK_REPLY");
                            np.executeUpdate();
                        }
                    }
                }
            } catch (Exception e) { e.printStackTrace(); }
        }
        response.sendRedirect(request.getContextPath() + "/staffHelpdesk.jsp");
        return;
    }

    //* ── Load all helpdesk tickets with staff + order info ── */
java.util.List<java.util.Map<String,String>> tickets = new java.util.ArrayList<>();
try (Connection conn = DBConnection.getConnection()) {

    // ── Auto-close tickets where order is already refunded/cancelled ──
    try (PreparedStatement ps = conn.prepareStatement(
            "UPDATE helpdesk_tickets ht " +
            "JOIN bills b ON b.bill_id = ht.order_id " +
            "SET ht.status='APPROVED', " +
            "    ht.admin_reply=COALESCE(ht.admin_reply, 'Resolved automatically — order already processed.'), " +
            "    ht.replied_at=COALESCE(ht.replied_at, NOW()) " +
            "WHERE ht.status='OPEN' " +
            "  AND b.payment_status IN ('REFUNDED','REFUND_INITIATED') " +
            "  AND b.order_status IN ('CANCELLED','DELIVERED')")) {
        ps.executeUpdate();
    } catch (Exception ignored) {}
 // ── Auto-close tickets where no order_id but note mentions a refunded bill ──
    try (PreparedStatement ps = conn.prepareStatement(
            "UPDATE helpdesk_tickets ht " +
            "JOIN bills b ON b.bill_id = REGEXP_SUBSTR(ht.custom_note, '[0-9]+') " +
            "SET ht.status='APPROVED', " +
            "    ht.admin_reply=COALESCE(ht.admin_reply, 'Resolved automatically — order already processed.'), " +
            "    ht.replied_at=COALESCE(ht.replied_at, NOW()) " +
            "WHERE ht.status='OPEN' " +
            "  AND ht.order_id IS NULL " +
            "  AND b.payment_status IN ('REFUNDED','REFUND_INITIATED') " +
            "  AND b.order_status IN ('CANCELLED','DELIVERED')")) {
        ps.executeUpdate();
    } catch (Exception ignored) {}
    // ── Load tickets ──
    try (PreparedStatement ps = conn.prepareStatement(
             "SELECT t.id, t.staff_id, t.customer_id, t.customer_id_fk, t.order_id, t.reason, t.custom_note, " +
             "t.status, t.admin_reply, t.ticket_source, " +
             "DATE_FORMAT(t.created_at,'%d %b %Y, %h:%i %p') AS created_fmt, " +
             "DATE_FORMAT(t.replied_at,'%d %b %Y, %h:%i %p') AS replied_fmt, " +
             "CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
             "u.phone AS staff_phone, " +
             "COALESCE(CONCAT(cust.first_name,' ',COALESCE(cust.last_name,'')), CONCAT(cu.first_name,' ',COALESCE(cu.last_name,''))) AS customer_raiser_name, " +
             "COALESCE(cust.phone, cu.phone) AS customer_raiser_phone, " +
             "b.order_status, b.payment_status, " +
             "(b.subtotal - b.total_discount + b.total_tax + b.delivery_charge - b.wallet_amount_used) AS total_amount, " +
             "b.delivery_charge, " +
             "b.customer_id AS bill_customer_id, b.customer_name, b.customer_phone, " +
             "b.razorpay_payment_id, " +
             "da.delivery_staff_id AS assigned_staff_id, " +
             "CONCAT(du.first_name,' ',COALESCE(du.last_name,'')) AS assigned_staff_name, " +
             "du.phone AS assigned_staff_phone " +
             "FROM helpdesk_tickets t " +
             "LEFT JOIN users u   ON u.id  = t.staff_id " +
             "LEFT JOIN users cu  ON cu.id = t.customer_id_fk " +
             "LEFT JOIN bills b   ON b.bill_id = t.order_id " +
             "LEFT JOIN delivery_assignments da ON da.order_id = t.order_id " +
             "LEFT JOIN users du  ON du.id = da.delivery_staff_id " +
             "LEFT JOIN customers cust ON cust.id = t.customer_id_fk " +
             "ORDER BY t.created_at DESC")) {
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String,String> row = new java.util.LinkedHashMap<>();
            row.put("id",                    rs.getString("id"));
            row.put("staff_id",              rs.getString("staff_id"));
            row.put("customer_id",           rs.getString("customer_id"));
            row.put("customer_id_fk",        rs.getString("customer_id_fk"));
            row.put("order_id",              rs.getString("order_id"));
            row.put("reason",                rs.getString("reason"));
            row.put("custom_note",           rs.getString("custom_note"));
            row.put("status",                rs.getString("status"));
            row.put("admin_reply",           rs.getString("admin_reply"));
            row.put("created_fmt",           rs.getString("created_fmt"));
            row.put("replied_fmt",           rs.getString("replied_fmt"));
            row.put("ticket_source",         rs.getString("ticket_source"));
            row.put("staff_name",            rs.getString("staff_name"));
            row.put("staff_phone",           rs.getString("staff_phone"));
            row.put("customer_raiser_name",  rs.getString("customer_raiser_name"));
            row.put("customer_raiser_phone", rs.getString("customer_raiser_phone"));
            row.put("order_status",          rs.getString("order_status"));
            row.put("payment_status",        rs.getString("payment_status"));
            double tot = 0, del = 0;
            try { tot = rs.getDouble("total_amount");    } catch(Exception ignored){}
            try { del = rs.getDouble("delivery_charge"); } catch(Exception ignored){}
            double maxRef = tot;
            row.put("total_amount",          String.valueOf(tot));
            row.put("delivery_charge",       String.valueOf(del));
            row.put("max_refundable",        String.format("%.2f", maxRef));
            row.put("bill_customer_id",      rs.getString("bill_customer_id"));
            row.put("customer_name",         rs.getString("customer_name"));
            row.put("customer_phone",        rs.getString("customer_phone"));
            row.put("razorpay_payment_id",   rs.getString("razorpay_payment_id"));
            row.put("assigned_staff_id",     rs.getString("assigned_staff_id"));
            row.put("assigned_staff_name",   rs.getString("assigned_staff_name"));
            row.put("assigned_staff_phone",  rs.getString("assigned_staff_phone"));
            tickets.add(row);
        }
    }

} catch (Exception e) { e.printStackTrace(); }

    long openCount     = tickets.stream().filter(t -> "OPEN".equals(t.get("status"))).count();
    long staffTktCount = tickets.stream().filter(t -> !"CUSTOMER".equals(t.get("ticket_source"))).count();
    long custTktCount  = tickets.stream().filter(t -> "CUSTOMER".equals(t.get("ticket_source"))).count();
    long staffOpenCount= tickets.stream().filter(t -> "OPEN".equals(t.get("status")) && !"CUSTOMER".equals(t.get("ticket_source"))).count();
    long custOpenCount = tickets.stream().filter(t -> "OPEN".equals(t.get("status")) && "CUSTOMER".equals(t.get("ticket_source"))).count();
    String firstLetter = staffName.substring(0,1).toUpperCase();
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Staff Help Desk</title>
<link href="https://fonts.googleapis.com/css2?family=DM+Sans:ital,wght@0,400;0,500;0,600;0,700;1,400&family=Playfair+Display:wght@600;700&display=swap" rel="stylesheet">
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#fff;--border:#dde8e6;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--text:#1a2e2c;--muted:#6b8f8b;--sw:260px;
  --green:#27a96c;--red:#e05050;--orange:#d4872a;--blue:#3b82f6;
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
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,.25);
  border:2px solid rgba(240,192,64,.5);display:flex;align-items:center;justify-content:center;
  font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#fff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s;
  background:none;border-right:none;border-top:none;border-bottom:none;
  width:100%;text-align:left;font-family:'DM Sans',sans-serif;cursor:pointer}
.nav-a:hover{color:#fff;background:rgba(255,255,255,.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.nav-badge{margin-left:auto;background:var(--accent);color:#1a2e2c;font-size:.65rem;
  font-weight:800;padding:.1rem .5rem;border-radius:20px;min-width:20px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,.1)}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,.12);border:1px solid rgba(224,80,80,.3);border-radius:8px;
  color:#ff8a8a;font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;
  text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,.22)}

/* ── Main ── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.9rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,.06)}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text)}
.tb-title span{color:var(--accent)}
.tb-clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted)}
.content{padding:1.75rem;flex:1}

/* ── Page header ── */
.page-header{margin-bottom:1.4rem}
.page-header h1{font-family:'Playfair Display',serif;font-size:1.75rem;color:var(--text);margin-bottom:.3rem}
.page-header p{color:var(--muted);font-size:.88rem}

/* ── Tabs ── */
.tab-bar{display:flex;gap:0;margin-bottom:1.2rem;border-bottom:2px solid var(--border)}
.tab-btn{padding:.7rem 1.6rem;border:none;background:none;font-family:'DM Sans',sans-serif;
  font-size:.88rem;font-weight:600;color:var(--muted);cursor:pointer;
  border-bottom:3px solid transparent;margin-bottom:-2px;
  transition:all .18s;display:flex;align-items:center;gap:.55rem}
.tab-btn:hover{color:var(--text);background:var(--bg)}
.tab-btn.active{color:var(--primary);border-bottom-color:var(--primary);background:none}
.tab-badge{padding:.15rem .55rem;border-radius:20px;font-size:.68rem;font-weight:800;
  background:var(--primary-lt);color:var(--primary);min-width:20px;text-align:center}
.tab-badge.customer{background:#eff6ff;color:#1e40af}
.tab-badge.open-alert{background:#fff8e0;color:#7a5c00}


/* ── Check-in banner ── */
.checkin-banner{
    display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:10px;
    padding:13px 18px;border-radius:10px;margin-bottom:18px;font-size:.88rem;font-weight:500;
}
.checkin-banner.not-in{background:#fff8e0;border:1.5px solid #e6c200;color:#7a5c00;}
.checkin-banner.checked-in{background:#e6f5ec;border:1.5px solid #a8d5b8;color:#155a30;}
.checkin-banner .banner-left{display:flex;align-items:center;gap:9px;}
.checkin-banner .banner-icon{font-size:1.3rem;}
.btn-checkin-redirect{
    background:#0a7e74;color:#fff;padding:7px 16px;border-radius:7px;
    font-size:.82rem;font-weight:600;cursor:pointer;border:none;
    text-decoration:none;display:inline-block;
}
.btn-checkin-redirect:hover{background:#085c55;}

/* ── Gate overlay ── */
.gated-pane{position:relative;}
.gate-overlay{
    position:absolute;inset:0;background:rgba(244,246,245,0.85);
    border-radius:12px;z-index:10;
    display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;
    backdrop-filter:blur(2px);padding:30px;text-align:center;
}
.gate-overlay .gate-icon{font-size:2.4rem;}
.gate-overlay p{color:var(--text);font-size:.95rem;font-weight:500;max-width:320px;line-height:1.5;}
.gate-overlay .btn-checkin-big{
    background:#0a7e74;color:#fff;padding:10px 26px;border-radius:8px;
    font-size:.9rem;font-weight:700;cursor:pointer;border:none;margin-top:4px;
    text-decoration:none;display:inline-block;
}
.gate-overlay .btn-checkin-big:hover{background:#085c55;}

/* ── Filter bar ── */
.filter-bar{display:flex;gap:.6rem;margin-bottom:1.2rem;flex-wrap:wrap;align-items:center}
.filter-btn{padding:.42rem 1rem;border:1.5px solid var(--border);border-radius:20px;
  background:var(--surface);font-size:.8rem;font-weight:600;cursor:pointer;font-family:'DM Sans',sans-serif;
  color:var(--muted);transition:all .18s}
.filter-btn.active,.filter-btn:hover{border-color:var(--primary);color:var(--primary);background:var(--primary-lt)}
.filter-btn.f-open.active{border-color:var(--orange);color:var(--orange);background:#fff8e0}
.filter-btn.f-approved.active{border-color:var(--green);color:var(--green);background:#e6f5ec}
.filter-btn.f-rejected.active{border-color:var(--red);color:var(--red);background:#fdf0ee}
.search-box{margin-left:auto;padding:.42rem .9rem;border:1.5px solid var(--border);border-radius:20px;
  font-size:.82rem;font-family:'DM Sans',sans-serif;outline:none;width:220px;background:var(--surface)}
.search-box:focus{border-color:var(--primary)}

/* ── Ticket table ── */
.ticket-wrap{background:var(--surface);border:1.5px solid var(--border);border-radius:16px;overflow:hidden;
  box-shadow:0 2px 12px rgba(10,126,116,.06)}
.ticket-table{width:100%;border-collapse:collapse}
.ticket-table thead th{background:var(--primary-lt);padding:.75rem 1rem;text-align:left;
  font-size:.75rem;font-weight:700;text-transform:uppercase;letter-spacing:.06em;color:var(--primary);
  border-bottom:1.5px solid var(--border)}
.ticket-table tbody tr{border-bottom:1px solid var(--border);transition:background .15s}
.ticket-table tbody tr:hover{background:#f9fbfb}
.ticket-table tbody tr:last-child{border-bottom:none}
.ticket-table td{padding:.85rem 1rem;font-size:.85rem;vertical-align:middle}

.tkt-id{font-weight:700;color:var(--muted);font-size:.78rem}
.tkt-staff{font-weight:600;color:var(--text);font-size:.85rem}
.tkt-sub{font-size:.73rem;color:var(--muted)}
.order-pill{display:inline-block;padding:.18rem .65rem;background:var(--primary-lt);color:var(--primary);
  border-radius:20px;font-size:.73rem;font-weight:700}
.reason-text{font-size:.82rem;color:var(--text);font-weight:500;max-width:200px}
.note-text{font-size:.75rem;color:var(--muted);font-style:italic;margin-top:.2rem;max-width:200px;
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.source-pill{display:inline-block;font-size:.68rem;padding:.1rem .5rem;border-radius:20px;margin-top:.3rem}
.source-staff{background:#f0faf5;color:#155a30}
.source-customer{background:#eff6ff;color:#1e40af}

.status-badge{padding:.22rem .75rem;border-radius:20px;font-size:.72rem;font-weight:700;white-space:nowrap}
.sb-open{background:#fff8e0;color:#7a5c00}
.sb-approved{background:#e6f5ec;color:#155a30}
.sb-rejected{background:#fdf0ee;color:#8b2010}

/* ── Action buttons ── */
.action-group{display:flex;flex-wrap:wrap;gap:.35rem}
.btn-act{display:inline-flex;align-items:center;gap:.3rem;padding:.36rem .75rem;border-radius:8px;
  font-size:.75rem;font-weight:700;cursor:pointer;border:none;font-family:'DM Sans',sans-serif;
  transition:all .18s;white-space:nowrap;text-decoration:none}
.btn-cancel  {background:#fdf0ee;color:var(--red);border:1px solid #f5c5be}
.btn-cancel:hover{background:#fae0dc}
.btn-refund  {background:#fff8e0;color:var(--orange);border:1px solid #f5d88a}
.btn-refund:hover{background:#fff0c0}
.btn-reassign{background:var(--primary-lt);color:var(--primary);border:1px solid #b2d8d4}
.btn-reassign:hover{background:#d4eeeb}
.btn-notify-c{background:#eff6ff;color:var(--blue);border:1px solid #bfdbfe}
.btn-notify-c:hover{background:#dbeafe}
.btn-notify-d{background:#f5f3ff;color:#7c3aed;border:1px solid #ddd6fe}
.btn-notify-d:hover{background:#ede9fe}
.btn-reply   {background:var(--primary);color:#fff;border:none}
.btn-reply:hover{background:var(--primary-dk)}
.btn-call-c  {background:#f0fdf4;color:#16a34a;border:1px solid #86efac}
.btn-call-c:hover{background:#dcfce7}
.btn-call-d  {background:#fdf4ff;color:#9333ea;border:1px solid #d8b4fe}
.btn-call-d:hover{background:#f3e8ff}

/* ── Empty state ── */
.empty-state{text-align:center;padding:3rem 1rem;color:var(--muted)}
.empty-state .es-icon{font-size:2.5rem;margin-bottom:.65rem}

/* ── Toast ── */
.toast{position:fixed;bottom:1.5rem;right:1.5rem;padding:.75rem 1.3rem;border-radius:10px;
  font-size:.85rem;font-weight:600;z-index:9999;opacity:0;pointer-events:none;
  transition:opacity .3s,transform .3s;transform:translateY(12px)}
.toast.show{opacity:1;transform:translateY(0)}
.toast.success{background:#e6f5ec;border:1.5px solid #a8d5b8;color:#155a30}
.toast.error  {background:#fdf0ee;border:1.5px solid #e8b4ad;color:#8b2010}
.toast.info   {background:#eff6ff;border:1.5px solid #bfdbfe;color:#1e40af}

/* ── Modal overlay ── */
.modal-overlay{display:none;position:fixed;inset:0;background:rgba(10,30,28,.45);z-index:500;
  align-items:center;justify-content:center;padding:1rem}
.modal-overlay.open{display:flex}
.modal{background:var(--surface);border-radius:16px;padding:1.8rem;max-width:500px;width:100%;
  box-shadow:0 20px 60px rgba(10,126,116,.2);position:relative;max-height:90vh;overflow-y:auto}
.modal-close{position:absolute;top:.9rem;right:1rem;background:none;border:none;font-size:1.2rem;
  cursor:pointer;color:var(--muted);line-height:1}
.modal-close:hover{color:var(--text)}
.modal h3{font-family:'Playfair Display',serif;font-size:1.15rem;margin-bottom:1.1rem;color:var(--text)}
.modal-field{margin-bottom:1rem}
.modal-field label{display:block;font-size:.8rem;font-weight:600;color:var(--text);margin-bottom:.4rem}
.modal-field input,.modal-field textarea,.modal-field select{
  width:100%;padding:.65rem .85rem;border:1.5px solid var(--border);border-radius:9px;
  font-size:.88rem;font-family:'DM Sans',sans-serif;color:var(--text);
  background:#fafcfb;outline:none;transition:border-color .2s}
.modal-field input:focus,.modal-field textarea:focus,.modal-field select:focus{border-color:var(--primary)}
.modal-hint{font-size:.75rem;color:var(--muted);margin-top:.3rem}
.modal-actions{display:flex;gap:.65rem;justify-content:flex-end;margin-top:1.3rem;flex-wrap:wrap}
.btn-primary{padding:.65rem 1.4rem;background:var(--primary);color:#fff;border:none;border-radius:9px;
  font-size:.88rem;font-weight:700;cursor:pointer;font-family:'DM Sans',sans-serif;transition:background .2s}
.btn-primary:hover{background:var(--primary-dk)}
.btn-secondary{padding:.65rem 1.2rem;background:var(--bg);color:var(--text);border:1.5px solid var(--border);
  border-radius:9px;font-size:.88rem;font-weight:600;cursor:pointer;font-family:'DM Sans',sans-serif}
.btn-danger{padding:.65rem 1.4rem;background:var(--red);color:#fff;border:none;border-radius:9px;
  font-size:.88rem;font-weight:700;cursor:pointer;font-family:'DM Sans',sans-serif}
.btn-danger:hover{background:#c44040}
.modal-result{padding:.8rem 1rem;border-radius:9px;font-size:.85rem;margin-top:.8rem;display:none}
.modal-result.success{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.modal-result.error  {background:#fdf0ee;border:1px solid #e8b4ad;color:#8b2010}

/* ── Staff list for reassign ── */
.staff-list{max-height:220px;overflow-y:auto;border:1.5px solid var(--border);border-radius:10px;
  background:#fafcfb;margin-top:.5rem}
.staff-item{display:flex;align-items:center;gap:.75rem;padding:.7rem 1rem;
  border-bottom:1px solid var(--border);cursor:pointer;transition:background .15s}
.staff-item:last-child{border-bottom:none}
.staff-item:hover{background:var(--primary-lt)}
.staff-item.selected{background:var(--primary-lt);font-weight:600}
.staff-avatar{width:32px;height:32px;border-radius:50%;background:var(--primary);
  display:flex;align-items:center;justify-content:center;color:#fff;font-size:.8rem;font-weight:700;flex-shrink:0}
.staff-name{font-size:.85rem;font-weight:600;color:var(--text)}
.staff-phone{font-size:.73rem;color:var(--muted)}
.staff-loading{padding:1rem;text-align:center;color:var(--muted);font-size:.83rem}

/* ── Refund info box ── */
.refund-info-box{background:var(--primary-lt);border:1px solid #b2d8d4;border-radius:10px;
  padding:.85rem 1rem;margin-bottom:1rem;font-size:.82rem;color:var(--primary)}
.refund-info-box strong{display:block;font-size:.9rem;margin-bottom:.3rem}

/* ── Call info box inside modal ── */
.call-info-box{background:#f0fdf4;border:1px solid #86efac;border-radius:10px;
  padding:.85rem 1rem;display:flex;align-items:center;gap:.75rem}
.call-info-box .call-icon{font-size:1.5rem}
.call-info-box .call-details{flex:1}
.call-info-box .call-name{font-weight:700;font-size:.92rem;color:#14532d}
.call-info-box .call-phone{font-size:.83rem;color:#166534;margin-top:.15rem}
.call-btn-large{display:inline-flex;align-items:center;gap:.5rem;padding:.65rem 1.4rem;
  background:#16a34a;color:#fff;border:none;border-radius:9px;font-size:.88rem;font-weight:700;
  cursor:pointer;font-family:'DM Sans',sans-serif;text-decoration:none;transition:background .2s}
.call-btn-large:hover{background:#15803d}
.call-btn-large.purple{background:#9333ea}
.call-btn-large.purple:hover{background:#7e22ce}
</style>
</head>
<body>

<!-- SIDEBAR -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>
  <div class="sb-user">
    <div class="sb-avatar"><%= firstLetter %></div>
    <div>
      <div class="sb-uname"><%= staffName %></div>
      <div class="sb-role"><%= role %></div>
    </div>
  </div>
  <nav class="sb-nav">
    <div class="nav-lbl">Dashboard</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/staffDashboard.jsp"><span class="ni">🏠</span>Overview</a>
    <div class="nav-lbl">Orders &amp; Delivery</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/orderManagement?action=listOrders"><span class="ni">📦</span>Process Orders</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/adminDelivery?tab=assign"><span class="ni">🚚</span>Assign Orders</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/orderManagement?action=listOrders&tab=requests"><span class="ni">📨</span>Customer Requests</a>
    <a class="nav-a" href="<%= request.getContextPath() %>/staffSlotOverview.jsp"><span class="ni">📅</span>Slot Overview</a>
    <a class="nav-a active" href="staffHelpdesk.jsp"><span class="ni">🎧</span>Help Desk
      <% if (openCount > 0) { %><span class="nav-badge"><%= openCount %></span><% } %>
    </a>
    <div class="nav-lbl">Catalog</div>
    <a class="nav-a" href="<%= request.getContextPath() %>/staffDashboard.jsp?tab=products"><span class="ni">📦</span>Products</a>
   
    <a class="nav-a" href="<%= request.getContextPath() %>/staffDashboard.jsp?tab=customers"><span class="ni">👥</span>Customers</a>

  </nav>
  <div class="sb-foot">
    <a class="nav-a" href="<%= request.getContextPath() %>/profile.jsp"><span class="ni">👤</span>My Profile</a>
    <a class="btn-out" href="<%= request.getContextPath() %>/LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<!-- MAIN -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Staff Help Desk</div>
    <div id="clk" class="tb-clock"></div>
  </div>

  <div class="content">

  <!-- ── Check-in Banner ── -->
  <div class="checkin-banner <%= staffCheckedIn ? "checked-in" : "not-in" %>">
    <div class="banner-left">
      <span class="banner-icon"><%= staffCheckedIn ? "✅" : "⚠️" %></span>
      <span>
        <% if (staffCheckedIn) { %>
          Checked in for today<% if (!checkinTimeStr.isEmpty()) { %> at <strong><%= checkinTimeStr %></strong><% } %> — you can manage helpdesk tickets.
        <% } else { %>
          You are <strong>not checked in</strong> today. Check in to manage tickets and take actions.
        <% } %>
      </span>
    </div>
    <% if (!staffCheckedIn) { %>
    <a class="btn-checkin-redirect" href="staffDashboard.jsp?tab=attendance">🕐 Check In Now</a>
    <% } %>
  </div>


    <div class="page-header">
      <h1>🎧 Help Desk Tickets</h1>
      <p>Review and resolve support requests from delivery staff and customers.</p>
    </div>

    <!-- ── TAB BAR ── -->
    <div class="tab-bar">
      <button class="tab-btn active" id="tabBtnStaff" onclick="switchTab('staff', this)">
        🚚 Delivery Staff
        <span class="tab-badge<%= staffOpenCount > 0 ? " open-alert" : "" %>"><%= staffTktCount %></span>
      </button>
      <button class="tab-btn" id="tabBtnCustomer" onclick="switchTab('customer', this)">
        🛒 Customer Tickets
        <span class="tab-badge customer<%= custOpenCount > 0 ? " open-alert" : "" %>"><%= custTktCount %></span>
      </button>
    </div>

    <!-- ── FILTER BAR ── -->
    <div class="filter-bar">
      <button class="filter-btn active" onclick="filterTickets('ALL',this)">All</button>
      <button class="filter-btn f-open" onclick="filterTickets('OPEN',this)">⏳ Open</button>
      <button class="filter-btn f-approved" onclick="filterTickets('APPROVED',this)">✅ Approved</button>
      <button class="filter-btn f-rejected" onclick="filterTickets('REJECTED',this)">❌ Rejected</button>
      <input type="text" class="search-box" id="searchBox" placeholder="🔍 Search tickets…" oninput="searchTickets(this.value)">
    </div>

    <!-- ══════════ STAFF TAB ══════════ -->
    <div id="tabStaff" class="tab-panel">
      <div class="ticket-wrap">
        <% if (staffTktCount == 0) { %>
        <div class="empty-state"><div class="es-icon">🚚</div><p>No delivery staff tickets yet.</p></div>
        <% } else { %>
        <table class="ticket-table" id="staffTable">
          <thead>
            <tr><th>Ticket</th><th>Raised By (Staff)</th><th>Order</th><th>Issue</th><th>Status</th><th>Actions</th></tr>
          </thead>
          <tbody>
          <% for (java.util.Map<String,String> t : tickets) {
               if ("CUSTOMER".equals(t.get("ticket_source"))) continue;
               String status      = t.get("status") != null ? t.get("status") : "OPEN";
               String badgeClass  = "APPROVED".equals(status) ? "sb-approved" : "REJECTED".equals(status) ? "sb-rejected" : "sb-open";
               String statusIcon  = "APPROVED".equals(status) ? "✅" : "REJECTED".equals(status) ? "❌" : "⏳";
               String reasonText  = t.get("reason"); if ("others".equals(reasonText)) reasonText = "Others";
               String note        = t.get("custom_note");
               String ordId       = t.get("order_id");
               String ordStatus   = t.get("order_status");
               String payStatus   = t.get("payment_status");
               String custId      = t.get("bill_customer_id");
               String custName    = t.get("customer_name") != null ? t.get("customer_name") : "";
               String custPhone   = t.get("customer_phone") != null ? t.get("customer_phone") : "";
               String staffId     = t.get("staff_id");
               String sName       = t.get("staff_name") != null ? t.get("staff_name").trim() : "—";
               String sPhone      = t.get("staff_phone") != null ? t.get("staff_phone") : "";
               String assignedId  = t.get("assigned_staff_id");
               String assignedName= t.get("assigned_staff_name") != null ? t.get("assigned_staff_name").trim() : "";
               String assignedPhone=t.get("assigned_staff_phone") != null ? t.get("assigned_staff_phone") : "";
               String razorpayId  = t.get("razorpay_payment_id") != null ? t.get("razorpay_payment_id") : "";
               boolean hasOrder   = ordId != null && !ordId.isEmpty();
               boolean hasAssigned= assignedId != null && !assignedId.isEmpty();
               String callDPhone  = hasAssigned && !assignedPhone.isEmpty() ? assignedPhone : sPhone;
               String callDName   = hasAssigned && !assignedName.isEmpty() ? assignedName : sName;
          %>
          <tr class="ticket-row" data-status="<%= status %>"
              data-search="<%= sName.toLowerCase() %> <%= ordId!=null?ordId:"" %> <%= reasonText!=null?reasonText.toLowerCase():"" %> <%= custName.toLowerCase() %>">
            <td>
              <div class="tkt-id">#TKT-<%= String.format("%04d", Integer.parseInt(t.get("id"))) %></div>
              <div class="tkt-sub"><%= t.get("created_fmt") != null ? t.get("created_fmt") : "—" %></div>
            </td>
            <td>
              <div class="tkt-staff"><%= sName %></div>
              <div class="tkt-sub"><%= sPhone %></div>
              <span class="source-pill source-staff">🚚 Staff</span>
              <% if (hasAssigned && !assignedName.isEmpty()) { %>
              <div class="tkt-sub" style="margin-top:.2rem">Assigned: <em><%= assignedName %></em></div>
              <% } %>
              <% if (!custName.isEmpty()) { %>
              <div class="tkt-sub">👤 <%= custName %></div>
              <% } %>
            </td>
            <td>
              <% if (hasOrder) { %>
              <span class="order-pill">Bill #<%= ordId %></span>
              <div class="tkt-sub" style="margin-top:.3rem"><%= ordStatus!=null?ordStatus:"" %> · <%= payStatus!=null?payStatus:"" %></div>
              <% } else { %><span style="color:var(--muted);font-size:.78rem">—</span><% } %>
            </td>
            <td>
              <div class="reason-text"><%= reasonText != null ? reasonText : "—" %></div>
              <% if (note != null && !note.trim().isEmpty()) { %>
              <div class="note-text" title="<%= note %>">"<%= note %>"</div>
              <% } %>
              <% if (t.get("admin_reply") != null && !t.get("admin_reply").trim().isEmpty()) { %>
              <div class="tkt-sub" style="color:var(--green);margin-top:.25rem">💬 Replied <%= t.get("replied_fmt")!=null?t.get("replied_fmt"):"" %></div>
              <% } %>
            </td>
            <td><span class="status-badge <%= badgeClass %>"><%= statusIcon %> <%= status %></span></td>
            <td>
              <div class="action-group">
               <% if (staffCheckedIn) { %>
                <button class="btn-act btn-call-c" onclick="openCallModal('customer','<%= custName.replace("'","\\'") %>','<%= custPhone %>')">📞 Customer</button>
                <button class="btn-act btn-call-d" onclick="openCallModal('delivery','<%= callDName.replace("'","\\'") %>','<%= callDPhone %>')">📞 Staff</button>
                <button class="btn-act btn-notify-c" onclick="openNotify('customer','<%= custId!=null?custId:"" %>','<%= ordId!=null?ordId:"" %>','<%= custName.replace("'","\\'") %>')">👤 Notify Customer</button>
                <button class="btn-act btn-notify-d" onclick="openNotify('delivery','<%= staffId!=null?staffId:"" %>','<%= ordId!=null?ordId:"" %>','<%= sName.replace("'","\\'") %>')">🚚 Notify Staff</button>
                <button class="btn-act btn-refund" onclick="openRefund('<%= ordId!=null?ordId:"" %>','<%= t.get("total_amount")!=null?t.get("total_amount"):"0" %>','<%= t.get("delivery_charge")!=null?t.get("delivery_charge"):"0" %>','<%= custId!=null?custId:"" %>','<%= custName.replace("'","\\'") %>','<%= razorpayId %>')">💸 Refund</button>
                <button class="btn-act btn-reassign" onclick="openReassign('<%= ordId!=null?ordId:"" %>','<%= assignedId!=null?assignedId:"" %>')">🔄 Reassign</button>
                <button class="btn-act btn-cancel" onclick="openCancel('<%= ordId!=null?ordId:"" %>','<%= custName.replace("'","\\'") %>')">❌ Cancel</button>
                <button class="btn-act btn-reply" onclick="openReply('<%= t.get("id") %>','<%= status %>','<%= t.get("admin_reply")!=null?t.get("admin_reply").replace("'","\\'").replace("\n"," "):"" %>')">✏️ Reply</button>
                <% } else { %>
    <a href="staffDashboard.jsp?tab=attendance"
       style="display:inline-flex;align-items:center;gap:5px;padding:.36rem .75rem;
              border-radius:8px;font-size:.75rem;font-weight:700;
              background:#fff8e0;color:#7a5c00;border:1px solid #e6c200;text-decoration:none;">
      🔒 Check In to Act
    </a>
  <% } %>
              </div>
            </td>
          </tr>
          <% } %>
          </tbody>
        </table>
        <% } %>
      </div>
    </div>

    <!-- ══════════ CUSTOMER TAB ══════════ -->
    <div id="tabCustomer" class="tab-panel" style="display:none">
      <div class="ticket-wrap">
        <% if (custTktCount == 0) { %>
        <div class="empty-state"><div class="es-icon">🛒</div><p>No customer tickets yet.</p></div>
        <% } else { %>
        <table class="ticket-table" id="customerTable">
          <thead>
            <tr><th>Ticket</th><th>Raised By (Customer)</th><th>Order</th><th>Issue</th><th>Status</th><th>Actions</th></tr>
          </thead>
          <tbody>
          <% for (java.util.Map<String,String> t : tickets) {
               if (!"CUSTOMER".equals(t.get("ticket_source"))) continue;
               String status      = t.get("status") != null ? t.get("status") : "OPEN";
               String badgeClass  = "APPROVED".equals(status) ? "sb-approved" : "REJECTED".equals(status) ? "sb-rejected" : "sb-open";
               String statusIcon  = "APPROVED".equals(status) ? "✅" : "REJECTED".equals(status) ? "❌" : "⏳";
               String reasonText  = t.get("reason"); if ("others".equals(reasonText)) reasonText = "Others";
               String note        = t.get("custom_note");
               String ordId       = t.get("order_id");
               String ordStatus   = t.get("order_status");
               String payStatus   = t.get("payment_status");
               String razorpayId  = t.get("razorpay_payment_id") != null ? t.get("razorpay_payment_id") : "";
               boolean hasOrder   = ordId != null && !ordId.isEmpty();
               // Customer who raised the ticket
               String displayName = t.get("customer_raiser_name") != null ? t.get("customer_raiser_name").trim() : "—";
               String displayPhone= t.get("customer_raiser_phone") != null ? t.get("customer_raiser_phone") : "—";
               // Use customer_id_fk for notifications (who raised it)
               String raiserIdFk  = t.get("customer_id_fk") != null ? t.get("customer_id_fk") : "";
               // Bill customer id for refund actions
               String billCustId  = t.get("bill_customer_id") != null ? t.get("bill_customer_id") : raiserIdFk;
          %>
          <tr class="ticket-row" data-status="<%= status %>"
              data-search="<%= displayName.toLowerCase() %> <%= ordId!=null?ordId:"" %> <%= reasonText!=null?reasonText.toLowerCase():"" %>">
            <td>
              <div class="tkt-id">#TKT-<%= String.format("%04d", Integer.parseInt(t.get("id"))) %></div>
              <div class="tkt-sub"><%= t.get("created_fmt") != null ? t.get("created_fmt") : "—" %></div>
            </td>
            <td>
              <div class="tkt-staff"><%= displayName %></div>
              <div class="tkt-sub"><%= displayPhone %></div>
              <span class="source-pill source-customer">🛒 Customer</span>
            </td>
            <td>
              <% if (hasOrder) { %>
              <span class="order-pill">Bill #<%= ordId %></span>
              <div class="tkt-sub" style="margin-top:.3rem"><%= ordStatus!=null?ordStatus:"" %> · <%= payStatus!=null?payStatus:"" %></div>
              <% } else { %><span style="color:var(--muted);font-size:.78rem">—</span><% } %>
            </td>
            <td>
              <div class="reason-text"><%= reasonText != null ? reasonText : "—" %></div>
              <% if (note != null && !note.trim().isEmpty()) { %>
              <div class="note-text" title="<%= note %>">"<%= note %>"</div>
              <% } %>
              <% if (t.get("admin_reply") != null && !t.get("admin_reply").trim().isEmpty()) { %>
              <div class="tkt-sub" style="color:var(--green);margin-top:.25rem">💬 Replied <%= t.get("replied_fmt")!=null?t.get("replied_fmt"):"" %></div>
              <% } %>
            </td>
            <td><span class="status-badge <%= badgeClass %>"><%= statusIcon %> <%= status %></span></td>
            <td>
              <div class="action-group">
               <% if (staffCheckedIn) { %>
                <button class="btn-act btn-call-c" onclick="openCallModal('customer','<%= displayName.replace("'","\\'") %>','<%= displayPhone %>')">📞 Call Customer</button>
                <button class="btn-act btn-notify-c" onclick="openNotify('customer','<%= raiserIdFk %>','<%= ordId!=null?ordId:"" %>','<%= displayName.replace("'","\\'") %>')">👤 Notify Customer</button>
                <button class="btn-act btn-refund" onclick="openRefund('<%= ordId!=null?ordId:"" %>','<%= t.get("total_amount")!=null?t.get("total_amount"):"0" %>','<%= t.get("delivery_charge")!=null?t.get("delivery_charge"):"0" %>','<%= billCustId %>','<%= displayName.replace("'","\\'") %>','<%= razorpayId %>')">💸 Refund</button>
                <button class="btn-act btn-cancel" onclick="openCancel('<%= ordId!=null?ordId:"" %>','<%= displayName.replace("'","\\'") %>')">❌ Cancel</button>
                <button class="btn-act btn-reply" onclick="openReply('<%= t.get("id") %>','<%= status %>','<%= t.get("admin_reply")!=null?t.get("admin_reply").replace("'","\\'").replace("\n"," "):"" %>')">✏️ Reply</button>
               <% } else { %>
                <a href="staffDashboard.jsp?tab=attendance"
                   style="display:inline-flex;align-items:center;gap:5px;padding:.36rem .75rem;
                          border-radius:8px;font-size:.75rem;font-weight:700;
                          background:#fff8e0;color:#7a5c00;border:1px solid #e6c200;text-decoration:none;">
                  🔒 Check In to Act
                </a>
               <% } %>
              </div>
            </td>
          </tr>
          <% } %>
          </tbody>
        </table>
        <% } %>
      </div>
    </div>

  </div><!-- /content -->
</div><!-- /main -->

<!-- ═══════════ MODALS ═══════════ -->

<!-- CALL MODAL -->
<div class="modal-overlay" id="callModal">
  <div class="modal" style="max-width:420px">
    <button class="modal-close" onclick="closeModal('callModal')">✕</button>
    <h3 id="callModalTitle">📞 Call</h3>
    <div class="call-info-box" id="callInfoBox">
      <div class="call-icon" id="callIcon">📞</div>
      <div class="call-details">
        <div class="call-name" id="callPersonName">—</div>
        <div class="call-phone" id="callPersonPhone">—</div>
      </div>
    </div>
    <div class="modal-actions" style="margin-top:1.2rem">
      <button class="btn-secondary" onclick="closeModal('callModal')">Close</button>
      <a id="callNowBtn" href="#" class="call-btn-large">📞 Call Now</a>
    </div>
  </div>
</div>

<!-- NOTIFY MODAL -->
<div class="modal-overlay" id="notifyModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('notifyModal')">✕</button>
    <h3 id="notifyTitle">📢 Send Notification</h3>
    <input type="hidden" id="notifyTarget">
    <input type="hidden" id="notifyTargetId">
    <input type="hidden" id="notifyBillId">
    <div class="modal-field">
      <label>Recipient</label>
      <input type="text" id="notifyRecipientDisplay" readonly style="background:#f0f0f0">
    </div>
    <div class="modal-field">
      <label>Message *</label>
      <textarea id="notifyMessage" rows="4" placeholder="Type your message…"></textarea>
    </div>
    <div class="modal-result" id="notifyResult"></div>
    <div class="modal-actions">
      <button class="btn-secondary" onclick="closeModal('notifyModal')">Cancel</button>
      <button class="btn-primary" onclick="submitNotify()">📤 Send</button>
    </div>
  </div>
</div>

<!-- REFUND MODAL -->
<div class="modal-overlay" id="refundModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('refundModal')">✕</button>
    <h3>💸 Initiate Refund</h3>
    <input type="hidden" id="refundBillId">
    <input type="hidden" id="refundCustomerId">
    <input type="hidden" id="refundRazorpayId">
    <div class="refund-info-box">
      <strong>💡 How this refund works</strong>
      The refund amount will be credited to the customer's in-app wallet immediately. A Razorpay refund will also be initiated for the original payment, and the customer will be notified automatically.
    </div>
    <div class="modal-field">
      <label>Bill ID</label>
      <input type="text" id="refundBillDisplay" readonly style="background:#f0f0f0">
    </div>
    <div class="modal-field">
      <label>Customer</label>
      <input type="text" id="refundCustomerDisplay" readonly style="background:#f0f0f0">
    </div>
    <div class="modal-field">
      <label>Razorpay Payment ID</label>
      <input type="text" id="refundRazorpayDisplay" readonly style="background:#f0f0f0">
    </div>
   
<div class="modal-field">
  <label>Refund Amount (₹)</label>
  <div style="display:flex;gap:8px;align-items:center">
    <input type="number" id="refundAmount" placeholder="Enter amount" 
           min="0.01" step="0.01"
           style="flex:1"
           oninput="validateRefundAmount()">
    <button type="button" 
            onclick="document.getElementById('refundAmount').value=document.getElementById('refundAmount').max;validateRefundAmount()"
            style="padding:8px 12px;background:var(--primary-lt);border:1px solid var(--border);
                   border-radius:8px;cursor:pointer;font-size:.78rem;font-weight:700;
                   color:var(--primary);white-space:nowrap">
      Full Amount
    </button>
  </div>
  <div class="modal-hint" id="refundMaxHint" style="color:var(--primary);font-weight:500"></div>
  <div id="refundAmountError" style="color:var(--red);font-size:.76rem;margin-top:4px;display:none"></div>
</div>
    <div class="modal-result" id="refundResult"></div>
    <div class="modal-actions">
      <button class="btn-secondary" onclick="closeModal('refundModal')">Cancel</button>
      <button class="btn-primary" onclick="submitRefund()">💸 Initiate Refund</button>
    </div>
  </div>
</div>

<!-- REASSIGN MODAL -->
<div class="modal-overlay" id="reassignModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('reassignModal')">✕</button>
    <h3>🔄 Reassign Delivery Partner</h3>
    <input type="hidden" id="reassignBillId">
    <input type="hidden" id="reassignOldStaffId">
    <input type="hidden" id="reassignNewStaffId">
    <div class="modal-field">
      <label>Bill ID</label>
      <input type="text" id="reassignBillDisplay" readonly style="background:#f0f0f0">
    </div>
    <div class="modal-field">
      <label>Select New Delivery Partner *</label>
      <div class="staff-list" id="staffList">
        <div class="staff-loading">Loading online staff…</div>
      </div>
      <div class="modal-hint">Only online &amp; active delivery staff shown. Current partner excluded.</div>
    </div>
    <div class="modal-result" id="reassignResult"></div>
    <div class="modal-actions">
      <button class="btn-secondary" onclick="closeModal('reassignModal')">Cancel</button>
      <button class="btn-primary" id="reassignBtn" onclick="submitReassign()" disabled>🔄 Reassign</button>
    </div>
  </div>
</div>

<!-- CANCEL MODAL -->
<div class="modal-overlay" id="cancelModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('cancelModal')">✕</button>
    <h3>❌ Cancel Order</h3>
    <input type="hidden" id="cancelBillId">
    <p style="font-size:.88rem;color:var(--muted);margin-bottom:1rem">
      This will cancel the order, send notifications to the customer &amp; delivery staff, and remove the delivery assignment.
      If the order is paid, use the 💸 Refund button separately to refund the customer.
    </p>
    <div class="modal-field">
      <label>Bill</label>
      <input type="text" id="cancelBillDisplay" readonly style="background:#f0f0f0">
    </div>
    <div class="modal-result" id="cancelResult"></div>
    <div class="modal-actions">
      <button class="btn-secondary" onclick="closeModal('cancelModal')">Go Back</button>
      <button class="btn-danger" onclick="submitCancel()">❌ Confirm Cancel</button>
    </div>
  </div>
</div>

<!-- REPLY MODAL -->
<div class="modal-overlay" id="replyModal">
  <div class="modal">
    <button class="modal-close" onclick="closeModal('replyModal')">✕</button>
    <h3>✏️ Reply to Ticket</h3>
    <form method="post" action="<%= request.getContextPath() %>/staffHelpdesk.jsp">
      <input type="hidden" name="ticketId" id="replyTicketId">
      <div class="modal-field">
        <label>Update Status</label>
        <select name="newStatus" id="replyStatus">
          <option value="OPEN">⏳ OPEN — still reviewing</option>
          <option value="APPROVED">✅ APPROVED — issue resolved</option>
          <option value="REJECTED">❌ REJECTED — cannot action</option>
        </select>
      </div>
      <div class="modal-field">
        <label>Reply Message * <span style="color:var(--muted);font-weight:400;font-size:.73rem">(sent as notification to the ticket raiser)</span></label>
        <textarea name="adminReply" id="replyMessage" rows="4" placeholder="Type your reply…" required></textarea>
      </div>
      <div class="modal-actions">
        <button type="button" class="btn-secondary" onclick="closeModal('replyModal')">Cancel</button>
        <button type="submit" class="btn-primary">✏️ Save &amp; Notify</button>
      </div>
    </form>
  </div>
</div>

<!-- Toast -->
<div class="toast" id="toast"></div>

<script>
const CTX = '<%= request.getContextPath() %>';

/* ── Clock ── */
function updateClock(){
  var n=new Date();
  document.getElementById('clk').textContent=
    n.toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'})+' · '+
    n.toLocaleDateString('en-IN',{day:'2-digit',month:'short'});
}
updateClock(); setInterval(updateClock,1000);

/* ── Tab switching ── */
var currentTab = 'staff';
function switchTab(tab, btn) {
  currentTab = tab;
  document.querySelectorAll('.tab-btn').forEach(function(b){ b.classList.remove('active'); });
  btn.classList.add('active');
  document.getElementById('tabStaff').style.display    = tab === 'staff'    ? 'block' : 'none';
  document.getElementById('tabCustomer').style.display = tab === 'customer' ? 'block' : 'none';
  // reset filters
  document.querySelectorAll('.filter-btn').forEach(function(b){ b.classList.remove('active'); });
  document.querySelector('.filter-btn').classList.add('active');
  document.querySelectorAll('.ticket-row').forEach(function(r){ r.style.display=''; });
  document.getElementById('searchBox').value = '';
}

/* ── Filter (operates on active tab only) ── */
function filterTickets(status, btn) {
  document.querySelectorAll('.filter-btn').forEach(function(b){ b.classList.remove('active'); });
  btn.classList.add('active');
  var panel = document.getElementById(currentTab === 'staff' ? 'tabStaff' : 'tabCustomer');
  panel.querySelectorAll('.ticket-row').forEach(function(row){
    row.style.display = (status === 'ALL' || row.dataset.status === status) ? '' : 'none';
  });
}

/* ── Search (operates on active tab only) ── */
function searchTickets(q) {
  q = q.toLowerCase();
  var panel = document.getElementById(currentTab === 'staff' ? 'tabStaff' : 'tabCustomer');
  panel.querySelectorAll('.ticket-row').forEach(function(row){
    row.style.display = row.dataset.search.includes(q) ? '' : 'none';
  });
}

/* ── Modal helpers ── */
function openModal(id){ document.getElementById(id).classList.add('open'); }
function closeModal(id){
  document.getElementById(id).classList.remove('open');
  ['notifyResult','refundResult','reassignResult','cancelResult'].forEach(function(r){
    var el=document.getElementById(r);
    if(el){el.style.display='none';el.className='modal-result';}
  });
}

/* ── Toast ── */
var toastTimer;
function showToast(msg,type){
  var t=document.getElementById('toast');
  t.textContent=msg; t.className='toast '+type+' show';
  clearTimeout(toastTimer);
  toastTimer=setTimeout(function(){t.className='toast';},3500);
}

/* ── Generic API call ── */
function callAction(params,resultElId,onSuccess){
  fetch(CTX+'/helpdeskAction',{
    method:'POST',
    headers:{'Content-Type':'application/x-www-form-urlencoded'},
    body:new URLSearchParams(params).toString()
  })
  .then(function(r){return r.json();})
  .then(function(data){
    var el=document.getElementById(resultElId);
    if(el){el.textContent=data.message||(data.success?'Done.':'Error.');el.className='modal-result '+(data.success?'success':'error');el.style.display='block';}
    if(data.success){showToast('✅ '+data.message,'success');if(onSuccess)onSuccess();}
    else{showToast('⚠ '+data.message,'error');}
  })
  .catch(function(){
    var el=document.getElementById(resultElId);
    if(el){el.textContent='Network error.';el.className='modal-result error';el.style.display='block';}
    showToast('⚠ Network error.','error');
  });
}

/* ── CALL ── */
function openCallModal(type, name, phone){
  var isCustomer=(type==='customer');
  document.getElementById('callModalTitle').textContent=isCustomer?'📞 Call Customer':'📞 Call Delivery Staff';
  document.getElementById('callIcon').textContent=isCustomer?'👤':'🚚';
  document.getElementById('callPersonName').textContent=name||'—';
  document.getElementById('callPersonPhone').textContent=phone||'—';
  var btn=document.getElementById('callNowBtn');
  btn.href='tel:'+(phone||'').replace(/\s/g,'');
  btn.className=isCustomer?'call-btn-large':'call-btn-large purple';
  btn.textContent=isCustomer?'📞 Call Customer':'📞 Call Staff';
  var box=document.getElementById('callInfoBox');
  box.style.background=isCustomer?'#f0fdf4':'#fdf4ff';
  box.style.border=isCustomer?'1px solid #86efac':'1px solid #d8b4fe';
  box.querySelector('.call-name').style.color=isCustomer?'#14532d':'#581c87';
  box.querySelector('.call-phone').style.color=isCustomer?'#166534':'#6b21a8';
  openModal('callModal');
}

/* ── NOTIFY ── */
function openNotify(target,targetId,billId,name){
  document.getElementById('notifyTarget').value=target;
  document.getElementById('notifyTargetId').value=targetId;
  document.getElementById('notifyBillId').value=billId;
  document.getElementById('notifyRecipientDisplay').value=name+' ('+(target==='customer'?'Customer':'Delivery Staff')+')';
  document.getElementById('notifyTitle').textContent=target==='customer'?'👤 Notify Customer':'🚚 Notify Delivery Staff';
  document.getElementById('notifyMessage').value='';
  openModal('notifyModal');
}
function submitNotify(){
  var target=document.getElementById('notifyTarget').value;
  var id=document.getElementById('notifyTargetId').value;
  var billId=document.getElementById('notifyBillId').value;
  var message=document.getElementById('notifyMessage').value.trim();
  if(!message){showToast('⚠ Please enter a message.','error');return;}
  var params={message:message};
  if(billId)params.billId=billId;
  if(target==='customer'){params.action='notifycustomer';params.customerId=id;}
  else{params.action='notifydelivery';params.staffId=id;}
  callAction(params,'notifyResult',function(){setTimeout(function(){closeModal('notifyModal');},1500);});
}

/* ── REFUND ── */
function openRefund(billId, total, delCharge, customerId, customerName, razorpayId){
    document.getElementById('refundBillId').value = billId || '';
    document.getElementById('refundCustomerId').value = customerId || '';
    document.getElementById('refundRazorpayId').value = razorpayId || '';
    document.getElementById('refundBillDisplay').value = billId ? 'Bill #' + billId : '';
    document.getElementById('refundCustomerDisplay').value = customerName || '—';
    document.getElementById('refundRazorpayDisplay').value = razorpayId || 'N/A (Cash/Wallet order)';
    var maxRefund = parseFloat(total) || 0;
    document.getElementById('refundAmount').value = '';
    document.getElementById('refundAmount').max = maxRefund.toFixed(2);
    document.getElementById('refundMaxHint').textContent = 
        'Max refundable: ₹' + maxRefund.toFixed(2) + 
        ' (items ₹' + (parseFloat(total) - parseFloat(delCharge)).toFixed(2) + 
        ' + delivery ₹' + parseFloat(delCharge).toFixed(2) + ')';
    // Make Bill ID field editable if no order linked
    var billDisplay = document.getElementById('refundBillDisplay');
    if(!billId){
        billDisplay.removeAttribute('readonly');
        billDisplay.style.background = '';
        billDisplay.placeholder = 'Enter Bill ID manually';
    } else {
        billDisplay.setAttribute('readonly', true);
        billDisplay.style.background = '#f0f0f0';
    }
    openModal('refundModal');
}
function submitRefund() {
    var billId = document.getElementById('refundBillId').value.trim();
    if (!billId) {
        var displayVal = document.getElementById('refundBillDisplay').value.trim();
        billId = displayVal.replace('Bill #', '').trim();
    }
    if (!billId) { showToast('⚠ Please enter a Bill ID.', 'error'); return; }

    // ADD THIS VALIDATION:
    var amount = document.getElementById('refundAmount').value.trim();
    if (!amount) { showToast('⚠ Please enter a refund amount.', 'error'); return; }
    if (!validateRefundAmount()) { showToast('⚠ Invalid refund amount.', 'error'); return; }

    var customerId = document.getElementById('refundCustomerId').value;
    var razorpayId = document.getElementById('refundRazorpayId').value;
    var params = { action: 'refund', billId: billId, amount: amount };
    if (customerId) params.customerId = customerId;
    if (razorpayId) params.razorpayPaymentId = razorpayId;

    callAction(params, 'refundResult', function () {
        setTimeout(function () { closeModal('refundModal'); location.reload(); }, 1800);
    });
}
/* ── REASSIGN ── */
function openReassign(billId,oldStaffId){
  document.getElementById('reassignBillId').value=billId;
  document.getElementById('reassignOldStaffId').value=oldStaffId;
  document.getElementById('reassignNewStaffId').value='';
  document.getElementById('reassignBillDisplay').value='Bill #'+billId;
  document.getElementById('reassignBtn').disabled=true;
  openModal('reassignModal');
  loadStaffList(billId);
}
function loadStaffList(billId){
  var list=document.getElementById('staffList');
  list.innerHTML='<div class="staff-loading">⏳ Loading available delivery partners…</div>';
  fetch(CTX+'/helpdeskAction',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:'action=getstaff&billId='+encodeURIComponent(billId)})
  .then(function(r){return r.json();})
  .then(function(data){
    if(!data.success||!data.staff||data.staff.length===0){list.innerHTML='<div class="staff-loading">No available partners online.</div>';return;}
    list.innerHTML='';
    data.staff.forEach(function(s){
      var item=document.createElement('div');item.className='staff-item';item.dataset.id=s.id;
      item.innerHTML='<div class="staff-avatar">'+s.name.charAt(0).toUpperCase()+'</div><div><div class="staff-name">'+s.name+'</div><div class="staff-phone">📞 '+s.phone+'</div></div>';
      item.onclick=function(){list.querySelectorAll('.staff-item').forEach(function(i){i.classList.remove('selected');});item.classList.add('selected');document.getElementById('reassignNewStaffId').value=s.id;document.getElementById('reassignBtn').disabled=false;};
      list.appendChild(item);
    });
  })
  .catch(function(){list.innerHTML='<div class="staff-loading">Network error.</div>';});
}
function submitReassign(){
  var billId=document.getElementById('reassignBillId').value;
  var oldStaffId=document.getElementById('reassignOldStaffId').value;
  var newStaffId=document.getElementById('reassignNewStaffId').value;
  if(!newStaffId){showToast('⚠ Please select a delivery partner.','error');return;}
  var params={action:'reassign',billId:billId,newStaffId:newStaffId};
  if(oldStaffId)params.oldStaffId=oldStaffId;
  callAction(params,'reassignResult',function(){setTimeout(function(){closeModal('reassignModal');location.reload();},1800);});
}

/* ── CANCEL ── */
function openCancel(billId,custName){
  document.getElementById('cancelBillId').value=billId;
  document.getElementById('cancelBillDisplay').value='Bill #'+billId+(custName?' — '+custName:'');
  openModal('cancelModal');
}
function submitCancel(){
  callAction({action:'cancel',billId:document.getElementById('cancelBillId').value},'cancelResult',function(){
    setTimeout(function(){closeModal('cancelModal');location.reload();},1800);
  });
}
function validateRefundAmount() {
    var input = document.getElementById('refundAmount');
    var errEl = document.getElementById('refundAmountError');
    var val   = parseFloat(input.value);
    var max   = parseFloat(input.max);
    
    if (isNaN(val) || val <= 0) {
        errEl.textContent = 'Enter a valid amount greater than ₹0';
        errEl.style.display = 'block';
        return false;
    }
    if (val > max) {
        errEl.textContent = 'Cannot exceed max refundable amount of ₹' + max.toFixed(2);
        errEl.style.display = 'block';
        input.value = max.toFixed(2);
        return false;
    }
    errEl.style.display = 'none';
    return true;
}
/* ── REPLY ── */
function openReply(ticketId,status,existingReply){
  document.getElementById('replyTicketId').value=ticketId;
  document.getElementById('replyStatus').value=status;
  document.getElementById('replyMessage').value=existingReply||'';
  openModal('replyModal');
}

/* Close on backdrop click */
document.querySelectorAll('.modal-overlay').forEach(function(overlay){
  overlay.addEventListener('click',function(e){if(e.target===overlay)closeModal(overlay.id);});
});
</script>
</body>
</html>
