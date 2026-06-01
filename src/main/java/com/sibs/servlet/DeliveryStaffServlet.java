package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.DeliveryDAO;
import com.sibs.dao.SlotDAO;
import com.sibs.model.DeliveryAssignment;
import com.sibs.model.User;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

import java.io.IOException;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import com.sibs.dao.WalletDAO;
import java.sql.Timestamp;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Time;
/**
 * FIXES applied:
 * 1. All active-order checks use delivery_staff_id (not staff_id)
 * 2. handleDashboard active-order check uses delivery_staff_id
 * 3. handleGoOnBreak uses delivery_staff_id
 * 4. Consistent redirect paths (never raw JSP)
 */
public class DeliveryStaffServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        String action = req.getParameter("action");
        if (action == null) action = "";

        switch (action) {
            case "login":
                req.getRequestDispatcher("deliveryLogin.jsp").forward(req, resp);
                break;
            case "viewDelivery":
                handleViewDelivery(req, resp);
                break;
            case "wallet":
                handleWallet(req, resp);
                break;
            case "attendance":
                handleAttendance(req, resp);
                break;
            case "earnings":
                handleEarnings(req, resp);
                break;
            case "checkPaymentStatus": {
                resp.setContentType("application/json");
                try {
                    int assignmentId = Integer.parseInt(req.getParameter("assignmentId"));
                    boolean paidOnline = new DeliveryDAO().checkIfCustomerPaidOnline(assignmentId);
                    resp.getWriter().write("{\"paidOnline\":" + paidOnline + "}");
                } catch (Exception e) {
                    resp.getWriter().write("{\"paidOnline\":false}");
                }
                break;
            }
            case "slotSummary": {
                Integer sid = staffId(req.getSession(false));
                if (sid == null) {
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"success\":false,\"message\":\"Not logged in\"}");
                    break;
                }
                try {
                    com.sibs.dao.SlotDAO slotDAO = new com.sibs.dao.SlotDAO();
                    java.util.List<java.util.Map<String, Object>> slots = slotDAO.getTodaySlotSummary(sid);
                    StringBuilder sb = new StringBuilder("{\"success\":true,\"slots\":[");
                    boolean first = true;
                    for (java.util.Map<String, Object> s : slots) {
                        if (!first) sb.append(",");
                        first = false;
                        String label = s.get("label") != null
                            ? ((String) s.get("label")).replace("\\", "\\\\").replace("\"", "\\\"") : "";
                        sb.append("{")
                          .append("\"bookingId\":").append(s.get("bookingId")).append(",")
                          .append("\"slotId\":").append(s.get("slotId")).append(",")
                          .append("\"label\":\"").append(label).append("\",")
                          .append("\"startTime\":\"").append(s.get("startTime")).append("\",")
                          .append("\"endTime\":\"").append(s.get("endTime")).append("\",")
                          .append("\"status\":\"").append(s.get("status")).append("\",")
                          .append("\"deliveriesDone\":").append(s.get("deliveriesDone")).append(",")
                          .append("\"bonusPaid\":").append(s.get("bonusPaid")).append(",")
                          .append("\"breakMinutes\":").append(s.get("breakMinutes"))
                          .append("}");
                    }
                    sb.append("]}");
                    resp.setContentType("application/json");
                    resp.getWriter().print(sb);
                } catch (Exception e) {
                    e.printStackTrace();
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"success\":false,\"message\":\"" + e.getMessage() + "\"}");
                }
                break;
            }
            case "slotHistory": {
                Integer sid = staffId(req.getSession(false));
                if (sid == null) {
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"success\":false}");
                    break;
                }
                String dateParam = req.getParameter("date");
                try {
                    java.time.LocalDate date = dateParam != null
                        ? java.time.LocalDate.parse(dateParam)
                        : java.time.LocalDate.now();

                    String sql =
                        "SELECT ssb.booking_id, ssb.slot_id, ssb.status, " +
                        "       ssb.deliveries_done, ssb.bonus_paid, ssb.break_minutes, " +
                        "       ds.label, ds.start_time, ds.end_time " +
                        "FROM staff_slot_bookings ssb " +
                        "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
                        "WHERE ssb.staff_id = ? AND ssb.booking_date = ? " +
                        "  AND ssb.status NOT IN ('CANCELLED') " +
                        "ORDER BY ds.start_time";

                    StringBuilder sb2 = new StringBuilder("{\"success\":true,\"slots\":[");
                    boolean f2 = true;
                    try (java.sql.Connection c = DBConnection.getConnection();
                         java.sql.PreparedStatement ps = c.prepareStatement(sql)) {
                        ps.setInt(1, sid);
                        ps.setDate(2, java.sql.Date.valueOf(date));
                        java.sql.ResultSet rs = ps.executeQuery();
                        while (rs.next()) {
                            if (!f2) sb2.append(",");
                            f2 = false;
                            String lbl = rs.getString("label");
                            if (lbl == null) lbl = "";
                            lbl = lbl.replace("\\","\\\\").replace("\"","\\\"");
                            sb2.append("{")
                               .append("\"bookingId\":").append(rs.getInt("booking_id")).append(",")
                               .append("\"slotId\":").append(rs.getInt("slot_id")).append(",")
                               .append("\"label\":\"").append(lbl).append("\",")
                               .append("\"startTime\":\"").append(rs.getTime("start_time").toLocalTime()).append("\",")
                               .append("\"endTime\":\"").append(rs.getTime("end_time").toLocalTime()).append("\",")
                               .append("\"status\":\"").append(rs.getString("status")).append("\",")
                               .append("\"deliveriesDone\":").append(rs.getInt("deliveries_done")).append(",")
                               .append("\"bonusPaid\":").append(rs.getBoolean("bonus_paid")).append(",")
                               .append("\"breakMinutes\":").append(rs.getInt("break_minutes"))
                               .append("}");
                        }
                    }
                    sb2.append("]}");
                    resp.setContentType("application/json");
                    resp.getWriter().print(sb2);
                } catch (Exception e) {
                    e.printStackTrace();
                    resp.setContentType("application/json");
                    resp.getWriter().write("{\"success\":false,\"message\":\"" + e.getMessage() + "\"}");
                }
                break;
            }
            case "timerStart": {
                resp.setContentType("application/json");
                resp.setCharacterEncoding("UTF-8");
                java.io.PrintWriter out = resp.getWriter();
                try {
                    Integer sid = staffId(req.getSession(false));
                    if (sid == null) { out.write("{\"startEpoch\":0}"); break; }

                    long epochMs = 0;
                    try (Connection c = DBConnection.getConnection();
                         PreparedStatement ps = c.prepareStatement(
                             "SELECT punched_in_at FROM users WHERE id=?")) {
                        ps.setInt(1, sid);
                        ResultSet rs = ps.executeQuery();
                        if (rs.next()) {
                            java.sql.Timestamp ts = rs.getTimestamp("punched_in_at");
                            if (ts != null) epochMs = ts.getTime();
                        }
                    }
                    if (epochMs == 0) epochMs = System.currentTimeMillis();
                    out.write("{\"startEpoch\":" + epochMs + "}");
                } catch (Exception e) {
                    e.printStackTrace();
                    try { out.write("{\"startEpoch\":0,\"error\":\"" + e.getMessage().replace("\"","'") + "\"}"); } catch(Exception ignored){}
                }
                break;
            }
            case "breakTimerStart": {
                HttpSession session = req.getSession(false);
                Integer sid = staffId(session);
                resp.setContentType("application/json");
                if (sid == null) { resp.getWriter().write("{\"breakEpoch\":0,\"autoOfflined\":false}"); break; }

                try { autoOfflineIfBreakExceeded(sid); } catch (Exception ignored) {}

                // Check if auto-offlined
                String nowStatus = "";
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(
                         "SELECT status FROM users WHERE id=?")) {
                    ps.setInt(1, sid);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) nowStatus = rs.getString("status");
                    if (nowStatus == null) nowStatus = "";
                } catch (Exception ignored) {}

                if (!"BREAK".equals(nowStatus)) {
                    resp.getWriter().write("{\"breakEpoch\":0,\"autoOfflined\":true}");
                    break;
                }

                long breakEpoch = 0;
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(
                         "SELECT break_start FROM break_logs " +
                         "WHERE staff_id=? AND break_end IS NULL " +
                         "ORDER BY break_start DESC LIMIT 1")) {
                    ps.setInt(1, sid);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next() && rs.getTimestamp("break_start") != null)
                        breakEpoch = rs.getTimestamp("break_start").getTime();
                } catch (Exception e) { e.printStackTrace(); }

                if (breakEpoch == 0) breakEpoch = System.currentTimeMillis();
                resp.getWriter().write("{\"breakEpoch\":" + breakEpoch + ",\"autoOfflined\":false}");
                break;
            }
            default:
                handleDashboard(req, resp);
                break;
        }
    }
    private void autoOfflineIfBreakExceeded(int sid) {
        try (Connection c = DBConnection.getConnection()) {
            // Check if staff is on BREAK and break_start > 10 min ago
            long breakMs = 0;
            try (PreparedStatement ps = c.prepareStatement(
                    "SELECT TIMESTAMPDIFF(SECOND, break_start, NOW()) AS secs " +
                    "FROM break_logs WHERE staff_id=? AND break_end IS NULL " +
                    "ORDER BY break_start DESC LIMIT 1")) {
                ps.setInt(1, sid);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) breakMs = rs.getLong("secs");
            }
            if (breakMs < 600) return; // under 10 min, do nothing

            // Close the open break log
            try (PreparedStatement ps = c.prepareStatement(
                    "UPDATE break_logs SET break_end=NOW() " +
                    "WHERE staff_id=? AND break_end IS NULL")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }

         // Set status to OFFLINE
            try (PreparedStatement ps = c.prepareStatement(
                    "UPDATE users SET status='OFFLINE', is_online=0 WHERE id=?")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }

            // ✅ Mark the slot BLOCKED — this is what was missing
            try (PreparedStatement ps = c.prepareStatement(
                    "UPDATE staff_slot_bookings ssb " +
                    "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
                    "SET ssb.status = 'BLOCKED' " +
                    "WHERE ssb.staff_id = ? " +
                    "  AND ssb.booking_date = CURDATE() " +
                    "  AND ssb.status IN ('BOOKED','ACTIVE') " +
                    "  AND ds.start_time <= CURTIME() " +
                    "  AND ds.end_time > CURTIME()")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }
         // Fetch staff name for notification
            String staffName = "Staff";
            try (PreparedStatement np = c.prepareStatement(
                    "SELECT CONCAT(first_name, ' ', last_name) AS full_name FROM users WHERE id=?")) {
                np.setInt(1, sid);
                ResultSet nr = np.executeQuery();
                if (nr.next()) staffName = nr.getString("full_name");
            } catch (Exception ignored) {}

            insertStaffNotif(c, null, "AUTO_OFFLINE",
                staffName + " (#" + sid + ") Auto-Offlined (Break > 10 min)",
                "Break exceeded 10 minutes · Auto-offlined at " +
                java.time.LocalTime.now().format(
                    java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

            insertDeliveryNotif(c, sid, "AUTO_OFFLINE",
                "⏰ You Were Taken Offline Automatically",
                "Your break exceeded 10 minutes. You have been taken offline. " +
                "Please go online again when you are ready.");
            try {
                String staffEmail = null, staffFirstName = null;
                try (PreparedStatement ep = c.prepareStatement(
                        "SELECT email, first_name FROM users WHERE id=?")) {
                    ep.setInt(1, sid);
                    java.sql.ResultSet er = ep.executeQuery();
                    if (er.next()) {
                        staffEmail     = er.getString("email");
                        staffFirstName = er.getString("first_name");
                    }
                }
                if (staffEmail != null) {
                    final String fe = staffEmail, fn = staffFirstName;
                    new Thread(() ->
                        com.sibs.dao.EmailService.sendAutoOfflineNotification(
                            fe, fn,
                            "Your break exceeded 10 minutes. You have been automatically taken offline.",
                            java.time.LocalTime.now().format(java.time.format.DateTimeFormatter.ofPattern("hh:mm a"))
                        )
                    ).start();
                }
            } catch (Exception ignored) {}
            System.out.println("[autoOffline] Staff " + sid + " taken offline — break exceeded 10 min");
        } catch (Exception e) {
            e.printStackTrace();
        }
    }
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        String action = req.getParameter("action");
        if (action == null) action = "";

        switch (action) {
            case "login":           handleLogin(req, resp);           break;
            case "logout":          handleLogout(req, resp);          break;
            case "punchIn":         handlePunchIn(req, resp);         break;
            case "punchOut":        handlePunchOut(req, resp);        break;
            case "pickUp":          handlePickUp(req, resp);          break;
            case "outForDelivery":  handleOutForDelivery(req, resp);  break;
            case "deliver":         handleDeliver(req, resp);         break;
            case "updateLocation":  handleUpdateLocation(req, resp);  break;
            case "codPaidByQr":     handleCodPaidByQr(req, resp);     break;
           
            case "goOnBreak":       handleGoOnBreak(req, resp);       break;
            case "resumeFromBreak": handleResumeFromBreak(req, resp); break;
            case "goOffline":       handleGoOffline(req, resp);       break;
            case "markAvailable":   handleMarkAvailable(req, resp);   break;
            case "dismissNotif": handleDismissNotif(req, resp); break;
            case "requestWithdrawal": handleRequestWithdrawal(req, resp); break; 
            case "topUpWallet":
                handleTopUpWalletCreate(req, resp);
                break;
            case "topUpSuccess":
                handleTopUpWalletSuccess(req, resp);
                break;
            default:
                resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }
    private static final String RZP_KEY_ID     = "rzp_test_SsFXlDZxUx9KqR";
    private static final String RZP_KEY_SECRET = "om5jXDZncESPuavtk4aKlFaC";

    private void handleTopUpWalletCreate(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        Integer staffId = (Integer) req.getSession(false).getAttribute("deliveryStaffId");
        if (staffId == null) { resp.sendError(401); return; }

        resp.setContentType("application/json;charset=UTF-8");

        try {
            String amountParam = req.getParameter("amount");
            if (amountParam == null || amountParam.isBlank()) {
                resp.getWriter().write("{\"error\":\"Amount is required.\"}");
                return;
            }

            BigDecimal amount = new BigDecimal(amountParam);
            if (amount.compareTo(new BigDecimal("10")) < 0) {
                resp.getWriter().write("{\"error\":\"Minimum top-up is ₹10.\"}");
                return;
            }

            long paise = amount.multiply(BigDecimal.valueOf(100)).longValue();

            org.json.JSONObject orderReq = new org.json.JSONObject();
            orderReq.put("amount",   paise);
            orderReq.put("currency", "INR");
            orderReq.put("receipt",  "wallet_topup_" + staffId + "_" + System.currentTimeMillis());

            java.net.URL url = new java.net.URL("https://api.razorpay.com/v1/orders");
            java.net.HttpURLConnection conn = (java.net.HttpURLConnection) url.openConnection();
            conn.setRequestMethod("POST");
            conn.setRequestProperty("Content-Type", "application/json");
            conn.setRequestProperty("Accept", "application/json");
            conn.setConnectTimeout(10_000);
            conn.setReadTimeout(10_000);

            String auth = java.util.Base64.getEncoder().encodeToString(
                (RZP_KEY_ID + ":" + RZP_KEY_SECRET)
                    .getBytes(java.nio.charset.StandardCharsets.UTF_8));
            conn.setRequestProperty("Authorization", "Basic " + auth);
            conn.setDoOutput(true);

            byte[] body = orderReq.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8);
            conn.setRequestProperty("Content-Length", String.valueOf(body.length));
            conn.getOutputStream().write(body);
            conn.getOutputStream().flush();

            int statusCode = conn.getResponseCode();

            if (statusCode != 200) {
                String errBody = "";
                try {
                    errBody = new String(conn.getErrorStream().readAllBytes(),
                                         java.nio.charset.StandardCharsets.UTF_8);
                } catch (Exception ignored) {}
                System.err.println("Razorpay error " + statusCode + ": " + errBody);
                resp.getWriter().write("{\"error\":\"Payment gateway error (" + statusCode + "). Please try again.\"}");
                return;
            }

            byte[] bytes = conn.getInputStream().readAllBytes();
            org.json.JSONObject rzp = new org.json.JSONObject(
                new String(bytes, java.nio.charset.StandardCharsets.UTF_8));

            org.json.JSONObject result = new org.json.JSONObject();
            result.put("rzp_order_id", rzp.getString("id"));
            result.put("key_id",       RZP_KEY_ID);   // ← fixed
            result.put("amount",       paise);
            result.put("currency",     "INR");

            resp.getWriter().write(result.toString());

        } catch (Exception e) {
            e.printStackTrace();
            resp.getWriter().write("{\"error\":\"Server error: " +
                e.getMessage().replace("\"", "'") + "\"}");
        }
    }

    private void handleTopUpWalletSuccess(HttpServletRequest req, HttpServletResponse resp)
            throws IOException, jakarta.servlet.ServletException {
        Integer staffId = (Integer) req.getSession(false).getAttribute("deliveryStaffId");
        if (staffId == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }

        try {
            String paymentId = req.getParameter("razorpay_payment_id");
            String orderId   = req.getParameter("razorpay_order_id");
            String signature = req.getParameter("razorpay_signature");
            String amountStr = req.getParameter("topup_amount");

            // Verify HMAC — use the same secret as order creation
            String payload = orderId + "|" + paymentId;
            javax.crypto.Mac mac = javax.crypto.Mac.getInstance("HmacSHA256");
            mac.init(new javax.crypto.spec.SecretKeySpec(
                RZP_KEY_SECRET.getBytes(java.nio.charset.StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] hash = mac.doFinal(payload.getBytes(java.nio.charset.StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) sb.append(String.format("%02x", b));
            if (!sb.toString().equals(signature)) {
                resp.sendRedirect(req.getContextPath() + "/delivery?msg=topUpFailed"); return;
            }

            BigDecimal amount = new BigDecimal(amountStr);
            new com.sibs.dao.WalletDAO().adminCredit(staffId, amount,
                "Wallet top-up via Razorpay | txn:" + paymentId);

            try (java.sql.Connection c = com.sibs.dao.DBConnection.getConnection();
                 java.sql.PreparedStatement p = c.prepareStatement(
                     "UPDATE users SET is_online=1, status='ONLINE', " +
                     "punched_in_at=COALESCE(punched_in_at, NOW()) WHERE id=?")) {
                p.setInt(1, staffId);
                p.executeUpdate();
            }

            resp.sendRedirect(req.getContextPath() + "/delivery?msg=topUpSuccess");

        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery?msg=topUpError");
        }
    }
    private void handleDismissNotif(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            int notifId = Integer.parseInt(req.getParameter("notifId"));
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(
                     "UPDATE staff_notifications SET is_read = 1 " +
                     "WHERE id = ? AND staff_id = ?")) {
                ps.setInt(1, notifId);
                ps.setInt(2, sid);
                ps.executeUpdate();
            }
        } catch (Exception e) { e.printStackTrace(); }
        resp.sendRedirect(req.getContextPath() + "/delivery");
    }
    // ── GO ON BREAK ───────────────────────────────────────────────────────
    private void handleGoOnBreak(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
   

    	    HttpSession session = req.getSession(false);
    	    Integer staffId = staffId(session);
    	    if (staffId == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }

    	    // ── 2-break limit ─────────────────────────────────────────────────
    	    try (Connection c = DBConnection.getConnection();
    	         PreparedStatement ps = c.prepareStatement(
    	             "SELECT COUNT(*) FROM break_logs " +
    	             "WHERE staff_id = ? AND DATE(break_start) = CURDATE()")) {
    	        ps.setInt(1, staffId);
    	        ResultSet rs = ps.executeQuery();
    	        if (rs.next() && rs.getInt(1) >= 2) {
    	            resp.sendRedirect(req.getContextPath() + "/delivery?err=breakLimitReached");
    	            return;
    	        }
    	    } catch (Exception e) { e.printStackTrace(); }

        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT COUNT(*) FROM delivery_assignments " +
                		 "WHERE delivery_staff_id=? AND delivery_status NOT IN ('DELIVERED','CANCELLED','CANCEL_REQUESTED')")) {
            ps.setInt(1, sid);
            ResultSet rs = ps.executeQuery();
            if (rs.next() && rs.getInt(1) > 0) {
                resp.sendRedirect(req.getContextPath() + "/delivery?err=cannotBreak");
                return;
            }
        } catch (Exception e) { e.printStackTrace(); }

        try (Connection conn = DBConnection.getConnection()) {
            // Update user status
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE users SET status='BREAK', is_online=0 WHERE id=?")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }
            // ✅ Insert break_logs entry
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO break_logs (staff_id, break_start, work_date) VALUES (?, NOW(), CURDATE())")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }
            String staffName = (String) session.getAttribute("deliveryStaffName");

         // Admin panel notification — add ID
         insertStaffNotif(conn, null, "BREAK_START",
             staffName + " (#" + sid + ") started a Break",
             "Break started · " + java.time.LocalTime.now().format(
                 java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

         // ➕ Delivery staff personal notification
         insertDeliveryNotif(conn, sid, "STATUS_CHANGE",
             "⏸ You Are On Break",
             "Break started at " + java.time.LocalTime.now().format(
                 java.time.format.DateTimeFormatter.ofPattern("hh:mm a")) +
             ". Remember: breaks over 10 minutes will block your slot.");
        } catch (Exception e) { e.printStackTrace(); }

        resp.sendRedirect(req.getContextPath() + "/delivery");
    }
    // ── RESUME FROM BREAK ─────────────────────────────────────────────────
    private void handleResumeFromBreak(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }

        try (Connection conn = DBConnection.getConnection()) {
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE users SET status='ONLINE', is_online=1 WHERE id=?")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE break_logs SET break_end=NOW() " +
                    "WHERE staff_id=? AND break_end IS NULL ORDER BY break_start DESC LIMIT 1")) {
                ps.setInt(1, sid);
                ps.executeUpdate();
            }
        } catch (Exception e) { e.printStackTrace(); }
     // Recalculates break_minutes and sets BLOCKED if > 10 min
        try {
            new com.sibs.dao.SlotDAO().refreshBreakMinutes(sid);
        } catch (Exception e) { e.printStackTrace(); }

        // ➕ Both notifications on resume
        try (Connection nc = DBConnection.getConnection()) {
            String staffName = (String) session.getAttribute("deliveryStaffName");

            insertStaffNotif(nc, null, "BREAK_END",
                staffName + " (#" + sid + ") resumed Work",
                "Back online · " + java.time.LocalTime.now().format(
                    java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

            insertDeliveryNotif(nc, sid, "STATUS_CHANGE",
                "▶ You Are Back Online",
                "Welcome back! You resumed work at " +
                java.time.LocalTime.now().format(
                    java.time.format.DateTimeFormatter.ofPattern("hh:mm a")) + ".");
        } catch (Exception ignored) {}

        resp.sendRedirect(req.getContextPath() + "/delivery");
    }
    
    // ── GO OFFLINE ────────────────────────────────────────────────────────
    private void handleGoOffline(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.setStatus(401); return; }
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "UPDATE users SET status='OFFLINE', is_online=0 WHERE id=?")) {
            ps.setInt(1, sid);
            ps.executeUpdate();
        } catch (Exception e) { e.printStackTrace(); }
        resp.setContentType("application/json");
        resp.getWriter().write("{\"success\":true}");
    }

    private void handleMarkAvailable(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "UPDATE users SET status='ONLINE', is_online=1 WHERE id=?")) {
            ps.setInt(1, sid);
            ps.executeUpdate();
        } catch (Exception e) { e.printStackTrace(); }
        resp.sendRedirect(req.getContextPath() + "/delivery");
    }
    // ── EARNINGS ──────────────────────────────────────────────────────────
    private void creditDeliveryEarning(int staffId, int assignmentId) {
        String fetchSql =
            "SELECT da.order_id, b.delivery_charge " +
            "FROM delivery_assignments da " +
            "JOIN bills b ON b.bill_id = da.order_id " +
            "WHERE da.assignment_id = ?";

        try (Connection c = DBConnection.getConnection()) {
            int orderId;
            BigDecimal deliveryCharge;
            BigDecimal earningAmount;

            try (PreparedStatement ps = c.prepareStatement(fetchSql)) {
                ps.setInt(1, assignmentId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) {
                    System.err.println("[creditDeliveryEarning] No bill found for assignmentId=" + assignmentId);
                    return;
                }
                orderId        = rs.getInt("order_id");
                deliveryCharge = rs.getBigDecimal("delivery_charge");
                if (deliveryCharge == null) deliveryCharge = BigDecimal.ZERO;
                earningAmount  = deliveryCharge.multiply(new BigDecimal("0.70"))
                                               .setScale(2, java.math.RoundingMode.HALF_UP);
            }

            // Just insert the earning record — no wallet credit
            try (PreparedStatement ps = c.prepareStatement(
                    "INSERT INTO staff_earnings " +
                    "(staff_id, order_id, delivery_charge, earning_amount, earned_at) " +
                    "VALUES (?, ?, ?, ?, NOW())")) {
                ps.setInt(1, staffId);
                ps.setInt(2, orderId);
                ps.setBigDecimal(3, deliveryCharge);
                ps.setBigDecimal(4, earningAmount);
                ps.executeUpdate();
            }

            System.out.println("[creditDeliveryEarning] Recorded earning for staffId="
                + staffId + " assignmentId=" + assignmentId);

        } catch (Exception e) {
            e.printStackTrace();
        }
    }
    private void handleEarnings(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) {
            resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
            return;
        }

        java.util.List<java.util.Map<String, Object>> rows = new java.util.ArrayList<>();
        BigDecimal totalEarnings = BigDecimal.ZERO;

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT DATE(earned_at) AS earn_date, " +
                 "COUNT(*) AS deliveries, " +
                 "SUM(earning_amount) AS daily_total, " +
                 "SUM(delivery_charge) AS total_charge " +
                 "FROM staff_earnings WHERE staff_id = ? " +
                 "GROUP BY DATE(earned_at) ORDER BY earn_date DESC LIMIT 30")) {
            ps.setInt(1, sid);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                java.util.Map<String, Object> row = new java.util.LinkedHashMap<>();
                row.put("date",        rs.getDate("earn_date"));
                row.put("deliveries",  rs.getInt("deliveries"));
                row.put("dailyTotal",  rs.getBigDecimal("daily_total"));
                row.put("totalCharge", rs.getBigDecimal("total_charge"));
                rows.add(row);
                if (rs.getBigDecimal("daily_total") != null)
                    totalEarnings = totalEarnings.add(rs.getBigDecimal("daily_total"));
            }
        } catch (Exception e) {
            e.printStackTrace();
        }

        BigDecimal walletBal = BigDecimal.ZERO;
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT wallet_balance FROM users WHERE id=?")) {
            ps.setInt(1, sid);
            ResultSet rs = ps.executeQuery();
            if (rs.next() && rs.getBigDecimal("wallet_balance") != null)
                walletBal = rs.getBigDecimal("wallet_balance");
        } catch (Exception ignored) {}

        req.setAttribute("earningsRows",   rows);
        req.setAttribute("walletBalance",  walletBal);
        req.setAttribute("totalEarnings",  totalEarnings);
        req.getRequestDispatcher("deliveryEarnings.jsp").forward(req, resp);
    }
    /**
     * Auto-offline delivery staff if their active slot has ended.
     * Also records attendance if not already done.
     */
    private void autoOfflineIfSlotEnded(int staffId) {
        try {
            // 1. Is staff ONLINE or BREAK?
            String currentStatus = "";
            java.sql.Timestamp punchedIn = null;
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "SELECT status, punched_in_at FROM users WHERE id=?")) {
                ps.setInt(1, staffId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    currentStatus = rs.getString("status");
                    punchedIn     = rs.getTimestamp("punched_in_at");
                    if (currentStatus == null) currentStatus = "";
                }
            }
     
            if (!"ONLINE".equals(currentStatus) && !"BREAK".equals(currentStatus)) return;
     
            // ── Case A: punched_in_at is from a previous calendar day ─────────────
            if (punchedIn != null) {
                java.time.LocalDate punchDate = punchedIn.toLocalDateTime().toLocalDate();
                if (punchDate.isBefore(java.time.LocalDate.now())) {
                    forceOffline(staffId, null, true, punchedIn);
                    return;
                }
            }
     
            // ── Case B: no slot booked at all today ───────────────────────────────
            boolean hasAnySlotToday = false;
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "SELECT COUNT(*) FROM staff_slot_bookings " +
                     "WHERE staff_id=? AND booking_date=CURDATE() " +
                     "  AND status NOT IN ('CANCELLED')")) {
                ps.setInt(1, staffId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) hasAnySlotToday = rs.getInt(1) > 0;
            }
     
            if (!hasAnySlotToday) {
                forceOffline(staffId, null, false, punchedIn);
                return;
            }
     
            int    expiredBookingId = 0;
            java.sql.Time expiredSlotEnd = null;
     
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "SELECT ssb.booking_id, ds.end_time " +
                     "FROM staff_slot_bookings ssb " +
                     "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
                     "WHERE ssb.staff_id=? " +
                     "  AND ssb.booking_date=CURDATE() " +
                     "  AND ssb.status IN ('BOOKED','ACTIVE','BLOCKED') " +
                     "  AND ds.end_time <= CURTIME() " +
                     "ORDER BY ds.end_time DESC LIMIT 1")) {
                ps.setInt(1, staffId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    expiredBookingId = rs.getInt("booking_id");
                    expiredSlotEnd   = rs.getTime("end_time");
                }
            }
     
            if (expiredBookingId == 0) return; // still within a valid slot — do nothing
     
            // Mark slot COMPLETED first
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "UPDATE staff_slot_bookings SET status='COMPLETED' WHERE booking_id=?")) {
                ps.setInt(1, expiredBookingId);
                ps.executeUpdate();
            }
     
            forceOffline(staffId, expiredSlotEnd, false, punchedIn);
     
            System.out.println("[autoOfflineIfSlotEnded] staffId=" + staffId
                + " — slot ended at " + expiredSlotEnd);
     
        } catch (Exception e) {
            System.err.println("[autoOfflineIfSlotEnded] error: " + e.getMessage());
            e.printStackTrace();
        }
    }
     
    private void forceOffline(int staffId, java.sql.Time slotEndTime,
            boolean isPreviousDay, java.sql.Timestamp punchedIn) {
try (Connection c = DBConnection.getConnection()) {

// a. Close any open break log first
try (PreparedStatement ps = c.prepareStatement(
 "UPDATE break_logs SET break_end=NOW() " +
 "WHERE staff_id=? AND break_end IS NULL")) {
ps.setInt(1, staffId);
ps.executeUpdate();
}

// b. Compute close timestamp
java.sql.Timestamp closeAt;
if (isPreviousDay && punchedIn != null) {
closeAt = java.sql.Timestamp.valueOf(
 punchedIn.toLocalDateTime().toLocalDate().atTime(23, 59, 59));
} else if (slotEndTime != null) {
closeAt = java.sql.Timestamp.valueOf(
 java.time.LocalDate.now().atTime(slotEndTime.toLocalTime()));
} else {
closeAt = new java.sql.Timestamp(System.currentTimeMillis());
}

// c. Close attendance row — do this BEFORE nulling punched_in_at
try (PreparedStatement ps = c.prepareStatement(
        "UPDATE delivery_attendance " +
        "SET punch_out = ?, " +
        "    hours_worked = ROUND(TIMESTAMPDIFF(SECOND, punch_in, ?) / 3600.0, 2) " +
        "WHERE staff_id=? AND punch_out IS NULL " +
        "AND work_date = CURDATE()")) {   // ← ADD THIS LINE ONLY
    ps.setTimestamp(1, closeAt);
    ps.setTimestamp(2, closeAt);
    ps.setInt(3, staffId);
    ps.executeUpdate();
}
// d. NOW set OFFLINE (after attendance is safely closed)
try (PreparedStatement ps = c.prepareStatement(
 "UPDATE users SET status='OFFLINE', is_online=0, punched_in_at=NULL WHERE id=?")) {
ps.setInt(1, staffId);
ps.executeUpdate();
}

// e. Notify staff
//e. Notify staff (personal) + broadcast to staff panel
try (PreparedStatement ps = c.prepareStatement(
     "INSERT INTO staff_notifications (staff_id, notif_type, title, meta, is_read, created_at) " +
     "VALUES (?, 'AUTO_OFFLINE', 'Auto-offlined — slot ended', ?, 0, NOW())")) {
 ps.setInt(1, staffId);
 ps.setString(2, "Slot ended or break exceeded · Attendance recorded");
 ps.executeUpdate();
}
try (PreparedStatement ps = c.prepareStatement(
     "INSERT INTO staff_notifications (staff_id, notif_type, title, meta, is_read, created_at) " +
     "VALUES (NULL, 'AUTO_OFFLINE', ?, ?, 0, NOW())")) {
 ps.setString(1, "Staff #" + staffId + " was auto-offlined");
 ps.setString(2, "Slot ended or break exceeded");
 ps.executeUpdate();
}
//At the end of forceOffline(), inside the try block, after the INSERT notifications:
try {
 String staffEmail = null, staffFirstName = null;
 try (PreparedStatement ep = c.prepareStatement(
         "SELECT email, first_name FROM users WHERE id=?")) {
     ep.setInt(1, staffId);
     java.sql.ResultSet er = ep.executeQuery();
     if (er.next()) {
         staffEmail     = er.getString("email");
         staffFirstName = er.getString("first_name");
     }
 }
 if (staffEmail != null) {
     String reason = isPreviousDay
         ? "Your session was from a previous day and was automatically closed."
         : "Your booked slot has ended.";
     String time = new java.sql.Timestamp(System.currentTimeMillis()).toString();
     final String fe = staffEmail, fn = staffFirstName, fr = reason, ft = time;
     new Thread(() ->
         com.sibs.dao.EmailService.sendAutoOfflineNotification(fe, fn, fr, ft)
     ).start();
 }
} catch (Exception ignored) {}
} catch (Exception e) {
System.err.println("[forceOffline] error staffId=" + staffId + ": " + e.getMessage());
e.printStackTrace();
}
}
     
    // ── PUNCH IN / OUT ────────────────────────────────────────────────────
    private void handlePunchIn(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
    	   // ── Slot gate: must have a booking in the current time window ──
        HttpSession session = req.getSession(false);
        Integer staffId = staffId(session);
        if (staffId == null) {
            resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
            return;
        }
        boolean slotOk = false;
        try { slotOk = new com.sibs.dao.SlotDAO().hasActiveSlotBooking(staffId); }
        catch (Exception e) { e.printStackTrace(); }
        if (!slotOk) {
            resp.sendRedirect(req.getContextPath() + "/delivery?err=noActiveSlot");
            return;
        }

       
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            // ✅ Extra guard: if punched_in_at is still set from a PREVIOUS slot window,
            // force a fresh punch — staff must not auto-carry over between slots
            try (Connection _gc = DBConnection.getConnection();
                 PreparedStatement _gp = _gc.prepareStatement(
                     "SELECT punched_in_at FROM users WHERE id=?")) {
                _gp.setInt(1, sid);
                ResultSet _gr = _gp.executeQuery();
                if (_gr.next() && _gr.getTimestamp("punched_in_at") != null) {
                    // Already punched in — check if their active slot matches current window
                    boolean slotMatchesPunch = false;
                    try (PreparedStatement _sp = _gc.prepareStatement(
                            "SELECT COUNT(*) FROM staff_slot_bookings ssb " +
                            "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
                            "WHERE ssb.staff_id = ? " +
                            "  AND ssb.booking_date = CURDATE() " +
                            "  AND ds.start_time <= CURTIME() " +
                            "  AND ds.end_time > CURTIME() " +
                            "  AND ssb.status IN ('BOOKED','ACTIVE')")) {
                        _sp.setInt(1, sid);
                        ResultSet _sr = _sp.executeQuery();
                        if (_sr.next()) slotMatchesPunch = _sr.getInt(1) > 0;
                    }
                    if (!slotMatchesPunch) {
                        // Stale punch — null it out so punchIn() treats them as fresh
                        try (PreparedStatement _np = _gc.prepareStatement(
                                "UPDATE users SET punched_in_at=NULL WHERE id=?")) {
                            _np.setInt(1, sid);
                            _np.executeUpdate();
                        }
                    }
                }
            } catch (Exception ignored) {}

            boolean ok = new WalletDAO().punchIn(sid);
            if (ok) {
                String staffName = (String) session.getAttribute("deliveryStaffName");
                try (Connection c = DBConnection.getConnection()) {
                    // Admin panel notification — already has name ✅
                    insertStaffNotif(c, null, "ONLINE",
                        staffName + " (#" + sid + ") came Online",
                        "Check-in · " + java.time.LocalTime.now().format(
                            java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

                    // ➕ Delivery staff personal notification
                    insertDeliveryNotif(c, sid, "STATUS_CHANGE",
                        "🟢 You Are Now Online",
                        "You have gone online and are ready to receive deliveries.");
                } catch (Exception ignored) {}
            }
            resp.sendRedirect(req.getContextPath() + "/delivery?msg=" + (ok ? "punchedIn" : "alreadyOnline"));
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery?err=punchError");
        }
    }

    private void handlePunchOut(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            String staffName = (String) session.getAttribute("deliveryStaffName");
            BigDecimal hours = new WalletDAO().punchOut(sid);

            // ➕ Admin panel notification
            try (Connection c = DBConnection.getConnection()) {
                insertStaffNotif(c, null, "OFFLINE",
                    staffName + " (#" + sid + ") went Offline",
                    "Hours logged: " + hours.toPlainString() + " hrs · " +
                    java.time.LocalTime.now().format(
                        java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

                // ➕ Delivery staff personal notification
                insertDeliveryNotif(c, sid, "STATUS_CHANGE",
                    "🔴 You Are Now Offline",
                    "You have gone offline. Hours logged today: " + hours.toPlainString() + " hrs.");
            } catch (Exception ignored) {}

            resp.sendRedirect(req.getContextPath() + "/delivery?msg=punchedOut&hrs=" + hours.toPlainString());
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery?err=punchError");
        }
    }

    // ── PICK UP (wallet check removed) ────────────────────────────────────
    private void handlePickUp(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            int assignmentId = Integer.parseInt(req.getParameter("assignmentId"));
            // Simply mark picked up — no wallet balance enforcement
            new DeliveryDAO().markPickedUp(assignmentId, sid);
            resp.sendRedirect(req.getContextPath()
                + "/delivery?action=viewDelivery&id=" + assignmentId + "&msg=pickedUp");
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }
 
    // ── WALLET ────────────────────────────────────────────────────────────
    private void handleWallet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            WalletDAO walletDAO = new WalletDAO();
            req.setAttribute("walletBalance", walletDAO.getWalletBalance(sid));
            req.setAttribute("walletHistory", walletDAO.getWalletHistory(sid, 50));
            req.getRequestDispatcher("deliveryWallet.jsp").forward(req, resp);
        } catch (Exception e) {
            req.setAttribute("error", "Error loading wallet: " + e.getMessage());
            req.getRequestDispatcher("deliveryWallet.jsp").forward(req, resp);
        }
    }

    

    // ── ATTENDANCE ────────────────────────────────────────────────────────
    private void handleAttendance(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { 
            resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); 
            return; 
        }

        // Closes any open session whose slot has already ended
        autoOfflineIfSlotEnded(sid);

        try {
            WalletDAO walletDAO = new WalletDAO();
            req.setAttribute("todayHours", walletDAO.getTodayHours(sid));
            req.setAttribute("attendance",  walletDAO.getAttendance(sid, null, null));
            req.getRequestDispatcher("deliveryAttendance.jsp").forward(req, resp);
        } catch (Exception e) {
            req.setAttribute("error", "Error: " + e.getMessage());
            req.getRequestDispatcher("deliveryAttendance.jsp").forward(req, resp);
        }
    }
    // ── LOGIN / LOGOUT ────────────────────────────────────────────────────
    private void handleLogin(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        String username = req.getParameter("username");
        String password = req.getParameter("password");
     
        if (username == null || username.trim().isEmpty() ||
            password == null || password.trim().isEmpty()) {
            req.setAttribute("error", "Username and password are required.");
            req.getRequestDispatcher("deliveryLogin.jsp").forward(req, resp);
            return;
        }
     
        try {
            User user = new DeliveryDAO().loginStaff(username.trim(), password);
     
            if (user == null) {
                req.setAttribute("error", "Invalid username or password.");
                req.getRequestDispatcher("deliveryLogin.jsp").forward(req, resp);
                return;
            }
     
            // ── Create fresh session ──
            HttpSession session = req.getSession(true);
            session.setAttribute("deliveryStaffId",       user.getId());
            session.setAttribute("deliveryStaffName",     user.getFullName());
            session.setAttribute("deliveryStaffUsername", username.trim());   // ← needed by profile/notifications
            session.setAttribute("role",                  "delivery_staff");
     
            // ── Redirect to dashboard via servlet ──
            resp.sendRedirect(req.getContextPath() + "/delivery");
     
        } catch (Exception e) {
            e.printStackTrace();
            req.setAttribute("error", "Login error: " + e.getMessage());
            req.getRequestDispatcher("deliveryLogin.jsp").forward(req, resp);
        }
    }

    private void handleLogout(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        if (session != null) session.invalidate();
        resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
    }
    private void handleDashboard(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) {
            resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
            return;
        }
        // ✅ Auto-offline if slot has ended
        autoOfflineIfSlotEnded(sid);
        try {
            DeliveryDAO dao = new DeliveryDAO();

            // ✅ ADD THIS — refresh break/slot status on every dashboard load
            try {
                com.sibs.dao.SlotDAO slotDAO = new com.sibs.dao.SlotDAO();
                // ✅ Run break check FIRST so slot gets BLOCKED before expired-slot cleanup
                slotDAO.refreshBreakMinutes(sid);
                slotDAO.completeExpiredSlots(sid);
            } catch (Exception ignored) {}
            try { autoOfflineIfBreakExceeded(sid); } catch (Exception ignored) {}
            // 1. FETCH CURRENT STATUS FROM USERS TABLE
            String currentStatus = "OFFLINE";
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement("SELECT status FROM users WHERE id=?")) {
                ps.setInt(1, sid);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    currentStatus = rs.getString("status");
                    if (currentStatus == null) currentStatus = "OFFLINE";
                }
            }

            // 2. SET THE BOOLEANS THE JSP IS LOOKING FOR
            req.setAttribute("isOnline",  "ONLINE".equalsIgnoreCase(currentStatus));
            req.setAttribute("isOffline", "OFFLINE".equalsIgnoreCase(currentStatus));
            req.setAttribute("isOnBreak", "BREAK".equalsIgnoreCase(currentStatus));

            // 3. FETCH ASSIGNMENTS
            List<DeliveryAssignment> assignments = dao.getAssignmentsByStaff(sid);

            java.util.List<DeliveryAssignment> activeList = assignments.stream()
                    .filter(a -> !"DELIVERED".equals(a.getDeliveryStatus())
                              && !"CANCELLED".equals(a.getDeliveryStatus())
                              && !"CANCEL_REQUESTED".equals(a.getDeliveryStatus()))
                    .collect(java.util.stream.Collectors.toList());

            // 4. PRE-FETCH OTHER DATA
            BigDecimal earned = dao.getDeliveryChargesEarned(sid);
            BigDecimal walletBalance = BigDecimal.ZERO;
            try { walletBalance = new WalletDAO().getWalletBalance(sid); } catch (Exception ignored) {}

            // 5. SEND EVERYTHING TO JSP
            req.setAttribute("assignments", assignments);
            req.setAttribute("active", activeList);
            req.setAttribute("hasActiveDeliveries", !activeList.isEmpty());
            req.setAttribute("deliveryEarnings", earned);
            req.setAttribute("walletBalance", walletBalance);

            // ✅ FIXED — null-safe staffName with corrupt session guard
            String staffName = (String) session.getAttribute("deliveryStaffName");
            if (staffName == null || staffName.isBlank()) {
                session.invalidate();
                resp.sendRedirect(req.getContextPath() + "/delivery?action=login");
                return;
            }
            req.setAttribute("staffName",   staffName);
            req.setAttribute("firstName",   staffName.split(" ")[0]);
            req.setAttribute("firstLetter", staffName.substring(0, 1));

            req.getRequestDispatcher("/deliveryDashboard.jsp").forward(req, resp); // ✅ leading slash
        } catch (Exception e) {
            e.printStackTrace();
            req.setAttribute("error", "Error loading dashboard: " + e.getMessage());
            req.getRequestDispatcher("/deliveryDashboard.jsp").forward(req, resp); // ✅ leading slash
        }
    }
    // ── VIEW DELIVERY ─────────────────────────────────────────────────────
    private void handleViewDelivery(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        String idParam = req.getParameter("id");
        if (idParam == null || idParam.isBlank()) {
            resp.sendRedirect(req.getContextPath() + "/delivery");
            return;
        }
        try {
            int assignmentId = Integer.parseInt(idParam);
            DeliveryDAO dao  = new DeliveryDAO();
            DeliveryAssignment target = dao.getAssignmentById(assignmentId, sid);
            if (target == null) { resp.sendRedirect(req.getContextPath() + "/delivery"); return; }
            req.setAttribute("assignment", target);
            req.setAttribute("products",   dao.getOrderProducts(target.getOrderId()));
            req.getRequestDispatcher("deliveryOrderDetail.jsp").forward(req, resp);session.setAttribute("currentAssignmentId", String.valueOf(assignmentId));
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }

    // ── OUT FOR DELIVERY ──────────────────────────────────────────────────
    private void handleOutForDelivery(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            int assignmentId = Integer.parseInt(req.getParameter("assignmentId"));
            new DeliveryDAO().markOutForDelivery(assignmentId, sid);

            // ── Generate and save OTP ──────────────────────────────
            String otp = String.format("%06d", new java.util.Random().nextInt(999999));

            // Get bill_id for this assignment
            int billId = 0;
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "SELECT order_id FROM delivery_assignments WHERE assignment_id = ?")) {
                ps.setInt(1, assignmentId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) billId = rs.getInt("order_id");
            }

            // Save OTP to bills table
            if (billId > 0) {
                new com.sibs.dao.BillDAO().saveDeliveryOtp(billId, otp);
            }
            // ──────────────────────────────────────────────────────

            resp.sendRedirect(req.getContextPath()
                + "/delivery?action=viewDelivery&id=" + assignmentId + "&msg=outForDelivery");
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }
    // ── COD PAID BY QR ────────────────────────────────────────────────────
    private void handleCodPaidByQr(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            int assignmentId = Integer.parseInt(req.getParameter("assignmentId"));
            boolean ok = new DeliveryDAO().markCodPaidByQr(assignmentId, sid);
            resp.sendRedirect(req.getContextPath()
                + "/delivery?action=viewDelivery&id=" + assignmentId
                + (ok ? "&msg=qrPaid" : "&err=dbError"));
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }
    private void handleDeliver(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.sendRedirect(req.getContextPath() + "/delivery?action=login"); return; }
        try {
            int        assignmentId  = Integer.parseInt(req.getParameter("assignmentId"));
            String     otp           = req.getParameter("otp");
            boolean    codCollected  = "true".equals(req.getParameter("codCollected"));
            boolean    codPaidOnline = "true".equals(req.getParameter("codPaidOnline"));
            String     codAmtStr     = req.getParameter("codAmount");
            BigDecimal codAmt        = (codAmtStr != null && !codAmtStr.isBlank())
                                       ? new BigDecimal(codAmtStr) : BigDecimal.ZERO;

            DeliveryDAO dao = new DeliveryDAO();
            boolean ok = dao.verifyOtpAndDeliver(
                assignmentId, sid, otp, codCollected, codAmt, codPaidOnline);

            if (ok) {
                // 1. Record earning in staff_earnings (deliveries count + amount)
                creditDeliveryEarning(sid, assignmentId);

                // 2. Increment slot delivery count + award ₹50 bonus if 5 deliveries reached
                try (Connection slotConn = DBConnection.getConnection()) {
                    new com.sibs.dao.SlotDAO().incrementDeliveryAndCheckBonus(sid, slotConn);
                } catch (Exception slotEx) {
                    slotEx.printStackTrace();
                }

                
             // 3. Notify staff panel + delivery staff personal notification
                try (Connection nc = DBConnection.getConnection()) {
                    String staffName = (String) session.getAttribute("deliveryStaffName");

                    // Admin panel — add staff ID
                    insertStaffNotif(nc, null, "DELIVERY_DONE",
                        staffName + " (#" + sid + ") completed a Delivery",
                        "Assignment #" + assignmentId + " · " +
                        java.time.LocalTime.now().format(
                            java.time.format.DateTimeFormatter.ofPattern("hh:mm a")));

                    // ➕ Delivery staff personal notification
                    insertDeliveryNotif(nc, sid, "DELIVERY_DONE",
                        "✅ Delivery Completed",
                        "You successfully delivered Assignment #" + assignmentId +
                        ". Your earnings have been updated.");
                } catch (Exception ignored) {}

                resp.sendRedirect(req.getContextPath() + "/delivery?msg=delivered");
            } else {
                resp.sendRedirect(req.getContextPath()
                    + "/delivery?action=viewDelivery&id=" + assignmentId + "&err=otp");
            }
        } catch (Exception e) {
            e.printStackTrace();
            resp.sendRedirect(req.getContextPath() + "/delivery");
        }
    }
    // ── UPDATE LOCATION ───────────────────────────────────────────────────
    private void handleUpdateLocation(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        HttpSession session = req.getSession(false);
        Integer sid = staffId(session);
        if (sid == null) { resp.setStatus(401); return; }
        try {
            double lat = Double.parseDouble(req.getParameter("lat"));
            double lng = Double.parseDouble(req.getParameter("lng"));
            new DeliveryDAO().updateStaffLocation(sid, lat, lng);
        } catch (Exception ignored) {}
        resp.setStatus(200);
    }
    private void handleRequestWithdrawal(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        resp.setContentType("application/json;charset=UTF-8");
        Integer staffId = (Integer) req.getSession(false).getAttribute("deliveryStaffId");
        if (staffId == null) { resp.getWriter().write("{\"error\":\"Not logged in.\"}"); return; }

        try {
            BigDecimal amount   = new BigDecimal(req.getParameter("amount"));
            String holderName   = req.getParameter("bankName");
            String accNo        = req.getParameter("accNo");
            String ifsc         = req.getParameter("ifsc").toUpperCase();
            String bankName     = req.getParameter("bankBankName");

            // Validate
            if (amount.compareTo(new BigDecimal("10")) < 0) {
                resp.getWriter().write("{\"error\":\"Minimum withdrawal is ₹10.\"}"); return;
            }
            com.sibs.dao.WalletDAO walletDAO = new com.sibs.dao.WalletDAO();
            BigDecimal balance = walletDAO.getWalletBalance(staffId);
            if (balance == null || balance.compareTo(amount) < 0) {
                resp.getWriter().write("{\"error\":\"Insufficient wallet balance.\"}"); return;
            }

            // Generate reference
            String reference = "WD" + staffId + System.currentTimeMillis();

            // Save to DB
            try (java.sql.Connection c = com.sibs.dao.DBConnection.getConnection();
                 java.sql.PreparedStatement p = c.prepareStatement(
                     "INSERT INTO staff_withdrawal_requests " +
                     "(staff_id, amount, acc_no, ifsc, holder_name, bank_name, reference, status, created_at) " +
                     "VALUES (?, ?, ?, ?, ?, ?, ?, 'APPROVED', NOW())")) {
                p.setInt(1, staffId);
                p.setBigDecimal(2, amount);
                p.setString(3, accNo);
                p.setString(4, ifsc);
                p.setString(5, holderName);
                p.setString(6, bankName);
                p.setString(7, reference);
                p.executeUpdate();
            }

            // Deduct from wallet
            walletDAO.adminDebit(staffId, amount, "Withdrawal to bank | Ref: " + reference);

            org.json.JSONObject res = new org.json.JSONObject();
            res.put("reference", reference);
            res.put("amount",    amount.toPlainString());
            resp.getWriter().write(res.toString());

        } catch (Exception e) {
            e.printStackTrace();
            resp.getWriter().write("{\"error\":\"" + e.getMessage() + "\"}");
        }
    }
    // ── HELPER ────────────────────────────────────────────────────────────
    private void insertDeliveryNotif(Connection c, int userId, String type,
            String title, String message) throws SQLException {
        String sql =
            "INSERT INTO delivery_notifications " +
            "(user_id, title, message, type, is_read, created_at) " +
            "VALUES (?, ?, ?, ?, 0, NOW())";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, userId);
            ps.setString(2, title);
            ps.setString(3, message);
            ps.setString(4, type);
            ps.executeUpdate();
        }
    }
    private void insertStaffNotif(Connection c, Integer staffId, String type,
            String title, String meta) throws SQLException {
String sql =
"INSERT INTO staff_notifications " +
"(staff_id, notif_type, title, meta, is_read, created_at) " +
"VALUES (?, ?, ?, ?, 0, NOW())";
try (PreparedStatement ps = c.prepareStatement(sql)) {
if (staffId == null) ps.setNull(1, java.sql.Types.INTEGER);
else                 ps.setInt(1, staffId);
ps.setString(2, type);
ps.setString(3, title);
ps.setString(4, meta);
ps.executeUpdate();
}
}
    private Integer staffId(HttpSession session) {
        if (session == null) return null;
        return (Integer) session.getAttribute("deliveryStaffId");
    }
}