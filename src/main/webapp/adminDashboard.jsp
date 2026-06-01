<%@ page import="java.sql.*" %>
<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="com.sibs.dao.CustomerDAO,com.sibs.dao.ProductDAO,com.sibs.model.Customer,com.sibs.model.Product,java.util.List" %>
<%@ page import="com.sibs.dao.UserDAO" %>
<%@ page import="com.sibs.model.User,com.sibs.dao.LeaveDAO" %>
<%
    if (session.getAttribute("userId") == null) { response.sendRedirect("login.jsp"); return; }
    String role = (String) session.getAttribute("role");
    if (!"admin".equalsIgnoreCase(role)) { response.sendRedirect("login.jsp"); return; }

    String adminName = session.getAttribute("fullName") != null ?
        (String) session.getAttribute("fullName") : "Admin";
    String activeTab = request.getParameter("tab") != null ? request.getParameter("tab") : "dashboard";
    String flashMsg  = request.getParameter("msg");
    String flashErr  = request.getParameter("error");

    UserDAO     userDAO     = new UserDAO();
    CustomerDAO customerDAO = new CustomerDAO();
    ProductDAO  productDAO  = new ProductDAO();

    // ── Staff with status ────────────────────────────────────────────────
    List<java.util.Map<String, Object>> staffWithStatus = new java.util.ArrayList<>();
    try (Connection conn = com.sibs.dao.DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT u.id, u.first_name, u.last_name, u.email, u.phone, u.gender, " +
             "u.username, u.role, u.status, u.wallet_balance, u.created_at, " +
             "COUNT(da.assignment_id) AS active_orders " +
             "FROM users u " +
             "LEFT JOIN delivery_assignments da " +
             "  ON da.delivery_staff_id = u.id AND da.delivery_status NOT IN ('DELIVERED','CANCELLED') " +
             "WHERE u.role IN ('admin', 'staff', 'viewer') " +
             "GROUP BY u.id " +
             "ORDER BY FIELD(u.role, 'admin', 'staff', 'viewer'), u.first_name")) {
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String, Object> staff = new java.util.LinkedHashMap<>();
            staff.put("id", rs.getInt("id"));
            staff.put("first_name", rs.getString("first_name"));
            staff.put("last_name", rs.getString("last_name"));
            staff.put("full_name", rs.getString("first_name") + " " + rs.getString("last_name"));
            staff.put("email", rs.getString("email"));
            staff.put("phone", rs.getString("phone"));
            staff.put("gender", rs.getString("gender"));
            staff.put("username", rs.getString("username"));
            staff.put("role", rs.getString("role"));
            staff.put("status", rs.getString("status") != null ? rs.getString("status") : "OFFLINE");
            staff.put("wallet_balance", rs.getBigDecimal("wallet_balance") != null ? rs.getBigDecimal("wallet_balance") : java.math.BigDecimal.ZERO);
            staff.put("created_at", rs.getTimestamp("created_at"));
            staff.put("active_orders", rs.getInt("active_orders"));
            staffWithStatus.add(staff);
        }
    } catch (Exception e) { e.printStackTrace(); }

    List<User> staffList   = userDAO.getUsersByRole("staff");
    List<User> adminList   = userDAO.getUsersByRole("admin");
    List<User> viewerList  = userDAO.getUsersByRole("viewer");
    List<Customer> customerList = customerDAO.getAllCustomers();
    List<Product> products      = productDAO.getAllProducts();

    int totalStaff     = staffList.size();
    int totalAdmins    = adminList.size();
    int totalCustomers = customerList.size();
    int totalProducts  = products.size();

    List<Product> lowStockList = productDAO.getLowStockProducts();
    int lowStockCount = lowStockList.size();

    // ── Unread notifications ─────────────────────────────────────────────
    int unreadNotifications = 0;
    try (Connection conn = com.sibs.dao.DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT COUNT(*) FROM notifications WHERE user_id=1 AND is_read=0 AND type='DELIVERY_READY'")) {
        ResultSet rs = ps.executeQuery();
        if (rs.next()) unreadNotifications = rs.getInt(1);
    } catch (Exception ignored) {}

    // ── Staff Wallet Transactions ────────────────────────────────────────
    List<java.util.Map<String, Object>> walletTxns = new java.util.ArrayList<>();
    try (Connection conn = com.sibs.dao.DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT swt.txn_id, swt.txn_type, swt.amount, swt.balance_after, " +
             "       swt.note, swt.created_at, swt.reference_id, " +
             "       CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name " +
             "FROM staff_wallet_transactions swt " +
             "JOIN users u ON u.id = swt.staff_id " +
             "WHERE swt.txn_type IN ('COD_DEBIT','DELIVERY_CREDIT','MANUAL_DEBIT','MANUAL_CREDIT') " +
             "ORDER BY swt.created_at DESC LIMIT 100")) {
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String, Object> row = new java.util.LinkedHashMap<>();
            row.put("txn_id",        rs.getInt("txn_id"));
            row.put("staff_name",    rs.getString("staff_name"));
            row.put("txn_type",      rs.getString("txn_type"));
            row.put("amount",        rs.getBigDecimal("amount"));
            row.put("balance_after", rs.getBigDecimal("balance_after"));
            row.put("note",          rs.getString("note"));
            row.put("reference_id",  rs.getObject("reference_id"));
            row.put("created_at",    rs.getTimestamp("created_at"));
            walletTxns.add(row);
        }
    } catch (Exception e) { e.printStackTrace(); }

    // ── Pending / all delivery staff ─────────────────────────────────────
    List<java.util.Map<String, Object>> pendingDeliveryStaff = new java.util.ArrayList<>();
    try (Connection conn = com.sibs.dao.DBConnection.getConnection();
         PreparedStatement ps = conn.prepareStatement(
             "SELECT u.id, u.first_name, u.last_name, u.email, u.phone, u.gender, u.username, " +
             "u.vehicle_number, u.kyc_aadhar_front, u.kyc_aadhar_back, u.kyc_pan_front, u.kyc_pan_back, " +
             "u.kyc_dl, u.kyc_profile_photo, u.status, u.created_at, u.rejection_reason, u.rejection_count, " +
             "u.wallet_balance, " +
             "COUNT(da.assignment_id) AS active_orders " +
             "FROM users u " +
             "LEFT JOIN delivery_assignments da " +
             "  ON da.delivery_staff_id = u.id AND da.delivery_status NOT IN ('DELIVERED','CANCELLED') " +
             "WHERE u.role='delivery_staff' " +
             "GROUP BY u.id " +
             "ORDER BY FIELD(u.status,'PENDING','INACTIVE','BLOCKED','ACTIVE'), u.first_name")) {
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            java.util.Map<String, Object> row = new java.util.LinkedHashMap<>();
            row.put("id",                rs.getInt("id"));
            row.put("first_name",        rs.getString("first_name"));
            row.put("last_name",         rs.getString("last_name"));
            row.put("full_name",         rs.getString("first_name") + " " + rs.getString("last_name"));
            row.put("email",             rs.getString("email"));
            row.put("phone",             rs.getString("phone"));
            row.put("gender",            rs.getString("gender"));
            row.put("username",          rs.getString("username"));
            row.put("vehicle_number",    rs.getString("vehicle_number"));
            row.put("kyc_aadhar_front",  rs.getString("kyc_aadhar_front"));
            row.put("kyc_aadhar_back",   rs.getString("kyc_aadhar_back"));
            row.put("kyc_pan_front",     rs.getString("kyc_pan_front"));
            row.put("kyc_pan_back",      rs.getString("kyc_pan_back"));
            row.put("kyc_dl",            rs.getString("kyc_dl"));
            row.put("kyc_profile_photo", rs.getString("kyc_profile_photo"));
            row.put("status",            rs.getString("status"));
            row.put("created_at",        rs.getTimestamp("created_at"));
            row.put("rejection_reason",  rs.getString("rejection_reason"));
            row.put("rejection_count",   rs.getInt("rejection_count"));
            row.put("wallet_balance",    rs.getBigDecimal("wallet_balance") != null
                                         ? rs.getBigDecimal("wallet_balance") : java.math.BigDecimal.ZERO);
            row.put("active_orders",     rs.getInt("active_orders"));
            pendingDeliveryStaff.add(row);
        }
    } catch (Exception e) { e.printStackTrace(); }

    // ════════════════════════════════════════════════════════════════════
    //  DELIVERY ATTENDANCE DATA  (break_logs table, keyed by staff_id)
    //  Two-table architecture: delivery_staff uses break_logs
    //                          internal staff uses staff_break_logs
    // ════════════════════════════════════════════════════════════════════
    java.util.Map<Integer, java.util.Map<String, Object>> deliveryAttMap = new java.util.LinkedHashMap<>();

    try (java.sql.Connection _ac = com.sibs.dao.DBConnection.getConnection()) {

        // ── Today punch records for every delivery_staff user ─────────────
        try (java.sql.PreparedStatement _ap = _ac.prepareStatement(
                 "SELECT u.id AS staff_id, " +
                 "       da.punch_in, da.punch_out, " +
                 "       COALESCE(da.hours_worked, " +
                 "         ROUND(TIMESTAMPDIFF(SECOND, da.punch_in, " +
                 "               COALESCE(da.punch_out, NOW())) / 3600.0, 2)) AS today_hours, " +
                 "       (da.punch_out IS NULL AND da.punch_in IS NOT NULL) AS is_active " +
                 "FROM users u " +
                 "LEFT JOIN delivery_attendance da " +
                 "       ON da.staff_id = u.id AND da.work_date = CURDATE() " +
                 "WHERE u.role = 'delivery_staff' " +
                 "ORDER BY u.first_name")) {
            java.sql.ResultSet _ar = _ap.executeQuery();
            while (_ar.next()) {
                int sid = _ar.getInt("staff_id");
                java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
                m.put("todayHours",      _ar.getBigDecimal("today_hours") != null
                                         ? _ar.getBigDecimal("today_hours") : java.math.BigDecimal.ZERO);
                m.put("punchIn",         _ar.getTimestamp("punch_in"));
                m.put("punchOut",        _ar.getTimestamp("punch_out"));
                m.put("isActive",        _ar.getInt("is_active") == 1);
                m.put("todayBreakCount", 0);
                m.put("todayBreakMin",   0);
                deliveryAttMap.put(sid, m);
            }
        }

        // ── Today break totals from break_logs (delivery staff table) ─────
        try (java.sql.PreparedStatement _bp = _ac.prepareStatement(
                 "SELECT bl.staff_id, " +
                 "       COUNT(*) AS break_count, " +
                 "       SUM(TIMESTAMPDIFF(MINUTE, bl.break_start, COALESCE(bl.break_end, NOW()))) AS total_break_min " +
                 "FROM break_logs bl " +
                 "WHERE DATE(bl.break_start) = CURDATE() " +
                 "GROUP BY bl.staff_id")) {
            java.sql.ResultSet _br = _bp.executeQuery();
            while (_br.next()) {
                int sid = _br.getInt("staff_id");
                java.util.Map<String, Object> m = deliveryAttMap.computeIfAbsent(
                    sid, k -> new java.util.LinkedHashMap<>());
                m.put("todayBreakCount", _br.getInt("break_count"));
                m.put("todayBreakMin",   _br.getInt("total_break_min"));
            }
        }

    } catch (Exception _ae) {
        _ae.printStackTrace();
    }

    java.text.SimpleDateFormat _tf = new java.text.SimpleDateFormat("hh:mm a");

    // ── Pending KYC count for sidebar badge ──────────────────────────────
    int pendingKyc = 0;
    try (Connection _c = com.sibs.dao.DBConnection.getConnection();
         PreparedStatement _p = _c.prepareStatement(
             "SELECT COUNT(*) FROM users WHERE role='delivery_staff' AND status='PENDING'")) {
        ResultSet _r = _p.executeQuery();
        if (_r.next()) pendingKyc = _r.getInt(1);
    } catch (Exception _e) {}
    
    
    LeaveDAO leaveDAO = new LeaveDAO();
    int pendingLeaveCount = leaveDAO.countPending();
%>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1.0">
<title>BillSync — Admin Dashboard</title>
<style>
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0}
:root{
  --bg:#f4f6f5;--surface:#ffffff;--card:#ffffff;--card2:#e8f5f3;
  --border:#dde8e6;--amber:#f0c040;--gold:#f0c040;--cream:#1a2e2c;
  --muted:#6b8f8b;--text:#1a2e2c;--sw:260px;
  --green:#27a96c;--red:#e05050;--teal:#0a7e74;--purple:#7c5cbf;
  --primary:#0a7e74;--primary-dk:#085c55;--primary-lt:#e8f5f3;
  --accent:#f0c040;--accent-dk:#c9a020;
}
body{font-family:'DM Sans',sans-serif;background:var(--bg);color:var(--text);display:flex;min-height:100vh}

/* ── Sidebar ──────────────────────────────────────────────── */
.sidebar{width:var(--sw);min-height:100vh;background:var(--primary);border-right:1px solid var(--border);
  display:flex;flex-direction:column;position:fixed;top:0;left:0;bottom:0;z-index:100;
  box-shadow:2px 0 16px rgba(10,126,116,0.15)}
.sb-brand{padding:1.4rem 1.2rem;border-bottom:1px solid rgba(255,255,255,0.12);display:flex;align-items:center;gap:.65rem}
.sb-icon{width:38px;height:38px;border-radius:10px;background:var(--accent);display:flex;align-items:center;justify-content:center;font-size:1rem}
.sb-name{font-family:'Playfair Display',serif;font-size:2rem;font-weight:600;color:#ffffff}
.sb-name span{color:var(--accent)}
.sb-user{padding:.9rem 1.1rem;border-bottom:1px solid rgba(255,255,255,0.10);display:flex;align-items:center;gap:.65rem}
.sb-avatar{width:36px;height:36px;border-radius:50%;background:rgba(240,192,64,0.25);border:2px solid rgba(240,192,64,0.5);
  display:flex;align-items:center;justify-content:center;font-size:.9rem;font-weight:700;color:var(--accent);flex-shrink:0}
.sb-uname{font-size:.88rem;font-weight:600;color:#ffffff}
.sb-role{font-size:.68rem;text-transform:uppercase;letter-spacing:.06em;color:rgba(240,192,64,0.85)}
.sb-nav{flex:1;padding:.75rem 0;overflow-y:auto}
.nav-section{margin-bottom:.2rem}
.nav-lbl{font-size:.68rem;font-weight:700;text-transform:uppercase;letter-spacing:.1em;
  color:rgba(255,255,255,0.45);padding:.8rem 1.3rem .3rem}
.nav-a{display:flex;align-items:center;gap:.7rem;padding:.65rem 1.3rem;font-size:.87rem;font-weight:500;
  color:rgba(255,255,255,0.82);text-decoration:none;border-left:3px solid transparent;transition:all .18s;
  cursor:pointer;background:none;border-right:none;border-top:none;border-bottom:none;
  width:100%;text-align:left;font-family:'DM Sans',sans-serif}
.nav-a:hover{color:#fff;background:rgba(255,255,255,0.08)}
.nav-a.active{color:#fff;background:rgba(255,255,255,0.13);border-left-color:var(--accent);font-weight:600}
.ni{font-size:.95rem;width:18px;text-align:center}
.sb-foot{padding:.9rem 1.1rem;border-top:1px solid rgba(255,255,255,0.1);display:flex;flex-direction:column;gap:.5rem}
.btn-out{display:flex;align-items:center;gap:.55rem;width:100%;padding:.6rem .9rem;
  background:rgba(224,80,80,0.12);border:1px solid rgba(224,80,80,0.3);border-radius:8px;color:#ff8a8a;
  font-size:.83rem;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;transition:background .2s}
.btn-out:hover{background:rgba(224,80,80,0.22)}

/* ── Main ─────────────────────────────────────────────────── */
.main{margin-left:var(--sw);flex:1;display:flex;flex-direction:column}
.topbar{background:var(--surface);border-bottom:1px solid var(--border);padding:.75rem 1.8rem;
  display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:50;
  box-shadow:0 1px 4px rgba(10,126,116,0.06);min-height:56px}
.tb-title{font-family:'Playfair Display',serif;font-size:1.2rem;color:var(--text);white-space:nowrap}
.tb-title span{color:var(--accent)}
.tb-right{display:flex;align-items:center;gap:.75rem;flex-shrink:0}
.clock{padding:.28rem .75rem;background:var(--primary-lt);border:1px solid var(--border);border-radius:20px;font-size:.74rem;color:var(--muted);white-space:nowrap}
.admin-chip{padding:.28rem .75rem;background:#fff3cd;border:1px solid var(--accent);border-radius:20px;font-size:.72rem;font-weight:600;color:#8a6000}
.content{padding:1.75rem;flex:1}

/* ── Flash ────────────────────────────────────────────────── */
.flash{padding:.7rem 1rem;border-radius:10px;margin-bottom:1.25rem;font-size:.84rem;display:flex;align-items:center;gap:.55rem}
.flash-ok{background:#d4edda;border:1px solid #b8dfc5;color:#155724}
.flash-err{background:#f8d7da;border:1px solid #f1aeb5;color:#721c24}

/* ── Welcome ──────────────────────────────────────────────── */
.welcome{background:linear-gradient(135deg,var(--primary),var(--primary-dk));border:1px solid var(--border);border-radius:16px;
  padding:1.6rem 1.8rem;display:flex;align-items:center;justify-content:space-between;margin-bottom:1.75rem;
  position:relative;overflow:hidden}
.welcome::before{content:'';position:absolute;top:-40px;right:-40px;width:200px;height:200px;border-radius:50%;background:rgba(240,192,64,0.12)}
.wt h2{font-family:'Playfair Display',serif;font-size:1.5rem;color:#fff;margin-bottom:.25rem}
.wt h2 em{font-style:normal;color:var(--accent)}
.wt p{color:rgba(255,255,255,0.65);font-size:.84rem}
.we{font-size:3rem;position:relative;z-index:1}

/* ── Stats ────────────────────────────────────────────────── */
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(175px,1fr));gap:1.1rem;margin-bottom:1.75rem}
.sc{background:var(--surface);border:1px solid var(--border);border-radius:13px;padding:1.3rem;
  position:relative;overflow:hidden;transition:transform .2s,box-shadow .2s;cursor:default}
.sc.clickable{cursor:pointer}
.sc:hover{transform:translateY(-3px);box-shadow:0 4px 24px rgba(10,126,116,0.12)}
.sc .al{position:absolute;top:0;left:0;right:0;height:3px;border-radius:13px 13px 0 0}
.si{font-size:1.5rem;margin-bottom:.6rem}
.sv{font-family:'Playfair Display',serif;font-size:1.9rem;font-weight:700;color:var(--text)}
.sl{font-size:.76rem;color:var(--muted);margin-top:.15rem}

/* ── Badges ───────────────────────────────────────────────── */
.badge{padding:.2rem .6rem;border-radius:20px;font-size:.69rem;font-weight:600;letter-spacing:.04em;display:inline-block}
.b-admin  {background:#fff3cd;color:#856404;border:1px solid var(--accent)}
.b-staff  {background:#d4edda;color:#155724;border:1px solid #b8dfc5}
.b-viewer {background:#e2e3e5;color:#41464b;border:1px solid #c8cbcf}
.b-active {background:#d4edda;color:#155724;border:1px solid #b8dfc5}
.b-inactive{background:#f8d7da;color:#721c24;border:1px solid #f1aeb5}
.badge-online{background:#e6f5ec;color:#27a96c;border:1px solid #a8d5b8;display:inline-flex;align-items:center;gap:.35rem;padding:.2rem .65rem;border-radius:20px;font-size:.75rem;font-weight:700}
.badge-busy  {background:#e8f0fb;color:#185fa5;border:1px solid #aac4e8;display:inline-flex;align-items:center;gap:.35rem;padding:.2rem .65rem;border-radius:20px;font-size:.75rem;font-weight:700}
.badge-break {background:#fff8e6;color:#d4872a;border:1px solid #e8d4a0;display:inline-flex;align-items:center;gap:.35rem;padding:.2rem .65rem;border-radius:20px;font-size:.75rem;font-weight:700}
.badge-offline{background:#fdf0ee;color:#e05050;border:1px solid #e8b4ad;display:inline-flex;align-items:center;gap:.35rem;padding:.2rem .65rem;border-radius:20px;font-size:.75rem;font-weight:700}

/* ── Notification badge ───────────────────────────────────── */
.notification-badge{background:#e05050;color:#fff;border-radius:20px;padding:.3rem .9rem;font-size:.75rem;font-weight:600;display:inline-flex;align-items:center;gap:.4rem;margin-bottom:1rem}
.notification-badge a{color:#fff;text-decoration:underline}

/* ── Section title ────────────────────────────────────────── */
.st{font-family:'Playfair Display',serif;font-size:1.05rem;color:var(--text);margin-bottom:.9rem;display:flex;align-items:center;gap:.55rem}
.st::after{content:'';flex:1;height:1px;background:var(--border)}

/* ── Table card ───────────────────────────────────────────── */
.tc{background:var(--surface);border:1px solid var(--border);border-radius:13px;overflow:hidden;margin-bottom:1.5rem;
  box-shadow:0 2px 12px rgba(10,126,116,0.08);overflow-x:auto}
.th{padding:1.1rem 1.4rem;display:flex;align-items:center;justify-content:space-between;background:var(--primary-lt);border-bottom:1px solid var(--border)}
.th-t{font-size:.9rem;font-weight:600;color:var(--text)}
.th-r{display:flex;gap:.5rem}
table{width:100%;border-collapse:collapse}
thead tr{background:var(--primary-lt);border-bottom:1px solid var(--border)}
thead th{padding:.7rem 1.1rem;text-align:left;font-size:.68rem;text-transform:uppercase;letter-spacing:.07em;color:var(--primary);font-weight:700}
tbody tr{border-bottom:1px solid var(--border);transition:background .15s}
tbody tr:last-child{border-bottom:none}
tbody tr:hover{background:#f8fffe}
tbody td{padding:.75rem 1.1rem;font-size:.85rem;color:var(--text)}

/* ── Avatar ───────────────────────────────────────────────── */
.av{width:28px;height:28px;border-radius:50%;background:var(--primary-lt);border:1.5px solid var(--border);
  display:inline-flex;align-items:center;justify-content:center;font-size:.72rem;font-weight:700;
  color:var(--primary);margin-right:.45rem;vertical-align:middle}

/* ── Buttons ──────────────────────────────────────────────── */
.btn{padding:.32rem .75rem;border-radius:7px;font-size:.74rem;font-family:'DM Sans',sans-serif;
  font-weight:600;cursor:pointer;border:1px solid transparent;transition:all .2s;text-decoration:none;display:inline-block}
.btn-amber{background:var(--accent);color:var(--text);border:none}
.btn-amber:hover{background:var(--accent-dk);color:#fff}
.btn-green{background:var(--green);color:#fff;border:none}
.btn-green:hover{opacity:.85}
.btn-edit{border-color:var(--border);color:var(--text);background:var(--surface)}
.btn-edit:hover{border-color:var(--accent);color:var(--primary)}
.btn-del{border-color:var(--border);color:var(--text);background:var(--surface)}
.btn-del:hover{border-color:var(--red);color:var(--red)}
.btn-out-sm{background:transparent;border:1px solid var(--border);color:var(--muted);font-size:.74rem;
  padding:.32rem .75rem;border-radius:7px;cursor:pointer;font-family:'DM Sans',sans-serif;transition:all .2s}
.btn-out-sm:hover{border-color:var(--primary);color:var(--primary)}

/* ── Panes ────────────────────────────────────────────────── */
.pane{display:none}
.pane.active{display:block}

/* ── Filter bar ───────────────────────────────────────────── */
.filter-bar{display:flex;gap:.75rem;flex-wrap:wrap;align-items:center;margin-bottom:1.1rem;
  padding:1rem 1.3rem;border-bottom:1px solid var(--border);background:var(--primary-lt)}
.search-wrap{position:relative;flex:1;min-width:200px}
.search-wrap input{width:100%;padding:.55rem 1rem .55rem 2.2rem;background:#fff;border:1.5px solid var(--border);
  border-radius:9px;color:var(--text);font-family:'DM Sans',sans-serif;font-size:.88rem;outline:none;transition:border-color .2s}
.search-wrap input:focus{border-color:var(--primary)}
.search-wrap input::placeholder{color:var(--muted)}
.s-ico{position:absolute;left:.7rem;top:50%;transform:translateY(-50%);color:var(--muted);font-size:.9rem;pointer-events:none}

/* ── Category badges ──────────────────────────────────────── */
.cat-badge{padding:.18rem .55rem;border-radius:5px;font-size:.68rem;font-weight:700;letter-spacing:.05em;text-transform:uppercase}
.cat-Fruits    {background:#ffe5cc;color:#7a3500}
.cat-Vegetables{background:#d4edda;color:#155724}
.cat-Non-Veg   {background:#f8d7da;color:#721c24}
.cat-Milk      {background:#d1ecf1;color:#0c5460}
.price-text{color:var(--primary-dk);font-weight:700}

/* ── KYC docs ─────────────────────────────────────────────── */
.kyc-doc-frame img{width:100%;height:160px;object-fit:cover;border-radius:8px;cursor:pointer;transition:opacity .2s;border:1px solid var(--border);display:block}
.kyc-doc-frame img:hover{opacity:.88}
.kyc-doc-missing{height:100px;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:.4rem;
  color:var(--muted);font-size:.8rem;background:var(--bg);border-radius:8px;border:1.5px dashed var(--border)}

/* ── Modals ───────────────────────────────────────────────── */
.modal{display:none;position:fixed;inset:0;z-index:999;background:rgba(10,30,28,0.5);align-items:center;justify-content:center;padding:1rem}
.modal.open{display:flex}
.modal-box{background:var(--surface);border:1px solid var(--border);border-radius:16px;padding:2rem;width:100%;max-width:460px;
  animation:pop .3s ease;box-shadow:0 24px 64px rgba(10,126,116,0.15)}
@keyframes pop{from{opacity:0;transform:scale(.95)}to{opacity:1;transform:scale(1)}}
.modal-title{font-family:'Playfair Display',serif;font-size:1.3rem;color:var(--text);margin-bottom:1.4rem}
.fg{display:flex;flex-direction:column;gap:.4rem;margin-bottom:1rem}
.fl{font-size:.73rem;font-weight:600;text-transform:uppercase;letter-spacing:.07em;color:var(--muted)}
.fi,.fs{width:100%;padding:.72rem .9rem;background:var(--bg);border:1.5px solid var(--border);border-radius:8px;
  color:var(--text);font-family:'DM Sans',sans-serif;font-size:.87rem;outline:none;transition:border-color .2s}
.fi:focus,.fs:focus{border-color:var(--primary);box-shadow:0 0 0 3px rgba(10,126,116,0.1)}
.form-grid-2{display:grid;grid-template-columns:1fr 1fr;gap:.9rem}
.full{grid-column:1/-1}
.modal-actions{display:flex;gap:.65rem;margin-top:1.5rem}
.modal-actions .btn{flex:1;padding:.75rem;text-align:center}
.confirm-box{max-width:380px}
.confirm-icon{font-size:2.5rem;margin-bottom:.75rem;display:block}
.confirm-msg{color:var(--muted);font-size:.88rem;line-height:1.7;margin-bottom:1.5rem}

/* ── Wallet txn table ─────────────────────────────────────── */
#pane-walletTxns table{min-width:900px}
#pane-walletTxns td:nth-child(7){max-width:180px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
#pane-walletTxns th:last-child,
#pane-walletTxns td:last-child{white-space:nowrap}


/* ── Notification Bell ─────────────────────────────────────────── */
.bell-btn{position:relative;width:38px;height:38px;border-radius:50%;border:1.5px solid var(--border);
  background:var(--surface);cursor:pointer;display:flex;align-items:center;justify-content:center;
  font-size:1.05rem;transition:border-color .2s,background .2s;flex-shrink:0}
.bell-btn:hover{border-color:var(--primary);background:var(--primary-lt)}
.bell-dot{position:absolute;top:4px;right:4px;width:8px;height:8px;border-radius:50%;
  background:var(--red);border:2px solid #fff;display:none}
.bell-dot.show{display:block}
.bell-count{position:absolute;top:-3px;right:-3px;background:var(--red);color:#fff;
  border-radius:20px;font-size:.6rem;font-weight:700;padding:.05rem .3rem;
  min-width:16px;text-align:center;border:1.5px solid #fff;display:none}
.bell-count.show{display:block}

/* ── Dropdown panel ────────────────────────────────────────────── */
.notif-panel{
    position:fixed;top:56px;right:16px;width:360px;max-height:520px;
    background:var(--surface);border:1px solid var(--border);border-radius:14px;
    box-shadow:0 8px 32px rgba(10,126,116,0.15);
    z-index:9999;
    display:none;flex-direction:column;
    animation:notifPop .2s ease
}
.notif-panel.open{display:flex}
@keyframes notifPop{from{opacity:0;transform:translateY(-6px)}to{opacity:1;transform:none}}

.notif-header{padding:.85rem 1.1rem;border-bottom:1px solid var(--border);
  display:flex;align-items:center;justify-content:space-between;
  background:var(--primary-lt);flex-shrink:0}
.notif-header-title{font-weight:700;font-size:.9rem;color:var(--text)}
.notif-mark-read{font-size:.74rem;color:var(--primary);cursor:pointer;font-weight:600;
  background:none;border:none;font-family:'DM Sans',sans-serif;padding:.2rem .5rem;
  border-radius:6px;transition:background .2s}
.notif-mark-read:hover{background:rgba(10,126,116,.1)}
.notif-list{
    flex:1;overflow-y:auto;padding:.4rem 0;
    position:relative;z-index:1;
    pointer-events:auto;
}
.notif-item{
    display:flex;gap:.65rem;padding:.65rem 1.1rem;
    cursor:pointer !important;
    transition:background .15s;border-bottom:1px solid var(--border)
}
.notif-item:last-child{border-bottom:none}
.notif-item.unread{background:rgba(10,126,116,.04)}
.notif-item:hover{background:var(--primary-lt)}
.notif-icon{width:34px;height:34px;border-radius:50%;flex-shrink:0;
  display:flex;align-items:center;justify-content:center;font-size:1rem}
.notif-body{flex:1;min-width:0}
.notif-title{font-size:.82rem;font-weight:600;color:var(--text);
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.notif-sub{font-size:.73rem;color:var(--muted);margin-top:.15rem;
  white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.notif-time{font-size:.67rem;color:var(--muted);margin-top:.2rem}
.notif-unread-dot{width:7px;height:7px;border-radius:50%;background:var(--primary);
  flex-shrink:0;margin-top:4px}

.notif-empty{padding:2rem;text-align:center;color:var(--muted);font-size:.85rem}

/* ════════════════════════════════════════════════════════════
   DELIVERY ATTENDANCE STYLES
   ════════════════════════════════════════════════════════════ */

/* Hours bar */
.ds-hours-bar-wrap{background:#eaf0ef;border-radius:6px;height:7px;overflow:hidden;width:72px;display:inline-block;vertical-align:middle}
.ds-hours-bar{height:100%;border-radius:6px;background:var(--primary);transition:width .4s}

/* Status chips */
.ds-att-chip{display:inline-flex;align-items:center;gap:.3rem;padding:.18rem .55rem;border-radius:20px;font-size:.72rem;font-weight:600;white-space:nowrap}
.ds-att-chip.active{background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30}
.ds-att-chip.done  {background:#e8f0fb;border:1px solid #aac4e8;color:#185fa5}
.ds-att-chip.absent{background:#f8f8f8;border:1px solid var(--border);color:var(--muted)}

/* Break pill */
.break-mini{display:inline-flex;align-items:center;gap:.25rem;background:#fff8e6;border:1px solid #f0d080;
  color:#7a5400;border-radius:12px;padding:.12rem .45rem;font-size:.7rem;font-weight:600}

/* 7-day history drawer */
.ds-history-row{background:var(--primary-lt);display:none}
.ds-history-row.open{display:table-row}
.ds-history-inner{padding:1rem 1.2rem}
.ds-history-title{font-size:.78rem;font-weight:700;color:var(--primary);margin-bottom:.65rem}
.ds-week-table{width:100%;border-collapse:collapse;font-size:.8rem}
.ds-week-table th{padding:.45rem .8rem;background:rgba(10,126,116,0.1);color:var(--primary);
  font-size:.67rem;text-transform:uppercase;letter-spacing:.07em;font-weight:700;text-align:left}
.ds-week-table td{padding:.55rem .8rem;border-bottom:1px solid var(--border);vertical-align:middle}
.ds-week-table tr:last-child td{border-bottom:none}
.ds-week-table tr:hover td{background:rgba(10,126,116,0.04)}

/* Expand button */
.expand-btn{background:none;border:1.5px solid var(--border);border-radius:6px;padding:.22rem .55rem;
  font-size:.72rem;cursor:pointer;font-family:'DM Sans',sans-serif;color:var(--muted);transition:all .2s}
.expand-btn:hover{border-color:var(--primary);color:var(--primary)}
.expand-btn.open{border-color:var(--primary);color:var(--primary);background:var(--primary-lt)}

/* Partners table min-width */
#partners-table{min-width:1050px}
</style>
</head>
<body>

<!-- ═══════════════════ SIDEBAR ═══════════════════ -->
<aside class="sidebar">
  <div class="sb-brand">
    <div class="sb-icon">🧾</div>
    <div class="sb-name">Bill<span>Sync</span></div>
  </div>

  <div class="sb-user">
    <div class="sb-avatar"><%= adminName.substring(0,1).toUpperCase() %></div>
    <div>
      <div class="sb-uname"><%= adminName %></div>
      <div class="sb-role">Administrator</div>
    </div>
  </div>

  <nav class="sb-nav">
    <div class="nav-section">
      <div class="nav-lbl">Overview</div>
      <button class="nav-a <%= "dashboard".equals(activeTab)?"active":"" %>" onclick="switchTab('dashboard',this)">
        <span class="ni">📊</span>Dashboard
      </button>
    </div>

    <div class="nav-section">
      <div class="nav-lbl">People</div>
      <button class="nav-a <%= "staff".equals(activeTab)?"active":"" %>" onclick="switchTab('staff',this)">
        <span class="ni">👔</span>Staff Members
      </button>
      <button class="nav-a" onclick="switchTab('staffAttendance',this)">
        <span class="ni">🕐</span>Staff Attendance
      </button>
      <button class="nav-a" onclick="switchTab('shiftManagement',this)">
        <span class="ni">📅</span>Shift Management
      </button>
      <button class="nav-a <%= "customers".equals(activeTab)?"active":"" %>" onclick="switchTab('customers',this)">
        <span class="ni">🛒</span>Customers
      </button>
    </div>

    <div class="nav-section">
      <div class="nav-lbl">Inventory</div>
      <button class="nav-a <%= "products".equals(activeTab)?"active":"" %>" onclick="switchTab('products',this)">
        <span class="ni">📦</span>All Products
      </button>
      <button class="nav-a <%= "restock".equals(activeTab)?"active":"" %>" onclick="switchTab('restock',this)">
        <span class="ni">⚠️</span>Restock Alerts
        <% if (lowStockCount > 0) { %>
        <span style="margin-left:auto;background:var(--red);color:#fff;font-size:.65rem;
          font-weight:700;padding:.1rem .45rem;border-radius:20px"><%= lowStockCount %></span>
        <% } %>
      </button>
      <a class="nav-a" href="addProduct.jsp"><span class="ni">➕</span>Add Product</a>
      <a class="nav-a" href="viewProducts.jsp"><span class="ni">🗂️</span>Full Inventory</a>
    </div>

    <div class="nav-section">
      <div class="nav-lbl">Orders &amp; Delivery</div>
   <a class="nav-a" href="billing?action=list" id="bills-nav-link">
    <span class="ni">📦</span>Orders / Bills
    <span id="bill-alert-badge"
        style="display:none;margin-left:auto;background:var(--red);color:#fff;
               font-size:.65rem;font-weight:700;padding:.1rem .45rem;border-radius:20px">
    </span>
</a>
      <button class="nav-a <%= "managePartners".equals(activeTab)?"active":"" %>" onclick="switchTab('managePartners',this)">
        <span class="ni">👥</span>Manage Partners
      </button>
      <button class="nav-a <%= "walletTxns".equals(activeTab)?"active":"" %>" onclick="switchTab('walletTxns',this)">
        <span class="ni">💳</span>Wallet Transactions
      </button>
      <button class="nav-a <%= "deliveryApprovals".equals(activeTab)?"active":"" %>"
        onclick="switchTab('deliveryApprovals',this)">
        <span class="ni">📋</span>Staff Approvals
        <% if (pendingKyc > 0) { %>
        <span style="margin-left:auto;background:var(--red);color:#fff;font-size:.65rem;
          font-weight:700;padding:.1rem .45rem;border-radius:20px"><%= pendingKyc %></span>
        <% } %>
      </button>
         <button class="nav-a" onclick="switchTab('leaveManagement',this)">
        <span class="ni">🗓️</span>Leave Requests
        <% if (pendingLeaveCount > 0) { %>
        <span style="margin-left:auto;background:var(--amber);color:#3d2a00;
          font-size:.65rem;font-weight:700;padding:.1rem .45rem;border-radius:20px">
          <%= pendingLeaveCount %>
        </span>
        <% } %>
      </button>
    </div>

    <div class="nav-section">
      <div class="nav-lbl">Administration</div>
      <a class="nav-a" href="addUser.jsp"><span class="ni">👤</span>Add New User</a>
      <a class="nav-a" href="adminRegister.jsp"><span class="ni">🛡️</span>Add Admin</a>
     
    </div>
  </nav>

  <div class="sb-foot">
    <a class="nav-a" href="profile.jsp"><span class="ni">👤</span>My Profile</a>
    <a class="btn-out" href="LogoutServlet">🚪 Sign Out</a>
  </div>
</aside>

<!-- ═══════════════════ MAIN ═══════════════════ -->
<div class="main">
  <div class="topbar">
    <div class="tb-title">Bill<span>Sync</span> — Admin Panel</div>
 <div class="tb-right">
  <div class="clock" id="clk"></div>

  <%-- ── Notification Bell ── --%>
  <div style="position:relative">
    <button class="bell-btn" id="notif-bell-btn" title="Notifications"
            onclick="toggleNotifPanel(event)">
      🔔
      <span class="bell-count" id="bell-count"></span>
    </button>

    <%-- Dropdown --%>
    <div class="notif-panel" id="notif-panel">
      <div class="notif-header">
        <span class="notif-header-title">🔔 Notifications <span id="notif-unread-label" style="color:var(--primary);font-size:.78rem"></span></span>
        <button class="notif-mark-read" onclick="markAllRead()">Mark all read</button>
      </div>
      <div class="notif-list" id="notif-list">
        <div class="notif-empty">Loading…</div>
      </div>
    </div>
  </div>
  <%-- ── End Bell ── --%>

  <div class="admin-chip">🛡️ ADMIN</div>
</div>

  </div>

  <div class="content">
    <% if (flashMsg != null) { %><div class="flash flash-ok">✅ <%= flashMsg %></div><% } %>
    <% if (flashErr != null) { %><div class="flash flash-err">⚠️ <%= flashErr %></div><% } %>

    <% if (unreadNotifications > 0) { %>
    <div class="notification-badge">
      🔔 <%= unreadNotifications %> staff member(s) ready for next delivery
      <a href="<%= request.getContextPath() %>/admin/notifications">View →</a>
    </div>
    <% } %>

    <!-- ─── PANE: Dashboard ─── -->
    <div id="pane-dashboard" class="pane <%= "dashboard".equals(activeTab)?"active":"" %>">
      <div class="welcome">
        <div class="wt">
          <h2>Welcome back, <em><%= adminName %></em>!</h2>
          <p>Full administrative control — manage users, inventory &amp; delivery partners.</p>
        </div>
        <div class="we">🛡️</div>
      </div>

      <div class="stats">
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--amber),var(--gold))"></div>
          <div class="si">👔</div><div class="sv"><%= totalStaff %></div><div class="sl">Staff Members</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--teal),#80d4c0)"></div>
          <div class="si">🛒</div><div class="sv"><%= totalCustomers %></div><div class="sl">Customers</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--purple),#c0a0e8)"></div>
          <div class="si">🛡️</div><div class="sv"><%= totalAdmins %></div><div class="sl">Administrators</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,var(--green),#80e0a0)"></div>
          <div class="si">📦</div><div class="sv"><%= totalProducts %></div><div class="sl">Total Products</div>
        </div>
        <div class="sc clickable" onclick="switchTab('restock',null)">
          <div class="al" style="background:<%= lowStockCount > 0 ? "#e05c7a" : "#008080" %>"></div>
          <div class="si">⚠️</div>
          <div class="sv" style="color:<%= lowStockCount > 0 ? "#e05c7a" : "#008080" %>;font-weight:800;">
            <%= lowStockCount %>
          </div>
          <div class="sl">Low Stock Alerts</div>
        </div>
        <%
          // Delivery partner quick stats
          long activePartners = pendingDeliveryStaff.stream()
            .filter(d -> "ACTIVE".equals(d.get("status"))).count();
          long pendingApps = pendingDeliveryStaff.stream()
            .filter(d -> "PENDING".equals(d.get("status"))).count();
          long onlineToday = deliveryAttMap.values().stream()
            .filter(m -> m.get("punchIn") != null).count();
        %>
        <div class="sc clickable" onclick="switchTab('managePartners',null)">
          <div class="al" style="background:linear-gradient(90deg,#0a7e74,#27a96c)"></div>
          <div class="si">🛵</div><div class="sv"><%= activePartners %></div>
          <div class="sl">Active Partners</div>
        </div>
        <div class="sc">
          <div class="al" style="background:linear-gradient(90deg,#27a96c,#80e0a0)"></div>
          <div class="si">⏱</div><div class="sv"><%= onlineToday %></div>
          <div class="sl">Punched In Today</div>
        </div>
      </div>
    </div>
<div id="pane-leaveManagement" class="pane">

      <!-- header -->
      <div style="display:flex;align-items:center;justify-content:space-between;
                  flex-wrap:wrap;gap:.75rem;margin-bottom:1.3rem">
        <div class="st" style="margin:0">🗓️ Leave Requests</div>
        <div style="display:flex;gap:.5rem;align-items:center">
          <select id="admin-leave-status-filter" onchange="adminFilterLeaves()"
            style="padding:.45rem .9rem;border:1.5px solid var(--border);border-radius:9px;
                   font-family:'DM Sans',sans-serif;font-size:.83rem;
                   background:#fff;color:var(--text);outline:none">
            <option value="">All Statuses</option>
            <option value="PENDING">⏳ Pending</option>
            <option value="APPROVED">✅ Approved</option>
            <option value="REJECTED">❌ Rejected</option>
          </select>
          <input type="text" id="admin-leave-search" placeholder="Search staff…"
            oninput="adminFilterLeaves()"
            style="padding:.45rem .9rem;border:1.5px solid var(--border);border-radius:9px;
                   font-family:'DM Sans',sans-serif;font-size:.83rem;outline:none;
                   background:#fff;color:var(--text);min-width:180px">
          <button class="btn-out-sm" onclick="loadAdminLeaves()">🔄 Refresh</button>
        </div>
      </div>

      <!-- Summary stat cards -->
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));
                  gap:.85rem;margin-bottom:1.4rem" id="admin-leave-stats"></div>

      <!-- Table -->
      <div class="tc">
        <div class="th">
          <div class="th-t">📋 All Staff Leave Requests</div>
          <div id="admin-leave-count" style="font-size:.75rem;color:var(--muted)">Loading…</div>
        </div>
        <div style="overflow-x:auto">
          <table id="admin-leave-table">
            <thead>
              <tr>
                <th>#</th>
                <th>Staff</th>
                <th>Leave Type</th>
                <th>From</th>
                <th>To</th>
                <th>Days</th>
                <th>Reason</th>
                <th>Applied On</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody id="admin-leave-body">
              <tr>
                <td colspan="10" style="text-align:center;padding:2rem;color:var(--muted)">
                  Loading…
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

    </div>
    <!-- ─── PANE: Staff ─── -->
    <div id="pane-staff" class="pane <%= "staff".equals(activeTab)?"active":"" %>">
      <div class="tc">
        <div class="th">
          <div class="th-t">👔 Staff &amp; Admin Accounts</div>
          <div class="th-r">
            <a href="addUser.jsp" class="btn btn-out-sm">+ Add Staff</a>
            <a href="adminRegister.jsp" class="btn btn-amber">+ Add Admin</a>
          </div>
        </div>
        <table>
          <thead>
            <tr>
              <th>Name</th><th>Username</th><th>Phone</th><th>Role</th>
              <th>Status</th><th>Wallet</th><th>Active Orders</th><th>Actions</th>
            </tr>
          </thead>
          <tbody>
            <% for (java.util.Map<String, Object> staff : staffWithStatus) { %>
            <tr>
              <td>
                <span class="av"><%= staff.get("first_name").toString().substring(0,1).toUpperCase() %></span>
                <%= staff.get("full_name") %>
              </td>
              <td><%= staff.get("username") %></td>
              <td><%= staff.get("phone") != null ? staff.get("phone") : "-" %></td>
              <td><span class="badge b-<%= staff.get("role") %>"><%= staff.get("role").toString().toUpperCase() %></span></td>
              <td>
                <%
                  String stat = (String) staff.get("status");
                  if ("BREAK".equalsIgnoreCase(stat)) {
                %><span class="badge badge-break">⏸ Break</span><%
                  } else if ("OFFLINE".equalsIgnoreCase(stat)) {
                %><span class="badge badge-offline">🔴 Offline</span><%
                  } else if ((Integer) staff.get("active_orders") > 0) {
                %><span class="badge badge-busy">📦 Busy</span><%
                  } else if ("ONLINE".equalsIgnoreCase(stat) || "active".equalsIgnoreCase(stat)) {
                	  %><span class="badge badge-online">🟢 Online</span><%
                	  } else {
                	  %><span class="badge badge-offline">🔴 Offline</span><%
                	  }
                %>
              </td>
              <td>₹<%= ((java.math.BigDecimal) staff.get("wallet_balance")).toPlainString() %></td>
              <td><%= staff.get("active_orders") %></td>
              <td style="display:flex;gap:.4rem;padding:.75rem 1.1rem">
                <button class="btn btn-edit"
                  onclick="openEditUser(
                    <%= staff.get("id") %>,
                    '<%= staff.get("first_name") %>',
                    '<%= staff.get("last_name") %>',
                    '<%= staff.get("email") %>',
                    '<%= staff.get("gender") != null ? staff.get("gender") : "" %>',
                    '<%= staff.get("phone") != null ? staff.get("phone") : "" %>',
                    '<%= staff.get("role") %>',
                    '<%= staff.get("status") %>'
                  )">✏️ Edit</button>
                <button class="btn btn-del"
                  onclick="confirmDelete('user',<%= staff.get("id") %>,'<%= staff.get("full_name") %>')">🗑️</button>
              </td>
            </tr>
            <% } %>
            <% if (staffWithStatus.isEmpty()) { %>
            <tr><td colspan="8" style="text-align:center;padding:2rem;color:var(--muted)">No staff found.</td></tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ─── PANE: Customers ─── -->
    <div id="pane-customers" class="pane <%= "customers".equals(activeTab)?"active":"" %>">
      <div class="tc">
        <div class="th"><div class="th-t">🛒 Customer Accounts</div></div>
        <table>
          <thead>
            <tr>
              <th>Name</th><th>Email</th><th>Phone</th><th>Gender</th>
              <th>Address</th><th>Status</th><th>Joined</th><th>Actions</th>
            </tr>
          </thead>
          <tbody>
            <% for (Customer c : customerList) { %>
            <tr>
              <td>
                <span class="av"><%= c.getFirstName().substring(0,1).toUpperCase() %></span>
                <%= c.getFullName() %>
              </td>
              <td><%= c.getEmail() != null ? c.getEmail() : "-" %></td>
              <td><%= c.getPhone() != null ? c.getPhone() : "-" %></td>
              <td><%= c.getGender() != null ? c.getGender() : "-" %></td>
              <td><%= c.getAddress() != null ? (c.getAddress().length() > 30 ? c.getAddress().substring(0,30)+"..." : c.getAddress()) : "-" %></td>
              <td><span class="badge <%= c.isActive()?"b-active":"b-inactive" %>"><%= c.getStatus().toUpperCase() %></span></td>
              <td><%= c.getCreatedAt() != null ? c.getCreatedAt().toString().substring(0,10) : "-" %></td>
              <td style="display:flex;gap:.4rem;padding:.75rem 1.1rem">
                <button class="btn btn-edit"
                  onclick="openEditCustomer(
                    <%= c.getId() %>,'<%= c.getFirstName() %>','<%= c.getLastName() %>',
                    '<%= c.getEmail()!=null?c.getEmail():"" %>','<%= c.getPhone()!=null?c.getPhone():"" %>',
                    '<%= c.getGender()!=null?c.getGender():"" %>','<%= c.getStatus() %>'
                  )">✏️ Edit</button>
                <button class="btn btn-del"
                  onclick="confirmDelete('customer',<%= c.getId() %>,'<%= c.getFullName() %>')">🗑️</button>
              </td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ─── PANE: Products ─── -->
    <div id="pane-products" class="pane <%= "products".equals(activeTab)?"active":"" %>">
      <div class="tc">
        <div class="th">
          <div class="th-t">📦 Product Inventory</div>
          <div class="th-r">
            <a href="addProduct.jsp" class="btn btn-amber">➕ Add Product</a>
            <a href="viewProducts.jsp" class="btn btn-out-sm">🗂️ Full View</a>
          </div>
        </div>
        <div class="filter-bar">
          <div class="search-wrap">
            <span class="s-ico">🔍</span>
            <input type="text" id="prodSearch" placeholder="Search product..." onkeyup="filterProducts()">
          </div>
        </div>
        <table id="prodTable">
          <thead>
            <tr><th>Product Name</th><th>Category</th><th>Price</th><th>Stock</th><th>Unit</th><th>Actions</th></tr>
          </thead>
          <tbody>
            <% for (Product p : products) { %>
            <tr class="product-row" data-category="<%= p.getCategory() %>">
              <td class="p-name" style="font-weight:600"><%= p.getProductName() %></td>
              <td><span class="cat-badge cat-<%= p.getCategory().replace(" ","-") %>"><%= p.getCategory() %></span></td>
              <td class="price-text">₹<%= p.getPrice() %></td>
              <td style="color:<%= p.getQuantity()<=5?"var(--red)":p.getQuantity()<=15?"var(--amber)":"var(--green)" %>;font-weight:600">
                <%= p.getQuantity() %>
              </td>
              <td><%= p.getUnit() %></td>
              <td style="display:flex;gap:.4rem;padding:.75rem 1.1rem">
                <a href="ProductServlet?action=edit&id=<%= p.getId() %>" class="btn btn-edit">✏️ Edit</a>
                <a href="ProductServlet?action=delete&id=<%= p.getId() %>" class="btn btn-del"
                   onclick="return confirm('Delete <%= p.getProductName() %>?')">🗑️</a>
              </td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ─── PANE: Restock ─── -->
    <div id="pane-restock" class="pane <%= "restock".equals(activeTab)?"active":"" %>">
      <div class="st">⚠️ Low Stock — Restock Required</div>
      <div class="tc">
        <table>
          <thead>
            <tr><th>Product</th><th>Category</th><th>Stock</th><th>Unit</th><th>Price</th><th>Action</th></tr>
          </thead>
          <tbody>
            <% if (lowStockList != null && !lowStockList.isEmpty()) {
               for (Product p : lowStockList) { %>
               <tr>
                 <td style="font-weight:700"><%= p.getProductName() %></td>
                 <td><%= p.getCategory() %></td>
                 <td style="color:var(--red);font-weight:bold"><%= p.getQuantity() %></td>
                 <td><%= p.getUnit() %></td>
                 <td>₹<%= p.getPrice() %></td>
                 <td><a href="editProduct.jsp?id=<%= p.getId() %>" class="btn btn-green">➕ Restock</a></td>
               </tr>
            <% } } else { %>
               <tr><td colspan="6" style="text-align:center;padding:2rem">✅ All stock levels are healthy!</td></tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ═══════════════════════════════════════════════════════════════
         PANE: Manage Partners  (with today's hours + break + 7-day)
         Uses: delivery_attendance, break_logs (delivery_staff.id FK)
               Servlet: DeliveryAttendanceServlet
         ═══════════════════════════════════════════════════════════════ -->
    <div id="pane-managePartners" class="pane <%= "managePartners".equals(activeTab)?"active":"" %>">
      <div class="st">🛵 Manage Delivery Partners</div>

      <div style="display:flex;gap:.75rem;flex-wrap:wrap;align-items:center;margin-bottom:1rem">
        <div class="search-wrap" style="max-width:280px">
          <span class="s-ico">🔍</span>
          <input type="text" id="partnerSearch" placeholder="Search partner…" onkeyup="filterPartners()">
        </div>
        <select id="partnerStatusFilter" onchange="filterPartners()"
          style="padding:.5rem .9rem;border:1.5px solid var(--border);border-radius:9px;
                 font-family:'DM Sans',sans-serif;font-size:.85rem;background:#fff;color:var(--text);outline:none">
          <option value="">All Statuses</option>
          <option value="ACTIVE">Active</option>
          <option value="PENDING">Pending</option>
          <option value="INACTIVE">Inactive</option>
          <option value="BLOCKED">Blocked</option>
        </select>
      </div>

      <div class="tc">
        <div class="th">
          <div class="th-t">Delivery Partner Roster &amp; Today's Attendance</div>
          <div class="th-r">
            <span style="font-size:.75rem;color:var(--muted)">Auto-refreshes every 2 min</span>
          </div>
        </div>

        <table id="partners-table">
          <thead>
            <tr>
              <th>Partner</th>
              <th>Online Status</th>
              <th>Today's Hours</th>
              <th>Breaks Today</th>
              <th>Punch In / Out</th>
              <th>Wallet</th>
              <th>Active Orders</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>

          <%
            boolean anyPartnerShown = false;
            for (java.util.Map<String, Object> ds : pendingDeliveryStaff) {
              int dsId       = (Integer) ds.get("id");
              String dsName  = ds.get("full_name") != null ? (String) ds.get("full_name") : "—";
              String dsStatus = ds.get("status") != null ? (String) ds.get("status") : "OFFLINE";

              // Attendance data
              java.util.Map<String, Object> att = deliveryAttMap.get(dsId);
              java.math.BigDecimal todayHrs = att != null && att.get("todayHours") != null
                                              ? (java.math.BigDecimal) att.get("todayHours")
                                              : java.math.BigDecimal.ZERO;
              int breakCount = att != null ? (Integer) att.get("todayBreakCount") : 0;
              int breakMin   = att != null ? (Integer) att.get("todayBreakMin")   : 0;
              boolean isActive = att != null && Boolean.TRUE.equals(att.get("isActive"));
              java.sql.Timestamp pIn  = att != null ? (java.sql.Timestamp) att.get("punchIn")  : null;
              java.sql.Timestamp pOut = att != null ? (java.sql.Timestamp) att.get("punchOut") : null;

              double hrsDouble = todayHrs.doubleValue();
              int    barPct    = (int) Math.min(100, hrsDouble / 8.0 * 100);
              String barColor  = barPct >= 80 ? "var(--green)" : barPct >= 50 ? "var(--amber)" : "var(--primary)";

              anyPartnerShown = true;
          %>
          <tr id="partner-row-<%= dsId %>"
              class="partner-row"
              data-name="<%= dsName.toLowerCase() %>"
              data-status="<%= dsStatus %>">

            <%-- Partner name + phone --%>
            <td>
              <div style="display:flex;align-items:center;gap:.5rem">
                <span class="av"><%= dsName.substring(0,1).toUpperCase() %></span>
                <div>
                  <div style="font-weight:600;font-size:.85rem"><%= dsName %></div>
                  <div style="font-size:.72rem;color:var(--muted)">
                    <%= ds.get("phone") != null ? ds.get("phone") : "" %>
                  </div>
                </div>
              </div>
            </td>

            <%-- Online status badge --%>
            <td>
              <%
                if ("ACTIVE".equals(dsStatus)) {
                  // Check live attendance state for a more granular online badge
                  if (isActive) {
              %><span class="badge badge-online">🟢 Online</span><%
                  } else if (pIn != null) {
              %><span class="badge badge-offline">🔴 Clocked Out</span><%
                  } else {
              %><span class="badge badge-offline">🔴 Not Punched</span><%
                  }
                } else if ("PENDING".equals(dsStatus)) {
              %><span class="badge b-admin">⏳ Pending</span><%
                } else if ("BLOCKED".equals(dsStatus)) {
              %><span class="badge b-inactive">🚫 Blocked</span><%
                } else {
              %><span class="badge b-inactive">❌ Inactive</span><%
                }
              %>
            </td>

            <%-- Today's hours + progress bar --%>
            <td>
              <% if (pIn == null) { %>
                <span style="color:var(--muted);font-size:.8rem">—</span>
              <% } else { %>
                <div style="display:flex;align-items:center;gap:.55rem;flex-wrap:wrap">
                  <span style="font-family:'Playfair Display',serif;font-size:1.05rem;font-weight:700;
                               color:<%= hrsDouble >= 8 ? "var(--green)" : "var(--primary)" %>">
                    <%= todayHrs.setScale(1, java.math.RoundingMode.HALF_UP) %>h
                  </span>
                  <div>
                    <div class="ds-hours-bar-wrap">
                      <div class="ds-hours-bar" id="bar-<%= dsId %>"
                           style="width:<%= barPct %>%;background:<%= barColor %>"></div>
                    </div>
                    <div style="font-size:.66rem;color:var(--muted);margin-top:.1rem"><%= barPct %>% of 8h</div>
                  </div>
                </div>
                <% if (isActive) { %>
                <div style="font-size:.7rem;color:var(--green);margin-top:.2rem;font-weight:600">
                  ⏱ In progress
                </div>
                <% } %>
              <% } %>
            </td>

            <%-- Breaks today --%>
            <td>
              <% if (breakCount == 0) { %>
                <span style="color:var(--muted);font-size:.8rem">None</span>
              <% } else { %>
                <div style="display:flex;flex-direction:column;gap:.25rem">
                  <span class="break-mini">☕ <%= breakCount %> break<%= breakCount > 1 ? "s" : "" %></span>
                  <span style="font-size:.7rem;color:#7a5400;font-weight:600"><%= breakMin %> min total</span>
                </div>
              <% } %>
            </td>

            <%-- Punch In / Out --%>
            <td>
              <% if (pIn == null) { %>
                <span style="color:var(--muted);font-size:.8rem">Not punched in</span>
              <% } else { %>
                <div style="font-size:.8rem">
                  <span style="color:var(--green);font-weight:600">☀️ <%= _tf.format(pIn) %></span>
                  <% if (pOut != null) { %>
                  <br><span style="color:var(--red);font-weight:600">🌙 <%= _tf.format(pOut) %></span>
                  <% } else { %>
                  <br><span style="color:var(--muted);font-size:.72rem">Still active</span>
                  <% } %>
                </div>
              <% } %>
            </td>

            <%-- Wallet --%>
            <td>
              ₹<%= ds.get("wallet_balance") != null
                    ? ((java.math.BigDecimal) ds.get("wallet_balance"))
                        .setScale(2, java.math.RoundingMode.HALF_UP).toPlainString()
                    : "0.00" %>
            </td>

            <%-- Active orders --%>
            <td><%= ds.get("active_orders") != null ? ds.get("active_orders") : 0 %></td>

            <%-- Actions --%>
            <td>
              <div style="display:flex;gap:.4rem;flex-wrap:wrap">
                <button class="expand-btn" id="expand-btn-<%= dsId %>"
                  onclick="toggleHistory(<%= dsId %>)">
                  📅 History
                </button>
                <button class="btn btn-out-sm" style="font-size:.72rem"
                  onclick="openKycModal(
                    '<%= dsName %>',
                    '<%= ds.get("username") %>',
                    '<%= ds.get("email") %>',
                    '<%= ds.get("phone") != null ? ds.get("phone") : "" %>',
                    '<%= ds.get("gender") != null ? ds.get("gender") : "" %>',
                    '<%= ds.get("vehicle_number") != null ? ds.get("vehicle_number") : "" %>',
                    '<%= ds.get("kyc_aadhar_front")  != null ? ds.get("kyc_aadhar_front")  : "" %>',
                    '<%= ds.get("kyc_aadhar_back")   != null ? ds.get("kyc_aadhar_back")   : "" %>',
                    '<%= ds.get("kyc_pan_front")     != null ? ds.get("kyc_pan_front")     : "" %>',
                    '<%= ds.get("kyc_pan_back")      != null ? ds.get("kyc_pan_back")      : "" %>',
                    '<%= ds.get("kyc_dl")            != null ? ds.get("kyc_dl")            : "" %>',
                    '<%= ds.get("kyc_profile_photo") != null ? ds.get("kyc_profile_photo") : "" %>',
                    '<%= dsStatus %>',
                    '<%= ds.get("created_at") != null ? new java.text.SimpleDateFormat("dd MMM yyyy").format((java.sql.Timestamp) ds.get("created_at")) : "" %>'
                  )">👁 KYC</button>
                <% if ("ACTIVE".equals(dsStatus)) { %>
                <a href="ApproveDeliveryStaffServlet?action=block&id=<%= dsId %>"
                   class="btn btn-del" style="font-size:.72rem"
                   onclick="return confirm('Block <%= dsName %>?')">🚫</a>
                <% } else if ("PENDING".equals(dsStatus)) { %>
                <a href="ApproveDeliveryStaffServlet?action=approve&id=<%= dsId %>"
                   class="btn btn-green" style="font-size:.72rem"
                   onclick="return confirm('Approve <%= dsName %>?')">✓</a>
                <button class="btn btn-del" style="font-size:.72rem"
                  onclick="openRejectModal(<%= dsId %>,'<%= dsName %>')">✕</button>
                <% } %>
              </div>
            </td>
          </tr>

          <%-- ── 7-day expandable history row ── --%>
          <tr class="ds-history-row" id="history-row-<%= dsId %>">
            <td colspan="8" style="padding:0">
              <div class="ds-history-inner" id="history-content-<%= dsId %>">
                <div class="ds-history-title">📅 Last 7 Days — <%= dsName %></div>
                <table class="ds-week-table" id="ds-week-table-<%= dsId %>">
                  <thead>
                    <tr>
                      <th>Date</th><th>Punch In</th><th>Punch Out</th>
                      <th>Hours</th><th>Breaks</th><th>Break Time</th><th>Status</th>
                    </tr>
                  </thead>
                  <tbody id="ds-week-body-<%= dsId %>">
                    <tr><td colspan="7" style="text-align:center;padding:1rem;color:var(--muted)">Loading…</td></tr>
                  </tbody>
                </table>
              </div>
            </td>
          </tr>
          <% } %>

          <% if (!anyPartnerShown) { %>
          <tr><td colspan="8" style="text-align:center;padding:2rem;color:var(--muted)">No delivery partners found.</td></tr>
          <% } %>

          </tbody>
        </table>
      </div>
    </div><!-- /pane-managePartners -->

    <!-- ─── PANE: Wallet Transactions ─── -->
    <div id="pane-walletTxns" class="pane <%= "walletTxns".equals(activeTab)?"active":"" %>">
      <div class="st">💳 Staff Wallet Transactions</div>

      <div style="display:flex;gap:.75rem;flex-wrap:wrap;align-items:center;margin-bottom:1rem">
        <div class="search-wrap" style="max-width:260px">
          <span class="s-ico">🔍</span>
          <input type="text" id="txnSearch" placeholder="Search staff name..." onkeyup="filterTxns()">
        </div>
        <select id="txnTypeFilter" onchange="filterTxns()"
          style="padding:.5rem .9rem;border:1.5px solid var(--border);border-radius:9px;
                 font-family:'DM Sans',sans-serif;font-size:.85rem;background:#fff;color:var(--text);outline:none">
          <option value="">All Types</option>
          <option value="COD_DEBIT">COD Debit</option>
          <option value="DELIVERY_CREDIT">Delivery Credit</option>
          <option value="MANUAL_CREDIT">Manual Credit</option>
          <option value="MANUAL_DEBIT">Manual Debit</option>
        </select>
      </div>

      <div class="tc">
        <div class="th"><div class="th-t">Transaction Ledger (last 100)</div></div>
        <table id="txnTable">
          <thead>
            <tr>
              <th>#</th><th>Staff</th><th>Type</th><th>Amount</th>
              <th>Balance After</th><th>Order Ref</th><th>Note</th><th>Date &amp; Time</th>
            </tr>
          </thead>
          <tbody>
            <% if (walletTxns.isEmpty()) { %>
            <tr><td colspan="8" style="text-align:center;padding:2rem;color:var(--muted)">No transactions found.</td></tr>
            <% } %>
            <%
            for (java.util.Map<String,Object> t : walletTxns) {
              String txnType  = (String) t.get("txn_type");
              boolean isDebit = txnType != null && txnType.contains("DEBIT");
              String badgeStyle =
                  "COD_DEBIT".equals(txnType)       ? "background:#fdf0ee;color:#8b2010;border:1px solid #e8b4ad" :
                  "DELIVERY_CREDIT".equals(txnType)  ? "background:#e6f5ec;color:#155a30;border:1px solid #a8d5b8" :
                  "MANUAL_CREDIT".equals(txnType)    ? "background:#e8f0fb;color:#185fa5;border:1px solid #aac4e8" :
                                                       "background:#fff8e6;color:#7a5400;border:1px solid #e8d4a0";
              String txnLabel =
                  "COD_DEBIT".equals(txnType)       ? "💸 COD Debit" :
                  "DELIVERY_CREDIT".equals(txnType)  ? "💰 Delivery Credit" :
                  "MANUAL_CREDIT".equals(txnType)    ? "➕ Manual Credit" :
                  "MANUAL_DEBIT".equals(txnType)     ? "➖ Manual Debit" : txnType;
              java.math.BigDecimal amt = (java.math.BigDecimal) t.get("amount");
              java.math.BigDecimal bal = (java.math.BigDecimal) t.get("balance_after");
              Object refId = t.get("reference_id");
              java.sql.Timestamp ts = (java.sql.Timestamp) t.get("created_at");
              String dateStr = ts != null ? new java.text.SimpleDateFormat("dd MMM yyyy, hh:mm a").format(ts) : "—";
              String sName = (String) t.get("staff_name");
            %>
            <tr class="txn-row"
                data-staff="<%= sName != null ? sName.toLowerCase() : "" %>"
                data-type="<%= txnType %>">
              <td style="color:var(--muted);font-size:.78rem">#<%= t.get("txn_id") %></td>
              <td style="font-weight:600">
                <span class="av"><%= sName != null && !sName.isEmpty() ? sName.substring(0,1).toUpperCase() : "?" %></span>
                <%= sName %>
              </td>
              <td>
                <span class="badge" style="<%= badgeStyle %>;padding:.25rem .65rem;border-radius:20px;font-size:.73rem;font-weight:700">
                  <%= txnLabel %>
                </span>
              </td>
              <td style="font-weight:700;color:<%= isDebit?"var(--red)":"var(--green)" %>;font-size:.95rem">
                <%= isDebit ? "−" : "+" %>₹<%= amt != null ? amt.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() : "0.00" %>
              </td>
              <td style="font-weight:600">₹<%= bal != null ? bal.setScale(2, java.math.RoundingMode.HALF_UP).toPlainString() : "—" %></td>
              <td style="color:var(--muted);font-size:.82rem"><%= refId != null ? "#" + refId : "—" %></td>
              <td style="font-size:.8rem;color:var(--text);max-width:220px"><%= t.get("note") != null ? t.get("note") : "—" %></td>
              <td style="font-size:.78rem;color:var(--muted)"><%= dateStr %></td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ─── PANE: Delivery Staff Approvals ─── -->
    <div id="pane-deliveryApprovals" class="pane <%= "deliveryApprovals".equals(activeTab)?"active":"" %>">
      <div class="st">📋 Delivery Staff Applications</div>

      <div style="display:flex;gap:.75rem;flex-wrap:wrap;align-items:center;margin-bottom:1rem">
        <div class="search-wrap" style="max-width:260px">
          <span class="s-ico">🔍</span>
          <input type="text" id="appSearch" placeholder="Search name or email..." onkeyup="filterApps()">
        </div>
        <select id="appStatusFilter" onchange="filterApps()"
          style="padding:.5rem .9rem;border:1.5px solid var(--border);border-radius:9px;
                 font-family:'DM Sans',sans-serif;font-size:.85rem;background:#fff;color:var(--text);outline:none">
          <option value="">All Statuses</option>
          <option value="PENDING">Pending</option>
          <option value="ACTIVE">Approved</option>
          <option value="INACTIVE">Rejected</option>
          <option value="BLOCKED">Blocked</option>
        </select>
      </div>

      <div class="tc">
        <div class="th"><div class="th-t">Applicant List</div></div>
        <table id="appTable">
          <thead>
            <tr>
              <th>Applicant</th><th>Contact</th><th>Gender</th>
              <th>Vehicle</th><th>KYC Docs</th><th>Status</th>
              <th>Applied On</th><th>Actions</th>
            </tr>
          </thead>
          <tbody>
            <% if (pendingDeliveryStaff.isEmpty()) { %>
            <tr><td colspan="8" style="text-align:center;padding:2rem;color:var(--muted)">No applications yet.</td></tr>
            <% } %>
            <% for (java.util.Map<String,Object> app : pendingDeliveryStaff) {
                 String appStatus = (String) app.get("status");
                 String appliedOn = app.get("created_at") != null
                   ? new java.text.SimpleDateFormat("dd MMM yy").format((java.sql.Timestamp) app.get("created_at"))
                   : "—";
                 String badgeCls = "PENDING".equals(appStatus)  ? "b-admin"    :
                                   "ACTIVE".equals(appStatus)   ? "b-active"   :
                                   "BLOCKED".equals(appStatus)  ? "b-inactive" : "b-inactive";
                 String badgeLbl = "PENDING".equals(appStatus)  ? "⏳ Pending"   :
                                   "ACTIVE".equals(appStatus)   ? "✅ Approved"  :
                                   "BLOCKED".equals(appStatus)  ? "🚫 Blocked"   : "❌ Rejected";
                 String rejReason = (String) app.get("rejection_reason");
                 Integer rejCount = (Integer) app.get("rejection_count");
            %>
            <tr class="app-row"
                data-name="<%= ((String)app.get("full_name")).toLowerCase() %>"
                data-email="<%= ((String)app.get("email")).toLowerCase() %>"
                data-status="<%= appStatus %>">
              <td>
                <span class="av"><%= ((String)app.get("first_name")).substring(0,1).toUpperCase() %></span>
                <strong><%= app.get("full_name") %></strong><br>
                <span style="font-size:.75rem;color:var(--muted)">@<%= app.get("username") %></span>
              </td>
              <td>
                <div style="font-size:.83rem"><%= app.get("email") %></div>
                <div style="font-size:.78rem;color:var(--muted)"><%= app.get("phone") %></div>
              </td>
              <td style="font-size:.83rem"><%= app.get("gender") %></td>
              <td style="font-size:.8rem"><%= app.get("vehicle_number") != null ? app.get("vehicle_number") : "—" %></td>
              <td>
                <div style="display:flex;flex-direction:column;gap:3px;font-size:.72rem">
                  <span>🪪 F:<%= app.get("kyc_aadhar_front") != null ? "✓" : "✗" %>
                          B:<%= app.get("kyc_aadhar_back")  != null ? "✓" : "✗" %></span>
                  <span>💳 F:<%= app.get("kyc_pan_front")   != null ? "✓" : "✗" %>
                          B:<%= app.get("kyc_pan_back")     != null ? "✓" : "✗" %></span>
                  <span>🚗 <%= app.get("kyc_dl")             != null ? "✓" : "✗" %></span>
                  <span>📸 <%= app.get("kyc_profile_photo")  != null ? "✓" : "✗" %></span>
                </div>
              </td>
              <td>
                <span class="badge <%= badgeCls %>"><%= badgeLbl %></span>
                <% if ("INACTIVE".equals(appStatus) && rejReason != null && !rejReason.isEmpty()) { %>
                <div style="font-size:.68rem;color:var(--red);margin-top:4px;max-width:120px;white-space:normal;line-height:1.3">
                  📋 <%= rejReason.length() > 60 ? rejReason.substring(0,60)+"…" : rejReason %>
                </div>
                <% } %>
                <% if (rejCount != null && rejCount > 0) { %>
                <div style="font-size:.68rem;margin-top:4px;
                  color:<%= rejCount >= 3 ? "#7b0000" : rejCount == 2 ? "#d4872a" : "var(--muted)" %>;">
                  <%= rejCount %>/3 rejections<%= rejCount >= 3 ? " 🚫" : rejCount == 2 ? " ⚠️" : "" %>
                </div>
                <% } %>
              </td>
              <td style="font-size:.78rem;color:var(--muted)"><%= appliedOn %></td>
              <td>
                <div style="display:flex;flex-direction:column;gap:5px;padding:.75rem 1.1rem">
                  <button class="btn btn-out-sm" style="font-size:.73rem"
                    onclick="openKycModal(
                      '<%= app.get("full_name") %>',
                      '<%= app.get("username") %>',
                      '<%= app.get("email") %>',
                      '<%= app.get("phone") %>',
                      '<%= app.get("gender") %>',
                      '<%= app.get("vehicle_number") != null ? app.get("vehicle_number") : "" %>',
                      '<%= app.get("kyc_aadhar_front")  != null ? app.get("kyc_aadhar_front")  : "" %>',
                      '<%= app.get("kyc_aadhar_back")   != null ? app.get("kyc_aadhar_back")   : "" %>',
                      '<%= app.get("kyc_pan_front")     != null ? app.get("kyc_pan_front")     : "" %>',
                      '<%= app.get("kyc_pan_back")      != null ? app.get("kyc_pan_back")      : "" %>',
                      '<%= app.get("kyc_dl")            != null ? app.get("kyc_dl")            : "" %>',
                      '<%= app.get("kyc_profile_photo") != null ? app.get("kyc_profile_photo") : "" %>',
                      '<%= app.get("status") %>',
                      '<%= app.get("created_at") != null ? new java.text.SimpleDateFormat("dd MMM yyyy").format((java.sql.Timestamp)app.get("created_at")) : "" %>'
                    )">👁 View KYC</button>

                  <% if ("PENDING".equals(appStatus)) { %>
                    <a href="ApproveDeliveryStaffServlet?action=approve&id=<%= app.get("id") %>"
                       class="btn btn-green" style="font-size:.73rem;text-align:center"
                       onclick="return confirm('Approve <%= app.get("full_name") %>?')">✓ Approve</a>
                    <button class="btn btn-del" style="font-size:.73rem"
                      onclick="openRejectModal(<%= app.get("id") %>,'<%= app.get("full_name") %>')">✕ Reject</button>
                  <% } else if ("ACTIVE".equals(appStatus)) { %>
                    <span style="font-size:.73rem;color:var(--green);font-weight:700">✅ Active</span>
                  <% } else if ("BLOCKED".equals(appStatus)) { %>
                    <span style="font-size:.73rem;color:#7b0000;font-weight:700">🚫 Permanently Blocked</span>
                  <% } else { %>
                    <a href="ApproveDeliveryStaffServlet?action=approve&id=<%= app.get("id") %>"
                       class="btn btn-green" style="font-size:.73rem;text-align:center"
                       onclick="return confirm('Re-approve this applicant?')">↩ Re-approve</a>
                  <% } %>
                </div>
              </td>
            </tr>
            <% } %>
          </tbody>
        </table>
      </div>
    </div>
<div id="pane-staffAttendance" class="pane">
  <div style="margin-bottom:1.2rem;display:flex;align-items:center;
              justify-content:space-between;flex-wrap:wrap;gap:.75rem">
    <div class="st" style="margin:0">🕐 Internal Staff Attendance</div>
    <div style="display:flex;gap:.5rem;align-items:center;flex-wrap:wrap">

      <!-- Range tabs -->
      <div style="display:flex;gap:4px;background:#eaf0ef;border:1px solid var(--border);
                  border-radius:10px;padding:4px">
        <button onclick="loadStaffAttendance('daily',this)"
          id="att-tab-daily"
          style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;
                 font-weight:600;font-size:12px;background:var(--primary);
                 color:#fff;font-family:'DM Sans',sans-serif">Daily</button>
        <button onclick="loadStaffAttendance('weekly',this)"
          id="att-tab-weekly"
          style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;
                 font-weight:600;font-size:12px;background:transparent;
                 color:var(--muted);font-family:'DM Sans',sans-serif">Weekly</button>
        <button onclick="loadStaffAttendance('monthly',this)"
          id="att-tab-monthly"
          style="padding:6px 16px;border-radius:7px;border:none;cursor:pointer;
                 font-weight:600;font-size:12px;background:transparent;
                 color:var(--muted);font-family:'DM Sans',sans-serif">Monthly</button>
      </div>

      <!-- Staff filter (populated dynamically) -->
      <select id="att-staff-filter" onchange="filterAttTable()"
        style="padding:.45rem .9rem;border:1.5px solid var(--border);border-radius:9px;
               font-family:'DM Sans',sans-serif;font-size:.83rem;
               background:#fff;color:var(--text);outline:none">
        <option value="">All Staff</option>
      </select>

<select id="att-status-filter" onchange="filterAttTable()"
        style="padding:.45rem .9rem;border:1.5px solid var(--border);border-radius:9px;
               font-family:'DM Sans',sans-serif;font-size:.83rem;
               background:#fff;color:var(--text);outline:none">
        <option value="">All Statuses</option>
        <option value="PRESENT">Present</option>
        <option value="LATE_PRESENT">Late Present</option>
        <option value="HALF_DAY">Half Day</option>
        <option value="LATE_HALF_DAY">Late Half Day</option>
        <option value="ABSENT">Absent</option>
        <option value="LATE_ABSENT">Late Absent</option>
      </select>
<!-- Login Status filter -->
<select id="att-loginstatus-filter" onchange="filterAttTable()"
  style="padding:.45rem .9rem;border:1.5px solid var(--border);border-radius:9px;
         font-family:'DM Sans',sans-serif;font-size:.83rem;
         background:#fff;color:var(--text);outline:none">
  <option value="">All Login Status</option>
  <option value="ON_TIME">✅ On Time</option>
  <option value="LATE">⏰ Late</option>
  <option value="WORKING">🟢 Working</option>
  <option value="ON_BREAK">⏸ On Break</option>
  <option value="PUNCHED_OUT">🔴 Punched Out</option>
  <option value="NOT_IN">⭘ Not Punched</option>
</select>

      <button class="btn-out-sm" onclick="loadStaffAttendance(_currentRange)">🔄 Refresh</button>
    </div>
  </div>
  <!-- Daily / Weekly table -->
  <div class="tc" id="att-table-wrap">
    <div class="th">
      <div class="th-t" id="att-table-title">Today's Punch Status</div>
    </div>
    <div style="overflow-x:auto">
      <table id="staff-att-table">
        <thead id="staff-att-thead"></thead>
        <tbody id="staff-att-body">
          <tr><td colspan="9" style="text-align:center;padding:2rem;color:var(--muted)">
            Loading…
          </td></tr>
        </tbody>
      </table>
    </div>
  </div>

  <!-- Monthly summary cards (hidden by default) -->
  <div id="att-monthly-wrap" style="display:none"></div>
</div>

<div id="pane-shiftManagement" class="pane">
  <div style="margin-bottom:1.2rem;display:flex;align-items:center;
              justify-content:space-between;flex-wrap:wrap;gap:.75rem">
    <div class="st" style="margin:0">📅 Shift Management</div>
    <button class="btn-out-sm" onclick="loadShiftData()">🔄 Refresh</button>
  </div>

  <%-- Today's shift overview (3 cards, one per shift) --%>
  <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));
              gap:1rem;margin-bottom:1.5rem" id="admin-shift-overview">
    <div style="text-align:center;color:var(--muted);padding:2rem">Loading…</div>
  </div>

  <%-- Staff currently on each shift --%>
  <div class="tc">
    <div class="th">
      <div class="th-t">👥 Staff on Shift Today</div>
    </div>
    <div id="admin-shift-detail" style="padding:1rem">
      <div style="text-align:center;color:var(--muted)">Loading…</div>
    </div>
  </div>
</div>

  </div><!-- /.content -->
</div><!-- /.main -->

<!-- ═══════════════════ MODALS ═══════════════════ -->

<!-- Edit Staff Modal -->
<div class="modal" id="editUserModal">
  <div class="modal-box">
    <div class="modal-title">✏️ Edit Staff / Admin</div>
    <form action="EditUserServlet" method="post">
      <input type="hidden" name="userId" id="eu-id">
      <div class="form-grid-2">
        <div class="fg"><label class="fl">First Name</label><input class="fi" type="text" name="firstName" id="eu-fn"></div>
        <div class="fg"><label class="fl">Last Name</label><input class="fi" type="text" name="lastName" id="eu-ln"></div>
        <div class="fg full"><label class="fl">Email</label><input class="fi" type="email" name="email" id="eu-em"></div>
        <div class="fg">
          <label class="fl">Gender</label>
          <select class="fs" name="gender" id="eu-gen">
            <option>Male</option><option>Female</option><option>Other</option>
          </select>
        </div>
        <div class="fg"><label class="fl">Phone</label><input class="fi" type="tel" name="phone" id="eu-ph"></div>
        <div class="fg">
          <label class="fl">Role</label>
          <select class="fs" name="role" id="eu-role">
            <option>admin</option><option>staff</option><option>viewer</option>
          </select>
        </div>
        <div class="fg">
          <label class="fl">Status</label>
          <select class="fs" name="status" id="eu-st">
            <option>active</option><option>inactive</option>
          </select>
        </div>
      </div>
      <div class="modal-actions">
        <button type="submit" class="btn btn-amber">💾 Save</button>
        <button type="button" class="btn btn-out-sm" onclick="closeModal('editUserModal')">Cancel</button>
      </div>
    </form>
  </div>
</div>

<!-- Confirm Delete Modal -->
<div class="modal" id="confirmModal">
  <div class="modal-box confirm-box" style="text-align:center">
    <span class="confirm-icon">⚠️</span>
    <div class="modal-title" id="confirmTitle">Confirm Delete</div>
    <p class="confirm-msg" id="confirmMsg">Are you sure?</p>
    <div class="modal-actions">
      <a id="confirmLink" href="#" class="btn btn-del" style="flex:1;text-align:center;text-decoration:none">🗑️ Delete</a>
      <button type="button" class="btn btn-out-sm" onclick="closeModal('confirmModal')">Cancel</button>
    </div>
  </div>
</div>

<!-- Reject Delivery Staff Modal -->
<div class="modal" id="rejectStaffModal">
  <div class="modal-box" style="max-width:440px">
    <div class="modal-title">❌ Reject Application</div>
    <p style="color:var(--muted);font-size:.88rem;margin-bottom:1rem">
      Provide a clear reason so the applicant can fix the issue and resubmit.
    </p>
    <form action="ApproveDeliveryStaffServlet" method="post">
      <input type="hidden" name="action" value="reject">
      <input type="hidden" name="id" id="reject-staff-id">
      <div class="fg" style="margin-bottom:1rem">
        <label>Rejection Reason <span style="color:var(--red)">*</span></label>
        <textarea name="rejectionReason" id="reject-reason" rows="4"
          placeholder="e.g. PAN card image is blurry, please upload a clearer copy..."
          style="width:100%;padding:10px 13px;border:1.5px solid var(--border);border-radius:9px;
                 font-family:'DM Sans',sans-serif;font-size:.87rem;resize:vertical;
                 background:var(--bg);outline:none;color:var(--text);transition:border-color .2s"
          onfocus="this.style.borderColor='var(--red)'"
          onblur="this.style.borderColor='var(--border)'"></textarea>
      </div>
      <div style="font-size:.75rem;color:var(--muted);margin-bottom:1rem">
        Rejecting: <strong id="reject-staff-name"></strong>
      </div>
      <div class="modal-actions">
        <button type="submit" class="btn btn-del"
          style="background:var(--red);color:#fff;border:none"
          onclick="if(!document.getElementById('reject-reason').value.trim()){alert('Please enter a reason');return false;}">
          ❌ Send Rejection
        </button>
        <button type="button" class="btn btn-out-sm" onclick="closeModal('rejectStaffModal')">Cancel</button>
      </div>
    </form>
  </div>
</div>

<!-- KYC Details Modal -->
<div class="modal" id="kycModal">
  <div class="modal-box" style="max-width:720px;width:95%;max-height:90vh;overflow-y:auto;padding:0">
    <div style="background:linear-gradient(135deg,var(--primary),var(--primary-dk));
                padding:1.4rem 1.8rem;border-radius:16px 16px 0 0;
                display:flex;align-items:center;justify-content:space-between">
      <div>
        <div style="font-family:'Playfair Display',serif;font-size:1.25rem;color:#fff" id="kyc-title">KYC Review</div>
        <div style="font-size:.75rem;color:rgba(255,255,255,.65);margin-top:.2rem" id="kyc-subtitle"></div>
      </div>
      <button onclick="closeModal('kycModal')"
        style="background:rgba(255,255,255,.15);border:none;color:#fff;border-radius:50%;
               width:32px;height:32px;font-size:1rem;cursor:pointer;line-height:1">✕</button>
    </div>
    <div style="padding:1.5rem">
      <div style="font-family:'Playfair Display',serif;font-size:.9rem;color:var(--muted);margin-bottom:.9rem;
                  display:flex;align-items:center;gap:.55rem">
        👤 Basic Information<div style="flex:1;height:1px;background:var(--border)"></div>
      </div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:.75rem;margin-bottom:1.5rem">
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Full Name</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-name">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Username</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-username">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Gender</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-gender">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Email</div>
          <div style="font-weight:600;font-size:.88rem;word-break:break-all" id="kyc-email">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Phone</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-phone">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Vehicle No.</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-vehicle">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Applied On</div>
          <div style="font-weight:600;font-size:.88rem" id="kyc-date">—</div>
        </div>
        <div style="background:var(--primary-lt);border:1px solid var(--border);border-radius:10px;padding:.85rem;grid-column:span 2">
          <div style="font-size:.65rem;font-weight:700;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin-bottom:.3rem">Status</div>
          <div id="kyc-status-badge">—</div>
        </div>
      </div>

      <div style="font-family:'Playfair Display',serif;font-size:.9rem;color:var(--muted);margin-bottom:.9rem;
                  display:flex;align-items:center;gap:.55rem">
        📸 Profile Photo<div style="flex:1;height:1px;background:var(--border)"></div>
      </div>
      <div style="margin-bottom:1.5rem;display:flex;justify-content:center">
        <div id="kyc-profile-wrap" style="text-align:center">
          <img id="kyc-profile-img" src="" alt="Profile Photo"
            style="width:110px;height:110px;object-fit:cover;border-radius:50%;border:3px solid var(--primary);
                   box-shadow:0 4px 16px rgba(10,126,116,0.2);cursor:pointer;display:block"
            onclick="openLightbox(this.src,'Profile Photo')"
            onerror="this.style.display='none';document.getElementById('kyc-profile-fallback').style.display='flex'">
          <div id="kyc-profile-fallback"
            style="display:none;width:110px;height:110px;border-radius:50%;background:var(--primary-lt);
                   border:3px solid var(--border);align-items:center;justify-content:center;font-size:2.5rem;margin:auto">👤</div>
        </div>
      </div>

      <div style="font-family:'Playfair Display',serif;font-size:.9rem;color:var(--muted);margin-bottom:.9rem;
                  display:flex;align-items:center;gap:.55rem">
        🪪 KYC Documents<div style="flex:1;height:1px;background:var(--border)"></div>
      </div>
      <div style="display:grid;grid-template-columns:repeat(2,1fr);gap:1rem;margin-bottom:1.5rem">
        <div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">
          <div style="background:var(--primary-lt);padding:.6rem 1rem;font-size:.75rem;font-weight:700;color:var(--primary)">🪪 Aadhar Card — Front</div>
          <div style="padding:.75rem;background:#fff"><div class="kyc-doc-frame" id="kyc-aadhar-front-wrap"></div></div>
        </div>
        <div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">
          <div style="background:var(--primary-lt);padding:.6rem 1rem;font-size:.75rem;font-weight:700;color:var(--primary)">🪪 Aadhar Card — Back</div>
          <div style="padding:.75rem;background:#fff"><div class="kyc-doc-frame" id="kyc-aadhar-back-wrap"></div></div>
        </div>
        <div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">
          <div style="background:var(--primary-lt);padding:.6rem 1rem;font-size:.75rem;font-weight:700;color:var(--primary)">💳 PAN Card — Front</div>
          <div style="padding:.75rem;background:#fff"><div class="kyc-doc-frame" id="kyc-pan-front-wrap"></div></div>
        </div>
        <div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">
          <div style="background:var(--primary-lt);padding:.6rem 1rem;font-size:.75rem;font-weight:700;color:var(--primary)">💳 PAN Card — Back</div>
          <div style="padding:.75rem;background:#fff"><div class="kyc-doc-frame" id="kyc-pan-back-wrap"></div></div>
        </div>
        <div style="border:1px solid var(--border);border-radius:12px;overflow:hidden;grid-column:span 2">
          <div style="background:var(--primary-lt);padding:.6rem 1rem;font-size:.75rem;font-weight:700;color:var(--primary)">🚗 Driving Licence</div>
          <div style="padding:.75rem;background:#fff"><div class="kyc-doc-frame" id="kyc-dl-wrap"></div></div>
        </div>
      </div>
    </div>
    <div style="padding:1rem 1.5rem;border-top:1px solid var(--border);background:var(--primary-lt);
                border-radius:0 0 16px 16px;display:flex;justify-content:flex-end">
      <button class="btn btn-out-sm" onclick="closeModal('kycModal')">Close</button>
    </div>
  </div>
</div>

<!-- Lightbox -->
<div id="lightbox" onclick="closeLightbox()"
  style="display:none;position:fixed;inset:0;z-index:9999;background:rgba(0,0,0,.88);
         align-items:center;justify-content:center;flex-direction:column;cursor:zoom-out">
  <div style="position:absolute;top:1.2rem;right:1.5rem;color:#fff;font-size:1.8rem;cursor:pointer"
    onclick="closeLightbox()">✕</div>
  <img id="lightbox-img" src="" alt=""
    style="max-width:92vw;max-height:85vh;object-fit:contain;border-radius:8px;box-shadow:0 8px 48px rgba(0,0,0,.6)">
  <div id="lightbox-caption" style="color:rgba(255,255,255,.7);font-size:.85rem;margin-top:.85rem"></div>
</div>
<div id="adminLeaveRejectModal"
  style="display:none;position:fixed;inset:0;background:rgba(0,0,0,0.5);
         z-index:1001;align-items:center;justify-content:center;padding:1rem">
  <div style="background:var(--surface);border-radius:16px;width:100%;max-width:440px;
              box-shadow:0 20px 60px rgba(0,0,0,0.2);animation:leaveModalPop .25s ease;overflow:hidden">

    <!-- Header -->
    <div style="background:#c0392b;padding:1.2rem 1.5rem;
                display:flex;align-items:center;justify-content:space-between">
      <div style="display:flex;align-items:center;gap:.65rem">
        <div style="width:32px;height:32px;border-radius:50%;background:rgba(255,255,255,.18);
                    display:flex;align-items:center;justify-content:center;font-size:1rem;color:#fff">✕</div>
        <div>
          <div style="color:#fff;font-weight:600;font-size:.95rem">Reject Leave Request</div>
          <div style="color:rgba(255,255,255,.65);font-size:.72rem">This will notify the staff member</div>
        </div>
      </div>
      <button onclick="closeAdminRejectModal()"
        style="background:rgba(255,255,255,.15);border:none;color:#fff;
               border-radius:50%;width:28px;height:28px;font-size:.9rem;cursor:pointer">✕</button>
    </div>

    <div style="padding:1.4rem 1.5rem">
<input type="hidden" id="admin-reject-leave-id" value=""> 
      <!-- Staff chip -->
      <div style="background:var(--bg);border:1px solid var(--border);border-radius:10px;
                  padding:.65rem 1rem;display:flex;align-items:center;gap:.65rem;margin-bottom:1.2rem">
        <div style="width:32px;height:32px;border-radius:50%;background:rgba(192,57,43,.12);
                    display:flex;align-items:center;justify-content:center;font-weight:700;
                    font-size:.8rem;color:#c0392b;flex-shrink:0" id="admin-reject-avatar">?</div>
                    <input type="hidden" id="admin-reject-leave-id" value="">
<div style="font-size:.85rem;font-weight:600;color:var(--text)" id="admin-reject-staff-name"></div>
        <div style="font-size:.85rem;font-weight:600;color:var(--text)" id="admin-reject-staff-name"></div>
        <span style="margin-left:auto;background:#fff3cd;color:#856404;border:1px solid #ffeaa7;
                     font-size:.68rem;font-weight:700;padding:.15rem .55rem;border-radius:20px">Pending</span>
      </div>

      <!-- Textarea -->
      <div style="margin-bottom:1.1rem">
        <label style="font-size:.72rem;font-weight:700;text-transform:uppercase;letter-spacing:.07em;
                      color:var(--muted);display:flex;align-items:center;gap:.4rem;margin-bottom:.5rem">
          💬 Rejection Reason <span style="color:#c0392b">*</span>
        </label>
        <textarea id="admin-reject-reason"
          rows="4"
          placeholder="e.g. Insufficient notice period, critical project deadline…"
          style="width:100%;padding:.85rem 1rem;border:1.5px solid var(--border);
                 border-radius:10px;font-family:'DM Sans',sans-serif;font-size:.88rem;
                 line-height:1.6;resize:vertical;min-height:110px;
                 background:var(--bg);color:var(--text);outline:none;
                 transition:border-color .2s,box-shadow .2s;box-sizing:border-box"
          onfocus="this.style.borderColor='#c0392b';this.style.boxShadow='0 0 0 3px rgba(192,57,43,.1)'"
          onblur="this.style.borderColor='var(--border)';this.style.boxShadow='none'"
          oninput="document.getElementById('admin-reject-char').textContent=this.value.length+'/300'">
        </textarea>
        <div style="display:flex;justify-content:space-between;margin-top:.35rem">
          <span style="font-size:.7rem;color:var(--muted)">Be clear so staff can address the issue</span>
          <span id="admin-reject-char" style="font-size:.7rem;color:var(--muted)">0/300</span>
        </div>

        <!-- Quick reasons -->
        <div style="margin-top:.75rem;display:flex;flex-wrap:wrap;gap:.4rem">
          <button type="button"
            onclick="var r='Insufficient notice period';document.getElementById('admin-reject-reason').value=r;document.getElementById('admin-reject-char').textContent=r.length+'/300'"
            style="font-size:.72rem;padding:.22rem .6rem;border-radius:20px;
                   border:1px solid var(--border);background:var(--bg);color:var(--muted);cursor:pointer;
                   font-family:'DM Sans',sans-serif;transition:all .2s"
            onmouseover="this.style.borderColor='#c0392b';this.style.color='#c0392b'"
            onmouseout="this.style.borderColor='var(--border)';this.style.color='var(--muted)'">
            Insufficient notice
          </button>
          <button type="button"
            onclick="var r='Critical project deadline during this period';document.getElementById('admin-reject-reason').value=r;document.getElementById('admin-reject-char').textContent=r.length+'/300'"
            style="font-size:.72rem;padding:.22rem .6rem;border-radius:20px;
                   border:1px solid var(--border);background:var(--bg);color:var(--muted);cursor:pointer;
                   font-family:'DM Sans',sans-serif;transition:all .2s"
            onmouseover="this.style.borderColor='#c0392b';this.style.color='#c0392b'"
            onmouseout="this.style.borderColor='var(--border)';this.style.color='var(--muted)'">
            Critical deadline
          </button>
          <button type="button"
            onclick="var r='Team understaffed during requested dates';document.getElementById('admin-reject-reason').value=r;document.getElementById('admin-reject-char').textContent=r.length+'/300'"
            style="font-size:.72rem;padding:.22rem .6rem;border-radius:20px;
                   border:1px solid var(--border);background:var(--bg);color:var(--muted);cursor:pointer;
                   font-family:'DM Sans',sans-serif;transition:all .2s"
            onmouseover="this.style.borderColor='#c0392b';this.style.color='#c0392b'"
            onmouseout="this.style.borderColor='var(--border)';this.style.color='var(--muted)'">
            Team understaffed
          </button>
        </div>
      </div>

      <!-- Actions -->
      <div style="display:flex;gap:.65rem">
        <button onclick="closeAdminRejectModal()"
          style="flex:1;padding:.65rem;border-radius:9px;border:1px solid var(--border);
                 background:transparent;color:var(--muted);cursor:pointer;
                 font-family:'DM Sans',sans-serif;font-size:.88rem">Cancel</button>
        <button onclick="submitAdminReject()"
          style="flex:2;padding:.65rem;border-radius:9px;border:none;
                 background:#c0392b;color:#fff;cursor:pointer;font-weight:700;
                 font-family:'DM Sans',sans-serif;font-size:.88rem;
                 box-shadow:0 3px 12px rgba(192,57,43,.3)">
          ✕ Confirm Rejection
        </button>
      </div>
    </div>
  </div>
</div>

<!-- ═══════════════════ SCRIPTS ═══════════════════ -->
<script>
// ── Clock ─────────────────────────────────────────────────────────────
function tick() {
  document.getElementById('clk').textContent =
    new Date().toLocaleTimeString('en-IN',{hour:'2-digit',minute:'2-digit'}) + ' · ' +
    new Date().toLocaleDateString('en-IN',{day:'2-digit',month:'short'});
}
tick(); setInterval(tick, 30000);

// ── Tab switching ──────────────────────────────────────────────────────
function switchTab(name, el) {
  document.querySelectorAll('.pane').forEach(p => p.classList.remove('active'));
  document.querySelectorAll('.nav-a').forEach(a => a.classList.remove('active'));
  const pane = document.getElementById('pane-' + name);
  if (pane) pane.classList.add('active');
  if (el)   el.classList.add('active');
}

// ── Modals ─────────────────────────────────────────────────────────────
function openModal(id)  { document.getElementById(id).classList.add('open'); }
function closeModal(id) { document.getElementById(id).classList.remove('open'); }

document.querySelectorAll('.modal').forEach(m =>
  m.addEventListener('click', e => { if (e.target === m) m.classList.remove('open'); })
);

// ── Edit staff/admin ───────────────────────────────────────────────────
function openEditUser(id, fn, ln, em, gen, ph, role, st) {
  document.getElementById('eu-id').value = id;
  document.getElementById('eu-fn').value = fn;
  document.getElementById('eu-ln').value = ln;
  document.getElementById('eu-em').value = em;
  document.getElementById('eu-ph').value = ph;
  for (let o of document.getElementById('eu-gen').options)  if (o.value === gen)  o.selected = true;
  for (let o of document.getElementById('eu-role').options) if (o.value === role) o.selected = true;
  for (let o of document.getElementById('eu-st').options)   if (o.value === st)   o.selected = true;
  openModal('editUserModal');
}

// ── Confirm delete ─────────────────────────────────────────────────────
function confirmDelete(type, id, name) {
  document.getElementById('confirmMsg').textContent = 'Delete "' + name + '"? This cannot be undone.';
  document.getElementById('confirmLink').href =
    (type === 'user' ? 'DeleteUserServlet?id=' : 'DeleteCustomerServlet?id=') + id;
  openModal('confirmModal');
}

// ── Filters ────────────────────────────────────────────────────────────
function filterProducts() {
  const search = document.getElementById('prodSearch').value.toLowerCase();
  document.querySelectorAll('.product-row').forEach(row => {
    row.style.display = row.querySelector('.p-name').textContent.toLowerCase().includes(search) ? '' : 'none';
  });
}

function filterTxns() {
  const search = document.getElementById('txnSearch').value.toLowerCase();
  const type   = document.getElementById('txnTypeFilter').value;
  document.querySelectorAll('.txn-row').forEach(row => {
    const matchStaff = row.dataset.staff.includes(search);
    const matchType  = !type || row.dataset.type === type;
    row.style.display = (matchStaff && matchType) ? '' : 'none';
  });
}

function filterApps() {
  const search = document.getElementById('appSearch').value.toLowerCase();
  const status = document.getElementById('appStatusFilter').value;
  document.querySelectorAll('.app-row').forEach(row => {
    const matchSearch = row.dataset.name.includes(search) || row.dataset.email.includes(search);
    const matchStatus = !status || row.dataset.status === status;
    row.style.display = (matchSearch && matchStatus) ? '' : 'none';
  });
}

function filterPartners() {
  const search = document.getElementById('partnerSearch').value.toLowerCase();
  const status = document.getElementById('partnerStatusFilter').value;
  document.querySelectorAll('.partner-row').forEach(row => {
    const matchName   = row.dataset.name.includes(search);
    const matchStatus = !status || row.dataset.status === status;
    // Also hide the associated history row
    const histRow = document.getElementById('history-row-' + row.id.replace('partner-row-',''));
    const hide = !(matchName && matchStatus);
    row.style.display = hide ? 'none' : '';
    if (histRow) histRow.style.display = hide ? 'none' : (histRow.classList.contains('open') ? '' : 'none');
  });
}

// ── Reject modal ───────────────────────────────────────────────────────
function openRejectModal(id, name) {
  document.getElementById('reject-staff-id').value = id;
  document.getElementById('reject-staff-name').textContent = name;
  document.getElementById('reject-reason').value = '';
  openModal('rejectStaffModal');
}

// ── KYC modal ─────────────────────────────────────────────────────────
const KYC_BASE = '<%= request.getContextPath() %>/kycImage?file=';

function openKycModal(name, username, email, phone, gender, vehicle,
    aadharF, aadharB, panF, panB, dl, profile, status, date) {
  document.getElementById('kyc-title').textContent    = '👤 ' + name;
  document.getElementById('kyc-subtitle').textContent = '@' + username + ' · Applied ' + date;
  document.getElementById('kyc-name').textContent     = name;
  document.getElementById('kyc-username').textContent = '@' + username;
  document.getElementById('kyc-email').textContent    = email  || '—';
  document.getElementById('kyc-phone').textContent    = phone  || '—';
  document.getElementById('kyc-gender').textContent   = gender || '—';
  document.getElementById('kyc-vehicle').textContent  = vehicle || '—';
  document.getElementById('kyc-date').textContent     = date   || '—';

  const badgeMap = {
    PENDING : '<span class="badge b-admin">⏳ Pending</span>',
    ACTIVE  : '<span class="badge b-active">✅ Approved</span>',
    BLOCKED : '<span class="badge b-inactive">🚫 Blocked</span>',
    INACTIVE: '<span class="badge b-inactive">❌ Rejected</span>'
  };
  document.getElementById('kyc-status-badge').innerHTML = badgeMap[status] || status;

  const profileImg      = document.getElementById('kyc-profile-img');
  const profileFallback = document.getElementById('kyc-profile-fallback');
  if (profile) {
    profileImg.src                = KYC_BASE + encodeURIComponent(profile);
    profileImg.style.display      = 'block';
    profileFallback.style.display = 'none';
    profileImg.onclick = () => openLightbox(profileImg.src, 'Profile Photo');
  } else {
    profileImg.style.display      = 'none';
    profileFallback.style.display = 'flex';
  }

  function renderDoc(wrapperId, filename, label) {
    const wrap = document.getElementById(wrapperId);
    if (filename) {
      const url = KYC_BASE + encodeURIComponent(filename);
      wrap.innerHTML =
        '<img src="' + url + '" alt="' + label + '" ' +
        'onclick="openLightbox(\'' + url.replace(/'/g,"\\'") + '\',\'' + label + '\')" ' +
        'onerror="this.parentElement.innerHTML=\'<div class=kyc-doc-missing>' +
        '<span style=font-size:1.5rem>📄</span><span>' + label + ' — could not load</span></div>\'">';
    } else {
      wrap.innerHTML = '<div class="kyc-doc-missing"><span style="font-size:1.5rem">📄</span>' +
                       '<span>' + label + ' not uploaded</span></div>';
    }
  }

  renderDoc('kyc-aadhar-front-wrap', aadharF, 'Aadhar Front');
  renderDoc('kyc-aadhar-back-wrap',  aadharB, 'Aadhar Back');
  renderDoc('kyc-pan-front-wrap',    panF,    'PAN Front');
  renderDoc('kyc-pan-back-wrap',     panB,    'PAN Back');
  renderDoc('kyc-dl-wrap',           dl,      'Driving Licence');

  openModal('kycModal');
}

// ── Lightbox ──────────────────────────────────────────────────────────
function openLightbox(src, caption) {
  document.getElementById('lightbox-img').src            = src;
  document.getElementById('lightbox-caption').textContent = caption;
  document.getElementById('lightbox').style.display      = 'flex';
}
function closeLightbox() {
  document.getElementById('lightbox').style.display = 'none';
}

// ════════════════════════════════════════════════════════════════════════
//  DELIVERY PARTNER 7-DAY HISTORY  (calls DeliveryAttendanceServlet)
//  Uses: delivery_attendance + break_logs  (direct staff_id FK)
// ════════════════════════════════════════════════════════════════════════

function toggleHistory(staffId) {
  const histRow = document.getElementById('history-row-' + staffId);
  const btn     = document.getElementById('expand-btn-' + staffId);
  const isOpen  = histRow.classList.contains('open');

  // Close all other drawers first
  document.querySelectorAll('.ds-history-row.open').forEach(r => r.classList.remove('open'));
  document.querySelectorAll('.expand-btn.open').forEach(b => {
    b.classList.remove('open');
    b.textContent = '📅 History';
  });

  if (!isOpen) {
    histRow.classList.add('open');
    btn.classList.add('open');
    btn.textContent = '📅 Hide';
    loadDeliveryWeekHistory(staffId);
  }
}

// Simple in-page cache
const _dsHistoryCache = {};

async function loadDeliveryWeekHistory(staffId) {
  if (_dsHistoryCache[staffId]) {
    renderDeliveryWeekRows(staffId, _dsHistoryCache[staffId]);
    return;
  }

  const tbody = document.getElementById('ds-week-body-' + staffId);
  tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:1rem;color:var(--muted)">Loading…</td></tr>';

  try {
    const r = await fetch(
      '<%= request.getContextPath() %>/DeliveryAttendanceServlet?action=week_summary&staffId=' + staffId,
      { cache: 'no-store' }
    );
    if (!r.ok) throw new Error('HTTP ' + r.status);
    const d = await r.json();
    if (!d.success) {
      tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;color:var(--red);padding:1rem">' +
                        (d.message || 'Failed to load') + '</td></tr>';
      return;
    }
    _dsHistoryCache[staffId] = d.rows;
    renderDeliveryWeekRows(staffId, d.rows);
  } catch(e) {
    document.getElementById('ds-week-body-' + staffId).innerHTML =
      '<tr><td colspan="7" style="text-align:center;color:var(--red);padding:1rem">Network error: ' + e.message + '</td></tr>';
  }
}

function renderDeliveryWeekRows(staffId, rows) {
	  const tbody = document.getElementById('ds-week-body-' + staffId);
	  if (!rows || rows.length === 0) {
	    tbody.innerHTML =
	      '<tr><td colspan="7" style="text-align:center;padding:1rem;color:var(--muted)">No records in the last 7 days.</td></tr>';
	    return;
	  }
	 
	  const TARGET_HRS = 8;
	 
	  tbody.innerHTML = rows.map(row => {
	    // ── FIX 1: use row.workDate (matches servlet JSON "workDate" key) ──
	    const dateStr = row.workDate || '—';
	 
	    const hrs    = parseFloat(row.hoursWorked || 0);
	    const barPct = Math.min(100, Math.round(hrs / TARGET_HRS * 100));
	    const barCol = barPct >= 80 ? '#27a96c' : barPct >= 50 ? '#f0c040' : '#e05050';
	 
	    // ── FIX 2: correct status chip logic ──────────────────────────────
	    // Full Day  : hours_worked ≥ 8
	    // Half Day  : hours_worked ≥ 4 and < 8
	    // In Progress: still active (punch_out null)
	    // Absent    : punched out but hours < 4
	    let statusHtml;
	    if (row.isActive) {
	      statusHtml =
	        '<span style="background:#fff3cd;border:1px solid #ffeaa7;color:#856404;' +
	        'padding:.15rem .5rem;border-radius:20px;font-size:.7rem;font-weight:600">🟡 In Progress</span>';
	    } else if (row.dayStatus === 'PRESENT' || hrs >= 8) {
	      statusHtml =
	        '<span style="background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30;' +
	        'padding:.15rem .5rem;border-radius:20px;font-size:.7rem;font-weight:600">✅ Full Day</span>';
	    } else if (row.dayStatus === 'HALF_DAY' || (hrs >= 4 && hrs < 8)) {
	      statusHtml =
	        '<span style="background:#fff8e6;border:1px solid #f0d080;color:#7a5400;' +
	        'padding:.15rem .5rem;border-radius:20px;font-size:.7rem;font-weight:600">⚡ Half Day</span>';
	    } else {
	      statusHtml =
	        '<span style="background:#f8f8f8;border:1px solid #dde8e6;color:#6b8f8b;' +
	        'padding:.15rem .5rem;border-radius:20px;font-size:.7rem;font-weight:600">❌ Absent</span>';
	    }
	 
	    // Break display
	    const breakHtml = (row.breakCount > 0)
	      ? `<span class="break-mini">☕ ${row.breakCount}</span>` +
	        `<span style="font-size:.7rem;color:#7a5400;margin-left:.25rem">` +
	        `${row.breakCount > 1 ? 'breaks' : 'break'}</span>`
	      : '<span style="color:var(--muted);font-size:.78rem">—</span>';
	 
	    const breakMinHtml = (row.totalBreakMin > 0)
	      ? `<span style="font-size:.78rem;font-weight:600;color:#7a5400">${row.totalBreakMin} min</span>`
	      : '<span style="color:var(--muted);font-size:.78rem">—</span>';
	 
	    const punchOutCell = row.punchOut
	      ? `🌙 ${row.punchOut}`
	      : (row.isActive
	          ? '<span style="color:var(--muted)">In progress</span>'
	          : '—');
	 
	    return `<tr>
	      <td style="font-weight:600">${dateStr}</td>
	      <td style="color:var(--green);font-weight:600">${row.punchIn ? '☀️ ' + row.punchIn : '—'}</td>
	      <td style="color:var(--red)">${punchOutCell}</td>
	      <td>
	        <div style="display:flex;align-items:center;gap:.5rem">
	          <span style="font-weight:700;color:var(--primary)">${hrs.toFixed(1)}h</span>
	          <div style="width:60px;height:6px;background:#eaf0ef;border-radius:4px;overflow:hidden;display:inline-block">
	            <div style="width:${barPct}%;height:100%;background:${barCol};border-radius:4px"></div>
	          </div>
	          <span style="font-size:.68rem;color:var(--muted)">${barPct}%</span>
	        </div>
	      </td>
	      <td>${breakHtml}</td>
	      <td>${breakMinHtml}</td>
	      <td>${statusHtml}</td>
	    </tr>`;
	  }).join('');
	}
	 
// ── Auto-refresh partner attendance every 2 minutes ────────────────────
setInterval(async function() {
  try {
    const r = await fetch(
      '<%= request.getContextPath() %>/DeliveryAttendanceServlet?action=today_all',
      { cache: 'no-store' }
    );
    const d = await r.json();
    if (!d.success || !d.staff) return;

    d.staff.forEach(s => {
      const bar = document.getElementById('bar-' + s.staffId);
      if (!bar) return;
      const pct = Math.min(100, Math.round(parseFloat(s.todayHours || 0) / 8 * 100));
      bar.style.width = pct + '%';
    });
  } catch(e) { /* silent fail */ }
}, 120000);

// ── Poll pending KYC count every 60s → update sidebar badge ───────────
setInterval(function() {
  fetch('GetPendingKycCount', {cache:'no-store'})
    .then(r => r.json())
    .then(data => {
      const btn = document.querySelector('[onclick*="deliveryApprovals"]');
      if (!btn) return;
      let badge = btn.querySelector('span[style*="background:var(--red)"]');
      if (data.count > 0) {
        if (!badge) {
          badge = document.createElement('span');
          badge.style.cssText = 'margin-left:auto;background:var(--red);color:#fff;font-size:.65rem;font-weight:700;padding:.1rem .45rem;border-radius:20px';
          btn.appendChild(badge);
        }
        badge.textContent = data.count;
      } else if (badge) {
        badge.remove();
      }
    })
    .catch(() => {});
}, 60000);
//── Staff Attendance (Daily / Weekly / Monthly) ─────────────────────────────
let _currentRange = 'daily';
let _attAllRows   = [];   // cache for client-side staff filter

async function loadStaffAttendance(range, tabBtn) {
  range = range || 'daily';
  _currentRange = range;

  // update tab button styles
  ['daily','weekly','monthly'].forEach(r => {
    const b = document.getElementById('att-tab-' + r);
    if (!b) return;
    if (r === range) {
      b.style.background = 'var(--primary)';
      b.style.color = '#fff';
    } else {
      b.style.background = 'transparent';
      b.style.color = 'var(--muted)';
    }
  });

  // update title
  const titles = {
    daily:   "Today's Punch Status",
    weekly:  "Last 7 Days — Per Staff Per Day",
    monthly: "Last 30 Days — Monthly Summary"
  };
  document.getElementById('att-table-title').textContent = titles[range] || '';

  // show/hide the right container
  document.getElementById('att-table-wrap').style.display   = range === 'monthly' ? 'none' : '';
  document.getElementById('att-monthly-wrap').style.display = range === 'monthly' ? ''     : 'none';

  const tbody = document.getElementById('staff-att-body');
  if (tbody) tbody.innerHTML =
    '<tr><td colspan="9" style="text-align:center;padding:1.5rem;color:var(--muted)">Loading…</td></tr>';

  try {
    const r = await fetch(
      '<%= request.getContextPath() %>/AdminStaffAttendanceServlet?range=' + range,
      { cache: 'no-store' }
    );
    const d = await r.json();
    if (!d.success) {
      if (tbody) tbody.innerHTML =
        '<tr><td colspan="9" style="text-align:center;color:var(--red);padding:1rem">'
        + (d.message || 'Error') + '</td></tr>';
      return;
    }

    _attAllRows = d.staff || [];
    populateStaffFilter(_attAllRows);

    if (range === 'monthly') {
      renderMonthly(_attAllRows);
    } else {
      renderDailyWeekly(_attAllRows, range);
    }

  } catch(e) {
    if (tbody) tbody.innerHTML =
      '<tr><td colspan="9" style="text-align:center;color:var(--red);padding:1rem">Network error: '
      + e.message + '</td></tr>';
  }
}
function populateStaffFilter(rows) {
	  var sel = document.getElementById('att-staff-filter');
	  if (!sel) return;
	  var current = sel.value;
	  var seen = {};
	  var names = [];
	  for (var i = 0; i < rows.length; i++) {
	    var n = rows[i].name;
	    if (n && !seen[n]) { seen[n] = true; names.push(n); }
	  }
	  names.sort();
	  var html = '<option value="">All Staff</option>';
	  for (var j = 0; j < names.length; j++) {
	    html += '<option value="' + names[j] + '"'
	          + (names[j] === current ? ' selected' : '')
	          + '>' + names[j] + '</option>';
	  }
	  sel.innerHTML = html;
	}
function filterAttTable() {
	  const staffFilter  = (document.getElementById('att-staff-filter')         || {}).value || '';
	  const statusFilter = (document.getElementById('att-status-filter')        || {}).value || '';
	  const loginFilter  = (document.getElementById('att-loginstatus-filter')   || {}).value || '';

	  let filtered = _attAllRows;

	  // Staff name filter
	  if (staffFilter) filtered = filtered.filter(r => r.name === staffFilter);

	  // Day status filter (PRESENT, LATE_PRESENT, HALF_DAY, etc.)
	  if (statusFilter) filtered = filtered.filter(r => (r.dayStatus || '') === statusFilter);

	  // Login status filter
	  if (loginFilter) {
	    filtered = filtered.filter(r => {
	      if (loginFilter === 'ON_TIME') {
	        // Has punched in AND dayStatus does NOT start with LATE_
	        return r.punchIn && !(r.dayStatus || '').startsWith('LATE_');
	      }
	      if (loginFilter === 'LATE') {
	        // Has punched in AND dayStatus starts with LATE_
	        return r.punchIn && (r.dayStatus || '').startsWith('LATE_');
	      }
	      // WORKING / ON_BREAK / PUNCHED_OUT / NOT_IN — match state field
	      return (r.state || '') === loginFilter;
	    });
	  }

	  if (_currentRange === 'monthly') renderMonthly(filtered);
	  else renderDailyWeekly(filtered, _currentRange);
	}
//── Daily & Weekly renderer ──────────────────────────────────────────────────
function renderDailyWeekly(rows, range) {
  const thead = document.getElementById('staff-att-thead');
  const tbody = document.getElementById('staff-att-body');

  var col3Header = range === 'weekly' ? '<th>Date</th>' : '<th>State</th>';
  thead.innerHTML = '<tr>'
    + '<th>Staff</th><th>Role</th>'
    + col3Header
    + '<th>Check-In</th><th>Check-Out</th>'
    + '<th>Punctuality</th>'
    + '<th>Break</th><th>Net Work</th><th>Progress</th><th>Status</th>'
    + '</tr>';

  if (!rows.length) {
    tbody.innerHTML = '<tr><td colspan="10" style="text-align:center;padding:2rem;color:var(--muted)">No records found.</td></tr>';
    return;
  }

  tbody.innerHTML = rows.map(s => {
    const netMin = parseInt(s.netMin || 0);
    const brMin  = parseInt(s.breakMin || 0);
    const pct    = Math.min(100, Math.round(netMin / 480 * 100));
    const barCol = pct >= 80 ? 'var(--green)' : pct >= 50 ? 'var(--amber)' : 'var(--red)';

    // State badge (daily only)
    const stateBadge =
      s.state === 'WORKING'     ? '<span class="badge badge-online">🟢 Working</span>'    :
      s.state === 'ON_BREAK'    ? '<span class="badge badge-break">⏸ On Break</span>'    :
      s.state === 'PUNCHED_OUT' ? '<span class="badge badge-offline">🔴 Punched Out</span>' :
                                  '<span class="badge badge-offline">⭘ Not In</span>';

    var col3 = range === 'weekly'
      ? '<td style="font-family:monospace;font-size:.83rem">' + (s.date || '—') + '</td>'
      : '<td>' + stateBadge + '</td>';

    // Punctuality badge
    var punctBadge;
    if (!s.punchIn) {
      punctBadge = '<span style="color:var(--muted);font-size:.78rem">—</span>';
    } else {
      var isLate = s.dayStatus && s.dayStatus.startsWith('LATE_');
      punctBadge = isLate
        ? '<span style="background:#f8d7da;border:1px solid #f1aeb5;color:#721c24;padding:.18rem .55rem;border-radius:20px;font-size:.71rem;font-weight:700">⏰ Late</span>'
        : '<span style="background:#d4edda;border:1px solid #b8dfc5;color:#155724;padding:.18rem .55rem;border-radius:20px;font-size:.71rem;font-weight:700">✅ On Time</span>';
    }

    // Status badge — human readable
    const statusLabel = {
      'PRESENT':       '✅ Present',
      'LATE_PRESENT':  '✅ Present',
      'HALF_DAY':      '⚡ Half Day',
      'LATE_HALF_DAY': '⚡ Half Day',
      'ABSENT':        '❌ Absent',
      'LATE_ABSENT':   '❌ Absent',
    }[s.dayStatus] || (s.dayStatus || 'Absent');

    const statusStyle = {
      'PRESENT':       'background:#d4edda;border:1px solid #b8dfc5;color:#155724',
      'LATE_PRESENT':  'background:#d4edda;border:1px solid #b8dfc5;color:#155724',
      'HALF_DAY':      'background:#fff3cd;border:1px solid #ffeaa7;color:#856404',
      'LATE_HALF_DAY': 'background:#fff3cd;border:1px solid #ffeaa7;color:#856404',
      'ABSENT':        'background:#f8d7da;border:1px solid #f1aeb5;color:#721c24',
      'LATE_ABSENT':   'background:#f8d7da;border:1px solid #f1aeb5;color:#721c24',
    }[s.dayStatus] || 'background:#eee;color:#555';

    return '<tr>'
      + '<td><span class="av">' + s.name.substring(0,1).toUpperCase() + '</span><strong>' + s.name + '</strong></td>'
      + '<td><span class="badge b-' + s.role + '">' + s.role.toUpperCase() + '</span></td>'
      + col3
      + '<td style="color:var(--green);font-weight:600;font-family:monospace">' + (s.punchIn  || '—') + '</td>'
      + '<td style="color:var(--red);font-weight:600;font-family:monospace">'   + (s.punchOut || '—') + '</td>'
      + '<td>' + punctBadge + '</td>'
      + '<td style="font-family:monospace">' + (brMin ? brMin + 'm' : '—') + '</td>'
      + '<td style="font-weight:700;color:var(--primary);font-family:monospace">'
        + (netMin ? Math.floor(netMin/60) + 'h ' + netMin%60 + 'm' : '—') + '</td>'
      + '<td><div style="display:flex;align-items:center;gap:.45rem">'
        + '<div style="width:70px;height:7px;background:#eaf0ef;border-radius:4px;overflow:hidden">'
        + '<div style="width:' + pct + '%;height:100%;background:' + barCol + ';border-radius:4px"></div></div>'
        + '<span style="font-size:.7rem;color:var(--muted)">' + pct + '%</span></div></td>'
      + '<td><span style="padding:.2rem .6rem;border-radius:20px;font-size:.71rem;font-weight:700;' + statusStyle + '">'
        + statusLabel + '</span></td>'
      + '</tr>';
  }).join('');
}
	// ── Monthly renderer ─────────────────────────────────────────────────────────
	function renderMonthly(rows) {
  var wrap = document.getElementById('att-monthly-wrap');
  if (!rows.length) {
    wrap.innerHTML = '<div style="text-align:center;padding:2rem;color:var(--muted)">No monthly data.</div>';
    return;
  }

  var html = '';

  for (var i = 0; i < rows.length; i++) {
    var s = rows[i];
    var totalH  = Math.floor((s.totalWorkMin  || 0) / 60);
    var totalM  = (s.totalWorkMin  || 0) % 60;
    var avgH    = Math.floor((s.avgWorkMin    || 0) / 60);
    var avgM    = (s.avgWorkMin    || 0) % 60;
    var breakH  = Math.floor((s.totalBreakMin || 0) / 60);
    var breakM  = (s.totalBreakMin || 0) % 60;
    var attRate = s.totalDays > 0
      ? Math.round(((s.presentDays || 0) + (s.lateDays || 0)) / s.totalDays * 100)
      : 0;
    var rateCol = attRate >= 80 ? 'var(--green)' : attRate >= 60 ? 'var(--amber)' : 'var(--red)';

    var tiles = [
      { label:'Present',    val: s.presentDays || 0,            sub:'days', color:'#27a96c', bg:'#d4edda' },
      { label:'Absent',     val: s.absentDays  || 0,            sub:'days', color:'#e05050', bg:'#f8d7da' },
      { label:'Half Day',   val: s.halfDays    || 0,            sub:'days', color:'#d4872a', bg:'#fff3cd' },
      { label:'Late',       val: s.lateDays    || 0,            sub:'days', color:'#7c5cbf', bg:'#ede8f8' },
      { label:'Total Work', val: totalH+'h '+totalM+'m',        sub:'',     color:'#0a7e74', bg:'#e8f5f3' },
      { label:'Avg/Day',    val: avgH  +'h '+avgM  +'m',        sub:'',     color:'#185fa5', bg:'#e8f0fb' },
      { label:'Break Time', val: breakH+'h '+breakM+'m',        sub:'',     color:'#d4872a', bg:'#fff8e6' }
    ];

    var tilesHtml = '';
    for (var t = 0; t < tiles.length; t++) {
      var tile = tiles[t];
      tilesHtml += '<div style="padding:14px 16px;border-right:1px solid var(--border);'
        + 'background:' + tile.bg + ';text-align:center">'
        + '<div style="font-size:.67rem;font-weight:700;text-transform:uppercase;'
        + 'letter-spacing:.08em;color:' + tile.color + ';margin-bottom:4px">' + tile.label + '</div>'
        + '<div style="font-size:1.2rem;font-weight:800;color:' + tile.color + ';'
        + 'font-family:\'Playfair Display\',serif">' + tile.val + '</div>'
        + (tile.sub ? '<div style="font-size:.65rem;color:' + tile.color + ';opacity:.7">' + tile.sub + '</div>' : '')
        + '</div>';
    }

    // attendance bar
    var total  = s.totalDays || 1;
    var pPct   = Math.round(((s.presentDays || 0) + (s.lateDays || 0)) / total * 100);
    var hPct   = Math.round((s.halfDays  || 0) / total * 100);
    var aPct   = 100 - pPct - hPct;
    if (aPct < 0) aPct = 0;

    html += '<div style="background:var(--surface);border:1px solid var(--border);border-radius:14px;'
      + 'overflow:hidden;margin-bottom:1.2rem;box-shadow:0 2px 12px rgba(10,126,116,0.07)">'

      // header
      + '<div style="background:var(--primary-lt);border-bottom:1px solid var(--border);'
      + 'padding:12px 18px;display:flex;align-items:center;gap:12px">'
      + '<span class="av">' + s.name.substring(0,1).toUpperCase() + '</span>'
      + '<div>'
      + '<div style="font-weight:700;font-size:.95rem">' + s.name + '</div>'
      + '<span class="badge b-' + s.role + '" style="font-size:.68rem">' + s.role.toUpperCase() + '</span>'
      + '</div>'
      + '<div style="margin-left:auto;text-align:right">'
      + '<div style="font-size:.72rem;color:var(--muted)">Attendance Rate</div>'
      + '<div style="font-size:1.4rem;font-weight:800;font-family:\'Playfair Display\',serif;color:' + rateCol + '">'
      + attRate + '%</div>'
      + '</div>'
      + '</div>'

      // tiles
      + '<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(120px,1fr));'
      + 'gap:0;border-bottom:1px solid var(--border)">'
      + tilesHtml
      + '</div>'

      // bar
      + '<div style="padding:12px 18px;display:flex;align-items:center;gap:10px">'
      + '<span style="font-size:.75rem;color:var(--muted);width:70px">30-day split</span>'
      + '<div style="flex:1;height:10px;border-radius:5px;overflow:hidden;display:flex;background:#f0f4f3">'
      + '<div style="width:' + pPct + '%;height:100%;background:#27a96c" title="Present"></div>'
      + '<div style="width:' + hPct + '%;height:100%;background:#f0c040" title="Half Day"></div>'
      + '<div style="width:' + aPct + '%;height:100%;background:#e05050" title="Absent"></div>'
      + '</div>'
      + '<div style="display:flex;gap:8px;font-size:.68px">'
      + '<span style="color:#27a96c;font-weight:600">● Present</span>'
      + '<span style="color:#f0c040;font-weight:600">● Half</span>'
      + '<span style="color:#e05050;font-weight:600">● Absent</span>'
      + '</div>'
      + '</div>'

      + '</div>';
  }

  wrap.innerHTML = html;
}
	// Auto-load when the tab opens
	const _origSwitchTab = switchTab;
	switchTab = function(name, el) {
	  _origSwitchTab(name, el);
	  if (name === 'staffAttendance') loadStaffAttendance(_currentRange);
	};
	

// ── Auto-refresh deliveryApprovals pane content every 60s ─────────────
(function() {
  const CHECK_INTERVAL = 60000;
  setInterval(function() {
    if (document.getElementById('pane-deliveryApprovals').classList.contains('active')) {
      fetch('adminDashboard.jsp?tab=deliveryApprovals&_t=' + Date.now(), {cache:'no-store'})
        .then(r => r.text())
        .then(html => {
          const parser  = new DOMParser();
          const doc     = parser.parseFromString(html, 'text/html');
          const fresh   = doc.getElementById('pane-deliveryApprovals');
          const current = document.getElementById('pane-deliveryApprovals');
          if (fresh) current.innerHTML = fresh.innerHTML;
        });
    }
  }, CHECK_INTERVAL);
})();
//════════════════════════════════════════════════════════
//ADMIN SHIFT MANAGEMENT  (read-only overview, no approve/reject)
//════════════════════════════════════════════════════════

async function loadShiftData() {
try {
 var r = await fetch('ShiftBookingServlet?action=todayShifts', { cache: 'no-store' });
 if (!r.ok) throw new Error('HTTP ' + r.status);
 var d = await r.json();
 if (!d.success) {
   document.getElementById('admin-shift-overview').innerHTML =
     '<div style="color:var(--red);padding:1rem">Error: ' + (d.message || 'Failed') + '</div>';
   return;
 }
 renderAdminShiftOverview(d.shifts || []);
 renderAdminShiftDetail(d.shifts  || []);
} catch (e) {
 console.error('loadShiftData error:', e);
 document.getElementById('admin-shift-overview').innerHTML =
   '<div style="color:var(--red);padding:1rem">Failed to load: ' + e.message + '</div>';
}
}

//── Summary cards (one per shift) ─────────────────────────────────────
function renderAdminShiftOverview(shifts) {
var wrap = document.getElementById('admin-shift-overview');
if (!shifts.length) { wrap.innerHTML = '<div style="color:var(--muted)">No data</div>'; return; }

var COLORS = ['#0a7e74', '#7c5cbf', '#185fa5'];
var BG     = ['#e8f5f3', '#ede8f8', '#e8f0fb'];

var html = '';
shifts.forEach(function(shift, idx) {
 var col      = COLORS[idx] || '#0a7e74';
 var bg       = BG[idx]     || '#e8f5f3';
 var staff    = shift.staff || [];
 var active   = staff.filter(function(s){ return s.punchState === 'ACTIVE'; }).length;
 var doneOut  = staff.filter(function(s){ return s.punchState === 'CHECKED_OUT'; }).length;
 var notIn    = staff.filter(function(s){ return s.punchState === 'NOT_PUNCHED'; }).length;
 var total    = staff.length;

 html +=
   '<div style="background:' + bg + ';border:1.5px solid ' + col + '44;'
   + 'border-radius:14px;padding:18px">'
   + '<div style="font-size:.68rem;font-weight:700;text-transform:uppercase;'
   + 'letter-spacing:.1em;color:' + col + '">SHIFT ' + shift.shiftId + '</div>'
   + '<div style="font-weight:700;font-size:1rem;color:var(--text);margin:4px 0 10px">'
   + shift.shiftName + '</div>'

   // Staff count row
   + '<div style="display:flex;gap:8px;flex-wrap:wrap">'
   + statChip(total,   'Total',     col)
   + statChip(active,  'Working',   '#27a96c')
   + statChip(doneOut, 'Checked Out', '#185fa5')
   + statChip(notIn,   'Not Punched', '#d4872a')
   + '</div>'

   + (total === 0
       ? '<div style="color:' + col + ';font-size:.8rem;margin-top:8px;font-weight:600">'
         + 'No staff assigned to this shift today</div>'
       : '')
   + '</div>';
});
wrap.innerHTML = html;
}

function statChip(val, label, col) {
return '<span style="background:' + col + '18;border:1px solid ' + col + '55;color:' + col + ';'
    + 'padding:.2rem .6rem;border-radius:20px;font-size:.72rem;font-weight:700">'
    + val + ' ' + label + '</span>';
}

//── Detailed per-shift staff table ────────────────────────────────────
function renderAdminShiftDetail(shifts) {
var wrap = document.getElementById('admin-shift-detail');
var COLORS = ['#0a7e74', '#7c5cbf', '#185fa5'];

var html = '';
shifts.forEach(function(shift, idx) {
 var staff = shift.staff || [];
 var col   = COLORS[idx] || '#0a7e74';

 html +=
   '<div style="margin-bottom:1.2rem">'
   + '<div style="font-weight:700;font-size:.88rem;color:' + col + ';'
   + 'margin-bottom:.6rem;display:flex;align-items:center;gap:.5rem">'
   + '<span style="width:10px;height:10px;border-radius:50%;background:' + col + ';display:inline-block"></span>'
   + shift.shiftName
   + '<span style="font-weight:400;color:var(--muted);font-size:.78rem">('
   + staff.length + ' staff)</span></div>';

 if (!staff.length) {
   html += '<div style="color:var(--muted);font-size:.82rem;padding:.5rem 0">No staff selected this shift</div>';
 } else {
   html +=
     '<div style="overflow-x:auto">'
     + '<table style="width:100%;border-collapse:collapse;font-size:.83rem">'
     + '<thead><tr style="background:' + col + '18">'
     + '<th style="padding:7px 12px;text-align:left;font-size:.68rem;text-transform:uppercase;'
     + 'letter-spacing:.07em;color:' + col + '">Staff</th>'
     + '<th style="padding:7px 12px;text-align:left;font-size:.68rem;text-transform:uppercase;'
     + 'letter-spacing:.07em;color:' + col + '">Check-In</th>'
     + '<th style="padding:7px 12px;text-align:left;font-size:.68rem;text-transform:uppercase;'
     + 'letter-spacing:.07em;color:' + col + '">Check-Out</th>'
     + '<th style="padding:7px 12px;text-align:left;font-size:.68rem;text-transform:uppercase;'
     + 'letter-spacing:.07em;color:' + col + '">Punctuality</th>'
     + '<th style="padding:7px 12px;text-align:left;font-size:.68rem;text-transform:uppercase;'
     + 'letter-spacing:.07em;color:' + col + '">State</th>'
     + '</tr></thead><tbody>';

   staff.forEach(function(s) {
     // State badge
     var stateBadge =
       s.punchState === 'ACTIVE'
         ? '<span style="background:#e6f5ec;border:1px solid #a8d5b8;color:#155a30;'
           + 'padding:.15rem .55rem;border-radius:20px;font-size:.7rem;font-weight:700">🟢 Working</span>'
       : s.punchState === 'CHECKED_OUT'
         ? '<span style="background:#e8f0fb;border:1px solid #aac4e8;color:#185fa5;'
           + 'padding:.15rem .55rem;border-radius:20px;font-size:.7rem;font-weight:700">✓ Checked Out</span>'
         : '<span style="background:#fff8e6;border:1px solid #f0d080;color:#7a5400;'
           + 'padding:.15rem .55rem;border-radius:20px;font-size:.7rem;font-weight:700">⏳ Not Punched</span>';

     // Punctuality badge
     var punctBadge = s.punchIn
       ? (s.isLate
           ? '<span style="background:#f8d7da;border:1px solid #f1aeb5;color:#721c24;'
             + 'padding:.15rem .55rem;border-radius:20px;font-size:.7rem;font-weight:700">⏰ ' + s.lateBy + '</span>'
           : '<span style="background:#d4edda;border:1px solid #b8dfc5;color:#155724;'
             + 'padding:.15rem .55rem;border-radius:20px;font-size:.7rem;font-weight:700">✅ On Time</span>')
       : '<span style="color:var(--muted);font-size:.78rem">—</span>';

     html +=
       '<tr style="border-bottom:1px solid var(--border)">'
       + '<td style="padding:8px 12px;font-weight:600">'
       + '<span style="width:26px;height:26px;border-radius:50%;background:' + col + '22;'
       + 'display:inline-flex;align-items:center;justify-content:center;font-size:.72rem;'
       + 'font-weight:700;color:' + col + ';margin-right:6px">'
       + s.staffName.substring(0, 1).toUpperCase() + '</span>'
       + s.staffName + '</td>'
       + '<td style="padding:8px 12px;color:#27a96c;font-weight:600;font-family:monospace">'
       + (s.punchIn  ? '☀️ ' + s.punchIn  : '—') + '</td>'
       + '<td style="padding:8px 12px;color:#e05050;font-weight:600;font-family:monospace">'
       + (s.punchOut ? '🌙 ' + s.punchOut : '—') + '</td>'
       + '<td style="padding:8px 12px">' + punctBadge  + '</td>'
       + '<td style="padding:8px 12px">' + stateBadge  + '</td>'
       + '</tr>';
   });

   html += '</tbody></table></div>';
 }
 html += '</div>';
});

wrap.innerHTML = html || '<div style="color:var(--muted);text-align:center;padding:1.5rem">No shifts today</div>';
}

//Auto-refresh every 30 seconds when pane is active
setInterval(function() {
if (document.getElementById('pane-shiftManagement') &&
   document.getElementById('pane-shiftManagement').classList.contains('active')) {
 loadShiftData();
}
}, 30000);

//Hook into switchTab
var _prevAdminSwitchTab = switchTab;
switchTab = function(name, el) {
_prevAdminSwitchTab(name, el);
if (name === 'staffAttendance') loadStaffAttendance(_currentRange);
if (name === 'shiftManagement') loadShiftData();
};


//════════════════════════════════════════════════════════
//LEAVE MANAGEMENT — ADMIN SIDE
//════════════════════════════════════════════════════════

var _adminAllLeaves = [];

//── Load all leaves ───────────────────────────────────
async function loadAdminLeaves() {
var tbody = document.getElementById('admin-leave-body');
if (tbody) tbody.innerHTML =
 '<tr><td colspan="10" style="text-align:center;padding:1.5rem;color:var(--muted)">Loading…</td></tr>';
try {
 var r = await fetch('LeaveServlet?action=allLeaves', { cache: 'no-store' });
 var d = await r.json();
 if (!d.success) {
   if (tbody) tbody.innerHTML = '<tr><td colspan="10" style="text-align:center;color:red;padding:1rem">'
     + (d.message || 'Error') + '</td></tr>';
   return;
 }
 _adminAllLeaves = d.leaves || [];
 renderAdminLeaveStats(_adminAllLeaves);
 renderAdminLeaveTable(_adminAllLeaves);

 // Update sidebar badge
 var sidebarBtn = document.querySelector('[onclick*="leaveManagement"]');
 if (sidebarBtn) {
   var badge = sidebarBtn.querySelector('span[style*="background:var(--amber)"]');
   if (d.pendingCount > 0) {
     if (!badge) {
       badge = document.createElement('span');
       badge.style.cssText = 'margin-left:auto;background:var(--amber);color:#3d2a00;font-size:.65rem;font-weight:700;padding:.1rem .45rem;border-radius:20px';
       sidebarBtn.appendChild(badge);
     }
     badge.textContent = d.pendingCount;
   } else if (badge) { badge.remove(); }
 }
} catch(e) {
 if (tbody) tbody.innerHTML = '<tr><td colspan="10" style="text-align:center;color:red;padding:1rem">'
   + 'Network error: ' + e.message + '</td></tr>';
}
}

//── Render stats ──────────────────────────────────────
function renderAdminLeaveStats(leaves) {
var el = document.getElementById('admin-leave-stats');
if (!el) return;

var pending  = leaves.filter(function(l){ return l.status === 'PENDING';  }).length;
var approved = leaves.filter(function(l){ return l.status === 'APPROVED'; }).length;
var rejected = leaves.filter(function(l){ return l.status === 'REJECTED'; }).length;
var totalApprovedDays = leaves
 .filter(function(l){ return l.status === 'APPROVED'; })
 .reduce(function(s,l){ return s + (l.totalDays || 0); }, 0);

var tiles = [
 { label:'Total',          val: leaves.length,     icon:'📋', col:'#0a7e74', bg:'#e8f5f3' },
 { label:'Pending Review', val: pending,            icon:'⏳', col:'#d4872a', bg:'#fff3cd' },
 { label:'Approved',       val: approved,           icon:'✅', col:'#27a96c', bg:'#d4edda' },
 { label:'Rejected',       val: rejected,           icon:'❌', col:'#e05050', bg:'#f8d7da' },
 { label:'Approved Days',  val: totalApprovedDays,  icon:'📅', col:'#185fa5', bg:'#e8f0fb' }
];

el.innerHTML = tiles.map(function(t) {
 return '<div class="leave-stat-card">'
   + '<div class="al" style="background:' + t.col + '"></div>'
   + '<div style="font-size:1.25rem;margin-bottom:.35rem">' + t.icon + '</div>'
   + '<div style="font-family:\'Playfair Display\',serif;font-size:1.7rem;font-weight:700;color:' + t.col + '">' + t.val + '</div>'
   + '<div style="font-size:.73rem;color:var(--muted);margin-top:.1rem">' + t.label + '</div>'
   + '</div>';
}).join('');
}

//── Filter (client-side) ──────────────────────────────
function adminFilterLeaves() {
var status = (document.getElementById('admin-leave-status-filter') || {}).value || '';
var search = ((document.getElementById('admin-leave-search') || {}).value || '').toLowerCase();

var filtered = _adminAllLeaves.filter(function(l) {
 var matchStatus = !status || l.status === status;
 var matchSearch = !search || (l.staffName || '').toLowerCase().includes(search);
 return matchStatus && matchSearch;
});
renderAdminLeaveTable(filtered);
}

//── Render table ──────────────────────────────────────
function renderAdminLeaveTable(leaves) {
var tbody = document.getElementById('admin-leave-body');
var count = document.getElementById('admin-leave-count');
if (count) count.textContent = leaves.length + ' record' + (leaves.length !== 1 ? 's' : '');
if (!tbody) return;

if (!leaves.length) {
 tbody.innerHTML = '<tr><td colspan="10" style="text-align:center;padding:2rem;color:var(--muted)">No leave requests found.</td></tr>';
 return;
}

tbody.innerHTML = leaves.map(function(l) {

 // Status badge
 var statusBadge =
   l.status === 'PENDING'  ? '<span class="l-badge l-pending">⏳ Pending</span>'  :
   l.status === 'APPROVED' ? '<span class="l-badge l-approved">✅ Approved</span>' :
                             '<span class="l-badge l-rejected">❌ Rejected</span>';

 if (l.reviewedAt) {
   statusBadge += '<div style="font-size:.68rem;color:var(--muted);margin-top:2px">'
     + l.reviewedAt.substring(0,10) + '</div>';
 }

 // Actions
 var actions;
 if (l.status === 'PENDING') {
   actions =
     '<div style="display:flex;flex-direction:column;gap:.35rem">'
     + '<button onclick="adminApproveLeave(' + l.leaveId + ')" '
     + 'style="padding:.3rem .75rem;border-radius:7px;border:none;background:#27a96c;'
     + 'color:#fff;font-size:.74rem;font-weight:700;cursor:pointer;'
     + 'font-family:\'DM Sans\',sans-serif;transition:opacity .2s"'
     + ' onmouseover="this.style.opacity=\'.8\'" onmouseout="this.style.opacity=\'1\'">'
     + '✅ Approve</button>'
     + '<button onclick="openAdminRejectModal(' + l.leaveId + ',\''
     + adminEscJs(l.staffName) + '\')" '
     + 'style="padding:.3rem .75rem;border-radius:7px;border:none;background:#e05050;'
     + 'color:#fff;font-size:.74rem;font-weight:700;cursor:pointer;'
     + 'font-family:\'DM Sans\',sans-serif;transition:opacity .2s"'
     + ' onmouseover="this.style.opacity=\'.8\'" onmouseout="this.style.opacity=\'1\'">'
     + '❌ Reject</button>'
     + '</div>';
 } else if (l.status === 'APPROVED') {
   actions = '<span style="font-size:.78rem;color:#155724;font-weight:600">'
     + '✓ by ' + adminEscHtml(l.reviewedByName || 'Admin') + '</span>';
 } else {
   actions = '<span style="font-size:.76rem;color:#721c24">'
     + (l.rejectionReason
         ? '📋 ' + adminEscHtml(l.rejectionReason.substring(0, 60))
           + (l.rejectionReason.length > 60 ? '…' : '')
         : 'Rejected')
     + '</span>';
 }

 return '<tr data-id="' + l.leaveId + '" class="admin-leave-row">'
   + '<td style="color:var(--muted);font-size:.78rem">#' + l.leaveId + '</td>'
   + '<td style="font-weight:600"><span class="av">'
     + (l.staffName || '?').substring(0,1).toUpperCase()
     + '</span>' + adminEscHtml(l.staffName || '—') + '</td>'
   + '<td><span class="lt-badge lt-' + l.leaveType + '">' + l.leaveTypeLabel + '</span></td>'
   + '<td style="font-family:monospace;color:var(--primary);font-weight:600">' + (l.fromDate || '—') + '</td>'
   + '<td style="font-family:monospace;color:var(--primary-dk);font-weight:600">' + (l.toDate || '—') + '</td>'
   + '<td style="font-weight:700">' + l.totalDays + ' d</td>'
   + '<td style="font-size:.81rem;max-width:150px;line-height:1.4">' + adminEscHtml(l.reason || '—') + '</td>'
   + '<td style="font-size:.76rem;color:var(--muted)">' + (l.appliedAt ? l.appliedAt.substring(0,10) : '—') + '</td>'
   + '<td>' + statusBadge + '</td>'
   + '<td>' + actions + '</td>'
   + '</tr>';
}).join('');
}

//── Approve ───────────────────────────────────────────
async function adminApproveLeave(leaveId) {
if (!confirm('Approve this leave request?')) return;
try {
 var params = new URLSearchParams({ action: 'approve', leaveId: leaveId });
 var r = await fetch('LeaveServlet', { method: 'POST', body: params });
 var d = await r.json();
 alert(d.message);
 if (d.success) loadAdminLeaves();
} catch(e) { alert('Error: ' + e.message); }
}

//── Reject modal ──────────────────────────────────────
//── Reject modal ──────────────────────────────────────
function openAdminRejectModal(leaveId, staffName) {
  document.getElementById('admin-reject-leave-id').value = leaveId;
  document.getElementById('admin-reject-staff-name').textContent = staffName;
  document.getElementById('admin-reject-avatar').textContent = staffName ? staffName.charAt(0).toUpperCase() : '?';
  document.getElementById('admin-reject-reason').value = '';
  document.getElementById('admin-reject-char').textContent = '0/300';
  document.getElementById('adminLeaveRejectModal').style.display = 'flex';
}

function closeAdminRejectModal() {
  document.getElementById('adminLeaveRejectModal').style.display = 'none';
}

// Close modal when clicking background spacer
var rejectModalEl = document.getElementById('adminLeaveRejectModal');
if (rejectModalEl) {
  rejectModalEl.addEventListener('click', function(e) {
    if (e.target === this) closeAdminRejectModal();
  });
}

// Live character counter logic to prevent script crashing
var rejectReasonInput = document.getElementById('admin-reject-reason');
if (rejectReasonInput) {
  rejectReasonInput.addEventListener('input', function() {
    var charCount = this.value.length;
    var counterEl = document.getElementById('admin-reject-char');
    if (counterEl) counterEl.textContent = charCount + '/300';
  });
}

async function submitAdminReject() {
  var leaveId = document.getElementById('admin-reject-leave-id').value;
  var reason  = document.getElementById('admin-reject-reason').value.trim();
  
  if (!reason) { 
    alert('Please enter a rejection reason'); 
    return; 
  }
  
  try {
    var params = new URLSearchParams({
      action: 'reject', 
      leaveId: leaveId, 
      rejectionReason: reason
    });
    
    var r = await fetch('LeaveServlet', { method: 'POST', body: params });
    var d = await r.json();
    
    alert(d.message);
    
    if (d.success) { 
      closeAdminRejectModal(); 
      
      // Force table fresh reload and run filter logic to display changes instantly
      await loadAdminLeaves(); 
      if (typeof adminFilterLeaves === 'function') {
        adminFilterLeaves();
      }
    }
  } catch(e) { 
    alert('Error: ' + e.message); 
  }
}
//── Utility ───────────────────────────────────────────
function adminEscHtml(s) {
if (!s) return '';
return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;');
}
function adminEscJs(s) {
if (!s) return '';
return s.replace(/\\/g,'\\\\').replace(/'/g,"\\'");
}

//── Hook into admin tab switch ────────────────────────
(function() {
var _prevAdmin = switchTab;
switchTab = function(name, el) {
 _prevAdmin(name, el);
 if (name === 'leaveManagement') loadAdminLeaves();
};
})();

//── Shared CSS classes (if not already added from staff snippet) ──────
//These are shared between admin + staff snippets; only injected once.
if (!document.getElementById('leave-shared-styles')) {
var s = document.createElement('style');
s.id = 'leave-shared-styles';
s.textContent =
 '.l-badge{padding:.22rem .65rem;border-radius:20px;font-size:.72rem;font-weight:700;letter-spacing:.04em;display:inline-flex;align-items:center;gap:.3rem}'
 +'.l-pending{background:#fff3cd;color:#856404;border:1px solid #ffeaa7}'
 +'.l-approved{background:#d4edda;color:#155724;border:1px solid #b8dfc5}'
 +'.l-rejected{background:#f8d7da;color:#721c24;border:1px solid #f1aeb5}'
 +'.lt-badge{padding:.18rem .5rem;border-radius:5px;font-size:.7rem;font-weight:700;text-transform:uppercase;letter-spacing:.05em}'
 +'.lt-SICK{background:#fde8e8;color:#8b1a1a}'
 +'.lt-CASUAL{background:#e8f5e9;color:#1b5e20}'
 +'.lt-EARNED{background:#fff8e1;color:#e65100}'
 +'.lt-EMERGENCY{background:#fce4ec;color:#880e4f}'
 +'.lt-OTHER{background:#ede7f6;color:#311b92}'
 +'.leave-stat-card{background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:1rem 1.1rem;position:relative;overflow:hidden;text-align:center}'
 +'.leave-stat-card .al{position:absolute;top:0;left:0;right:0;height:3px;border-radius:12px 12px 0 0}'
 +'@keyframes leaveModalPop{from{opacity:0;transform:scale(.95) translateY(12px)}to{opacity:1;transform:none}}';
document.head.appendChild(s);
}
//── Bill alert badge ──────────────────────────────────
function loadBillAlertCount() {
    fetch('billAlert?action=count', { cache: 'no-store' })
        .then(function(r) { return r.json(); })
        .then(function(d) {
            var badge = document.getElementById('bill-alert-badge');
            if (!badge) return;
            if (d.count > 0) {
                badge.textContent   = d.count;
                badge.style.display = 'inline-block';
            } else {
                badge.style.display = 'none';
            }
        })
        .catch(function() {});
}
loadBillAlertCount();
setInterval(loadBillAlertCount, 30000);
//════════════════════════════════════════════════════════════════
//ADMIN NOTIFICATION BELL
//════════════════════════════════════════════════════════════════

var _notifOpen = false;

function notifMeta(type) {
    var map = {
        SHIFT_BOOKED:  { icon: '📅', bg: '#e8f5f3' },
        CHECK_IN:      { icon: '☀️', bg: '#e6f5ec' },
        CHECK_OUT:     { icon: '🌙', bg: '#e8f0fb' },
        AUTO_CHECKOUT: { icon: '⏻',  bg: '#fdf0ee' },
        BREAK_IN:      { icon: '⏸', bg: '#fff8e6' },
        BREAK_OUT:     { icon: '▶️', bg: '#e8f5f3' },
        LEAVE_REQUEST: { icon: '🗓️', bg: '#fff3cd' },
        LOW_STOCK:     { icon: '⚠️', bg: '#fdf0ee' }
    };
    return map[type] || { icon: '🔔', bg: '#f4f6f5' };
}

function renderNotifItem(n) {
    var m = notifMeta(n.type);
    var nid = n.id;
    var isUnread = (n.isRead === 0 || n.isRead === false);
    var bodyHtml = n.body
        ? '<div class="notif-sub">' + escHtml(n.body) + '</div>'
        : '';
    return '<div class="notif-item' + (isUnread ? ' unread' : '') + '" '
        + 'id="notif-item-' + nid + '" '
        + 'data-nid="' + nid + '" '
        + 'data-read="' + (isUnread ? '0' : '1') + '" '
        + 'onclick="handleNotifClick(event, ' + nid + ')" '
        + 'style="cursor:pointer">'
        + '<div class="notif-icon" style="background:' + m.bg + '">' + m.icon + '</div>'
        + '<div class="notif-body">'
        +   '<div class="notif-title">' + escHtml(n.title) + '</div>'
        +   bodyHtml
        +   '<div class="notif-time">' + escHtml(n.time || '') + '</div>'
        + '</div>'
        + (isUnread ? '<div class="notif-unread-dot" id="dot-' + nid + '"></div>' : '')
        + '</div>';
}

// ── Dedicated click handler on each notif item — bypasses backdrop issues
function handleNotifClick(e, nid) {
    e.stopPropagation();   // don't let it bubble to the document close-panel listener
    var el = document.getElementById('notif-item-' + nid);
    markOneRead(nid, el);
}

function markOneRead(id, el) {
    if (!el || el.getAttribute('data-read') === '1') return;

    // Immediate visual update
    el.setAttribute('data-read', '1');
    el.classList.remove('unread');
    var dot = document.getElementById('dot-' + id);
    if (dot) dot.remove();

    // Bell counter
    var countEl = document.getElementById('bell-count');
    if (countEl && countEl.classList.contains('show')) {
        var next = Math.max(0, (parseInt(countEl.textContent, 10) || 0) - 1);
        if (next === 0) {
            countEl.classList.remove('show');
            countEl.textContent = '';
        } else {
            countEl.textContent = String(next > 99 ? '99+' : next);
        }
    }

    // Header label
    var lbl = document.getElementById('notif-unread-label');
    if (lbl) {
        var rem = (countEl && countEl.classList.contains('show'))
            ? parseInt(countEl.textContent, 10) || 0 : 0;
        lbl.textContent = rem > 0 ? '(' + rem + ' unread)' : '';
    }

    // Server update
    var params = new URLSearchParams({ action: 'markRead', id: String(id) });
    fetch('AdminNotificationServlet', {
        method: 'POST',
        body: params,
        cache: 'no-store'
    }).catch(function(e) { console.error('markRead failed:', e); });
}

async function loadNotifList() {
    try {
        var resp = await fetch('AdminNotificationServlet?action=list', { cache: 'no-store' });
        var data = await resp.json();
        if (!data.success) return;

        updateBellCount(data.unread);

        var list = document.getElementById('notif-list');
        if (!data.notifications || data.notifications.length === 0) {
            list.innerHTML = '<div class="notif-empty">No notifications yet.</div>';
            return;
        }

        list.innerHTML = data.notifications.map(renderNotifItem).join('');

        var lbl = document.getElementById('notif-unread-label');
        if (lbl) lbl.textContent = data.unread > 0 ? '(' + data.unread + ' unread)' : '';

    } catch(e) {
        console.error('loadNotifList error:', e);
    }
}

// ── Single document listener ONLY for outside-click to close panel
document.addEventListener('click', function(e) {
    var bellBtn = document.getElementById('notif-bell-btn');
    var panel   = document.getElementById('notif-panel');

    // Bell button toggle
    if (bellBtn && (e.target === bellBtn || bellBtn.contains(e.target))) {
        _notifOpen ? closeNotifPanel() : openNotifPanel();
        return;
    }

    // Click outside the panel while open → close
    if (_notifOpen && panel && !panel.contains(e.target)) {
        closeNotifPanel();
    }
});

function openNotifPanel() {
    _notifOpen = true;
    document.getElementById('notif-panel').classList.add('open');
    loadNotifList();
}

function closeNotifPanel() {
    _notifOpen = false;
    document.getElementById('notif-panel').classList.remove('open');
}

function toggleNotifPanel(e) {
    if (e) e.stopPropagation();
    _notifOpen ? closeNotifPanel() : openNotifPanel();
}

async function markAllRead() {
    try {
        await fetch('AdminNotificationServlet?action=markAllRead',
                    { method: 'POST', cache: 'no-store' });
        updateBellCount(0);
        var lbl = document.getElementById('notif-unread-label');
        if (lbl) lbl.textContent = '';
        document.querySelectorAll('.notif-item.unread').forEach(function(el) {
            el.classList.remove('unread');
            el.setAttribute('data-read', '1');
            var dot = el.querySelector('.notif-unread-dot');
            if (dot) dot.remove();
        });
    } catch(e) { console.error('markAllRead error:', e); }
}

async function refreshNotifCount() {
    try {
        var r = await fetch('AdminNotificationServlet?action=count', { cache: 'no-store' });
        var d = await r.json();
        updateBellCount(d.count || 0);
    } catch(e) {}
}

function updateBellCount(n) {
    var el = document.getElementById('bell-count');
    if (!el) return;
    if (n > 0) {
        el.textContent = n > 99 ? '99+' : String(n);
        el.classList.add('show');
    } else {
        el.classList.remove('show');
        el.textContent = '';
    }
}

function escHtml(s) {
    if (!s) return '';
    return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

refreshNotifCount();
setInterval(refreshNotifCount, 30000);
</script>

</body>
</html>
