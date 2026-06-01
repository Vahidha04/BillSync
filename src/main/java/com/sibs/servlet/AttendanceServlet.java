package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
import com.sibs.dao.StaffNotificationHelper;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;
 
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.Map;
 
/**
 * AttendanceServlet — all attendance actions with full notification hooks.
 *
 * Notification matrix:
 *   checkIn()                  → staff + admin  CHECK_IN
 *   breakIn()                  → staff + admin  BREAK_IN
 *   breakOut()                 → staff + admin  BREAK_OUT
 *   checkOut()                 → staff + admin  CHECK_OUT
 *   autoCheckoutIfShiftEnded() → staff + admin  AUTO_CHECKOUT + email
 */
public class AttendanceServlet extends HttpServlet {
 
    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException { process(request, response); }
 
    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException { process(request, response); }
 
    private void process(HttpServletRequest request, HttpServletResponse response)
            throws IOException {
        response.setContentType("application/json");
        response.setCharacterEncoding("UTF-8");
        PrintWriter out = response.getWriter();
 
        HttpSession session = request.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Session expired\"}");
            return;
        }
 
        int    userId = (Integer) session.getAttribute("userId");
        String action = request.getParameter("action");
        if (action == null) action = "";
 
        try (Connection conn = DBConnection.getConnection()) {
            switch (action) {
                case "checkin":      checkIn(conn, userId, out);         break;
                case "breakin":      breakIn(conn, userId, out);         break;
                case "breakout":     breakOut(conn, userId, out);        break;
                case "checkout":     checkOut(conn, userId, out);        break;
                case "status":       getStatus(conn, userId, out);       break;
                case "breaklog":     getBreakLog(conn, userId, out);     break;
                case "myHistory":    getMyHistory(conn, userId, out);    break;
                case "adminsummary": getAdminSummary(conn, out);         break;
                case "slotSummary":  getSlotSummary(conn, userId, out);  break;
                default:
                    out.print("{\"success\":false,\"message\":\"Invalid action: " + esc(action) + "\"}");
            }
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":\"Server error: " + esc(e.getMessage()) + "\"}");
        }
    }
 
    // =========================================================
    // CHECK IN
    // =========================================================
    private void checkIn(Connection conn, int userId, PrintWriter out) throws Exception {
        // Always run auto-checkout first for any previously open log
        autoCheckoutStaleLogsForUser(conn, userId);
 
        LocalDate today = LocalDate.now();
 
        int existing = getOpenLogId(conn, userId, today);
        if (existing != -1) {
            out.print("{\"success\":false,\"message\":\"Already checked in\"}");
            return;
        }
 
        int shiftId = -1;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT shift_id FROM shift_bookings WHERE user_id=? AND work_date=?")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(today));
            ResultSet rs = ps.executeQuery();
            if (rs.next()) shiftId = rs.getInt("shift_id");
        }
 
        if (shiftId == -1) {
            out.print("{\"success\":false,\"needsShift\":true," +
                      "\"message\":\"Please select a shift before checking in.\"}");
            return;
        }
 
        int[][] shiftStartHours = {{6, 0}, {14, 0}, {22, 0}};
        int[] start = shiftStartHours[Math.min(shiftId - 1, 2)];
        LocalDateTime shiftStart = today.atTime(start[0], start[1]);
        LocalDateTime bufferEnd  = shiftStart.plusMinutes(10);
 
        Timestamp now    = Timestamp.valueOf(LocalDateTime.now());
        String    status = LocalDateTime.now().isAfter(bufferEnd) ? "LATE_PRESENT" : "PRESENT";
 
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO attendance_logs " +
                "(user_id, log_date, punch_in, status, shift_id, break_count) " +
                "VALUES (?,?,?,?,?,0)")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(today));
            ps.setTimestamp(3, now);
            ps.setString(4, status);
            ps.setInt(5, shiftId);
            ps.executeUpdate();
        }
 
        updateUserStatus(conn, userId, "ONLINE");
 
        String staffName = StaffNotificationHelper.getStaffName(userId);
        String timeStr   = new java.text.SimpleDateFormat("hh:mm a").format(now);
        boolean isLate   = "LATE_PRESENT".equals(status);
        String lateTag   = isLate ? " (late)" : "";
 
        StaffNotificationHelper.pushBoth(
            userId, staffName,
            "CHECK_IN",
            "You checked in at " + timeStr + lateTag,
            staffName + " checked in at " + timeStr + lateTag,
            timeStr,
            staffName + " punched in at " + timeStr + ". Status: " + status + "."
        );
 
        out.print("{\"success\":true,\"message\":\"Checked in successfully (" + status + ")\","
                + "\"status\":\"" + status + "\"}");
    }
 
    // =========================================================
    // BREAK IN
    // =========================================================
    private void breakIn(Connection conn, int userId, PrintWriter out) throws Exception {
        LocalDate today = LocalDate.now();
        int logId = getOpenLogId(conn, userId, today);
 
        if (logId == -1) {
            out.print("{\"success\":false,\"message\":\"Please check in first\"}");
            return;
        }
 
        try (PreparedStatement chk = conn.prepareStatement(
                "SELECT break_id FROM staff_break_logs WHERE log_id=? AND break_end IS NULL")) {
            chk.setInt(1, logId);
            if (chk.executeQuery().next()) {
                out.print("{\"success\":false,\"message\":\"Already on break\"}");
                return;
            }
        }
 
        int breakCount = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT break_count FROM attendance_logs WHERE log_id=?")) {
            ps.setInt(1, logId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) breakCount = rs.getInt("break_count");
        }
 
        if (breakCount >= 2) {
            out.print("{\"success\":false,\"breakLimitReached\":true," +
                      "\"message\":\"Maximum 2 breaks per shift reached\"}");
            return;
        }
 
        Timestamp now = new Timestamp(System.currentTimeMillis());
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO staff_break_logs (log_id,user_id,break_start) VALUES (?,?,?)")) {
            ps.setInt(1, logId);
            ps.setInt(2, userId);
            ps.setTimestamp(3, now);
            ps.executeUpdate();
        }
 
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE attendance_logs SET break_count = break_count + 1 WHERE log_id=?")) {
            ps.setInt(1, logId);
            ps.executeUpdate();
        }
 
        updateUserStatus(conn, userId, "ON_BREAK");
 
        int newBreakCount = breakCount + 1;
        int remaining     = 2 - newBreakCount;
 
        String staffName = StaffNotificationHelper.getStaffName(userId);
        String timeStr   = new java.text.SimpleDateFormat("hh:mm a").format(now);
 
        StaffNotificationHelper.pushBoth(
            userId, staffName,
            "BREAK_IN",
            "You started break #" + newBreakCount + " at " + timeStr,
            staffName + " started break #" + newBreakCount + " at " + timeStr,
            remaining + " break" + (remaining != 1 ? "s" : "") + " remaining",
            staffName + " went on break #" + newBreakCount + " at " + timeStr +
                ". Breaks remaining: " + remaining + "."
        );
 
        out.print("{\"success\":true,\"message\":\"Break started\","
                + "\"breakCount\":" + newBreakCount + ","
                + "\"remainingBreaks\":" + remaining + "}");
    }
 
    // =========================================================
    // BREAK OUT
    // =========================================================
    private void breakOut(Connection conn, int userId, PrintWriter out) throws Exception {
        LocalDate today = LocalDate.now();
        int logId = getOpenLogId(conn, userId, today);
 
        if (logId == -1) {
            out.print("{\"success\":false,\"message\":\"No active attendance\"}");
            return;
        }
 
        Timestamp now = new Timestamp(System.currentTimeMillis());
 
        int durationMin = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT TIMESTAMPDIFF(MINUTE, break_start, ?) AS dur " +
                "FROM staff_break_logs WHERE log_id=? AND break_end IS NULL LIMIT 1")) {
            ps.setTimestamp(1, now);
            ps.setInt(2, logId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) durationMin = rs.getInt("dur");
        }
 
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE staff_break_logs SET break_end=?, " +
                "duration_min=TIMESTAMPDIFF(MINUTE,break_start,?) " +
                "WHERE log_id=? AND break_end IS NULL")) {
            ps.setTimestamp(1, now);
            ps.setTimestamp(2, now);
            ps.setInt(3, logId);
            int updated = ps.executeUpdate();
            if (updated == 0) {
                out.print("{\"success\":false,\"message\":\"No active break found\"}");
                return;
            }
        }
 
        updateUserStatus(conn, userId, "ONLINE");
 
        String staffName = StaffNotificationHelper.getStaffName(userId);
        String timeStr   = new java.text.SimpleDateFormat("hh:mm a").format(now);
        String durDetail = durationMin > 0 ? "Break lasted " + durationMin + " min" : null;
 
        StaffNotificationHelper.pushBoth(
            userId, staffName,
            "BREAK_OUT",
            "You resumed work at " + timeStr,
            staffName + " resumed work at " + timeStr,
            durDetail,
            staffName + " ended break at " + timeStr +
                (durationMin > 0 ? ". Duration: " + durationMin + " min." : ".")
        );
 
        out.print("{\"success\":true,\"message\":\"Break ended\"}");
    }
 
    // =========================================================
    // CHECK OUT
    // =========================================================
    private void checkOut(Connection conn, int userId, PrintWriter out) throws Exception {
        LocalDate today = LocalDate.now();
        int logId = getOpenLogId(conn, userId, today);
 
        if (logId == -1) {
            out.print("{\"success\":false,\"message\":\"No active session\"}");
            return;
        }
 
        Timestamp now = new Timestamp(System.currentTimeMillis());
        closeOpenBreak(conn, logId, now);
 
        int totalBreak = getTotalBreakMin(conn, logId);
 
        Timestamp punchIn = null;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT punch_in FROM attendance_logs WHERE log_id=?")) {
            ps.setInt(1, logId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) punchIn = rs.getTimestamp("punch_in");
        }
 
        long totalMin = ChronoUnit.MINUTES.between(punchIn.toLocalDateTime(), now.toLocalDateTime());
        long netMin   = Math.max(0, totalMin - totalBreak);
 
        int shiftIdForStatus = 0;
        try (PreparedStatement shPs = conn.prepareStatement(
                "SELECT COALESCE(shift_id, 0) FROM attendance_logs WHERE log_id = ?")) {
            shPs.setInt(1, logId);
            ResultSet shRs = shPs.executeQuery();
            if (shRs.next()) shiftIdForStatus = shRs.getInt(1);
        }
        String status = computeStatus(punchIn, netMin, shiftIdForStatus);
 
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE attendance_logs SET punch_out=?, total_break_min=?, net_work_min=?, status=? " +
                "WHERE log_id=?")) {
            ps.setTimestamp(1, now);
            ps.setInt(2, totalBreak);
            ps.setLong(3, netMin);
            ps.setString(4, status);
            ps.setInt(5, logId);
            ps.executeUpdate();
        }
 
        updateUserStatus(conn, userId, "OFFLINE");
 
        String staffName = StaffNotificationHelper.getStaffName(userId);
        String timeStr   = new java.text.SimpleDateFormat("hh:mm a").format(now);
        String netStr    = (netMin / 60) + "h " + (netMin % 60) + "m";
 
        StaffNotificationHelper.pushBoth(
            userId, staffName,
            "CHECK_OUT",
            "You checked out at " + timeStr + " — " + netStr + " worked",
            staffName + " checked out at " + timeStr,
            timeStr + " | " + netStr,
            staffName + " punched out at " + timeStr + ". Net work: " + netStr +
                ". Status: " + status + "."
        );
 
        out.print("{\"success\":true,\"message\":\"Checked out. Status: " + status +
                  "\",\"finalStatus\":\"" + status + "\"}");
    }
 
    // =========================================================
    // AUTO CHECKOUT — FIXED
    //
    // Checks ALL open logs for this user across today AND yesterday
    // (covers night shifts crossing midnight).
    // Called from checkIn() and getStatus().
    // =========================================================
    private void autoCheckoutStaleLogsForUser(Connection conn, int userId) throws Exception {
        LocalDate today     = LocalDate.now();
        LocalDate yesterday = today.minusDays(1);
 
        // Fetch every open log for this user from yesterday or today
        String sql =
            "SELECT log_id, punch_in, COALESCE(shift_id,0) AS shift_id, log_date " +
            "FROM attendance_logs " +
            "WHERE user_id = ? " +
            "  AND punch_out IS NULL " +
            "  AND log_date >= ?";
 
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(yesterday));
            ResultSet rs = ps.executeQuery();
 
            while (rs.next()) {
                int       logId    = rs.getInt("log_id");
                Timestamp punchIn  = rs.getTimestamp("punch_in");
                int       shiftId  = rs.getInt("shift_id");
                LocalDate logDate  = rs.getDate("log_date").toLocalDate();
 
                if (shiftId == 0 || punchIn == null) continue;
 
                LocalDateTime shiftEnd = getShiftEnd(shiftId, logDate);
                if (shiftEnd == null) continue;
 
                // Only auto-checkout if shift end has actually passed
                if (LocalDateTime.now().isBefore(shiftEnd)) continue;
 
                performAutoCheckout(conn, userId, logId, shiftId, logDate, punchIn, shiftEnd);
            }
        }
    }
 
    /**
     * Shared auto-checkout logic used by autoCheckoutStaleLogsForUser.
     * Writes punch_out, fires both notification channels, and sends email.
     */
    private void performAutoCheckout(Connection conn, int userId, int logId,
                                      int shiftId, LocalDate logDate,
                                      Timestamp punchIn, LocalDateTime shiftEnd) throws Exception {
 
        Timestamp checkoutTime = Timestamp.valueOf(shiftEnd);
 
        // Close any open break at shift-end time
        closeOpenBreak(conn, logId, checkoutTime);
 
        int  totalBreak = getTotalBreakMin(conn, logId);
        long totalMin   = ChronoUnit.MINUTES.between(punchIn.toLocalDateTime(), shiftEnd);
        long netMin     = Math.max(0, totalMin - totalBreak);
        String status   = computeStatus(punchIn, netMin, shiftId);
 
        // Write punch_out — guard with AND punch_out IS NULL to avoid duplicate writes
        int updated;
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE attendance_logs " +
                "SET punch_out=?, total_break_min=?, net_work_min=?, " +
                "    status=?, auto_checkout=1 " +
                "WHERE log_id=? AND punch_out IS NULL")) {
            ps.setTimestamp(1, checkoutTime);
            ps.setInt(2, totalBreak);
            ps.setLong(3, netMin);
            ps.setString(4, status);
            ps.setInt(5, logId);
            updated = ps.executeUpdate();
        }
 
        // Another thread already did this — skip notifications to avoid duplicates
        if (updated == 0) return;
 
        updateUserStatus(conn, userId, "OFFLINE");
 
        // ── Build display strings ────────────────────────────────────────
        String timeStr = new java.text.SimpleDateFormat("hh:mm a").format(checkoutTime);
        String netStr  = (netMin / 60) + "h " + (netMin % 60) + "m";
        String[] shiftNames = {
            "Morning (6 AM – 2 PM)",
            "Evening (2 PM – 10 PM)",
            "Night (10 PM – 6 AM)"
        };
        String shiftLabel = (shiftId >= 1 && shiftId <= 3)
                ? shiftNames[shiftId - 1] : "Shift";
 
        // ── Staff name + email — fetched fresh from DB ───────────────────
        String staffName  = null;
        String staffEmail = null;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT CONCAT(first_name,' ',COALESCE(last_name,'')) AS full_name, email " +
                "FROM users WHERE id=?")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                staffName  = rs.getString("full_name");
                staffEmail = rs.getString("email");
            }
        }
        if (staffName == null) staffName = "Staff #" + userId;
 
        // ── Push to both notification tables ────────────────────────────
        StaffNotificationHelper.pushBoth(
            userId, staffName,
            "AUTO_CHECKOUT",
            "⏻ Auto checked-out at " + timeStr + " — shift ended",
            staffName + " was auto-checked out at " + timeStr,
            timeStr + " | " + netStr,
            staffName + " was automatically checked out at end of " + shiftLabel +
                " (" + timeStr + "). Net work: " + netStr + ". Status: " + status + "."
        );
 
        // ── Send email ───────────────────────────────────────────────────
        if (staffEmail != null && !staffEmail.trim().isEmpty()) {
            final String emailRef  = staffEmail;
            final String firstName = staffName.contains(" ")
                ? staffName.substring(0, staffName.indexOf(' ')) : staffName;
            final String reason    = shiftLabel + " ended at " + timeStr;
            final String tStr      = timeStr;
            new Thread(() ->
                EmailService.sendAutoOfflineNotification(emailRef, firstName, reason, tStr)
            ).start();
        }
 
        System.out.println("[AttendanceServlet] Auto-checkout: userId=" + userId
            + " logId=" + logId + " shiftId=" + shiftId
            + " at " + shiftEnd + " status=" + status);
    }
 
    // =========================================================
    // STATUS
    // =========================================================
    private void getStatus(Connection conn, int userId, PrintWriter out) throws Exception {
        // Run stale auto-checkout for this user before returning status
        autoCheckoutStaleLogsForUser(conn, userId);
 
        LocalDate today = LocalDate.now();
 
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT log_id, punch_in, punch_out, total_break_min, net_work_min, status, " +
                "COALESCE(shift_id, 0) AS shift_id " +
                "FROM attendance_logs WHERE user_id=? AND log_date=?")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(today));
            ResultSet rs = ps.executeQuery();
 
            if (!rs.next()) {
                out.print("{\"checkedIn\":false,\"state\":\"NOT_IN\",\"label\":\"Not Checked In\"}");
                return;
            }
 
            int       logId      = rs.getInt("log_id");
            Timestamp pIn        = rs.getTimestamp("punch_in");
            Timestamp pOut       = rs.getTimestamp("punch_out");
            int       shiftId    = rs.getInt("shift_id");
            boolean   checkedOut = pOut != null;
 
            int breakCount = 0;
            try (PreparedStatement bps = conn.prepareStatement(
                    "SELECT COALESCE(break_count, 0) FROM attendance_logs WHERE log_id=?")) {
                bps.setInt(1, logId);
                try (ResultSet brs = bps.executeQuery()) {
                    if (brs.next()) breakCount = brs.getInt(1);
                }
            }
            int remainingBreaks = Math.max(0, 2 - breakCount);
 
            boolean inBreak    = !checkedOut && hasOpenBreak(conn, logId);
            int     totalBreak = getLiveBreakMinutes(conn, logId);
 
            long netMin = rs.getLong("net_work_min");
            if (pIn != null && pOut == null) {
                long rawMin = ChronoUnit.MINUTES.between(pIn.toLocalDateTime(), LocalDateTime.now());
                netMin = Math.max(0, rawMin - totalBreak);
            }
 
            String state, label;
            if (checkedOut)   { state = "PUNCHED_OUT"; label = "Checked Out"; }
            else if (inBreak) { state = "ON_BREAK";    label = "On Break"; }
            else              { state = "WORKING";     label = "Working"; }
 
            String dayStatus;
            if (checkedOut) {
                dayStatus = rs.getString("status") != null ? rs.getString("status") : "ABSENT";
            } else if (pIn != null) {
                dayStatus = computeStatus(pIn, netMin, shiftId);
            } else {
                dayStatus = "ABSENT";
            }
 
            out.print("{"
                + "\"checkedIn\":true,"
                + "\"checkedOut\":" + checkedOut + ","
                + "\"inBreak\":" + inBreak + ","
                + "\"breakMin\":" + totalBreak + ","
                + "\"breakCount\":" + breakCount + ","
                + "\"remainingBreaks\":" + remainingBreaks + ","
                + "\"netMin\":" + netMin + ","
                + "\"state\":\"" + state + "\","
                + "\"label\":\"" + label + "\","
                + "\"status\":\"" + dayStatus + "\""
                + "}");
        }
    }
 
    // =========================================================
    // MY HISTORY (last 30 days)
    // =========================================================
    private void getMyHistory(Connection conn, int userId, PrintWriter out) throws Exception {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"rows\":[");
        boolean first = true;
 
        LocalDate today = LocalDate.now();
        LocalDate from  = today.minusDays(29);
 
        Map<LocalDate, ResultRow> logMap = new LinkedHashMap<>();
 
        String sql =
            "SELECT log_date, punch_in, punch_out, total_break_min, net_work_min, status " +
            "FROM attendance_logs " +
            "WHERE user_id = ? AND log_date >= ? AND log_date <= ? " +
            "ORDER BY log_date DESC";
 
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(from));
            ps.setDate(3, Date.valueOf(today));
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                LocalDate d    = rs.getDate("log_date").toLocalDate();
                Timestamp pIn  = rs.getTimestamp("punch_in");
                Timestamp pOut = rs.getTimestamp("punch_out");
 
                ResultRow row = new ResultRow();
                row.date     = d;
                row.punchIn  = pIn  != null ? pIn.toLocalDateTime().toLocalTime()
                                   .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                row.punchOut = pOut != null ? pOut.toLocalDateTime().toLocalTime()
                                   .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                row.breakMin = rs.getInt("total_break_min");
                row.netMin   = rs.getLong("net_work_min");
                row.status   = rs.getString("status");
 
                if (pIn != null && pOut == null && d.equals(today)) {
                    int liveLogId = getOpenLogId(conn, userId, today);
                    int liveBreak = liveLogId != -1 ? getLiveBreakMinutes(conn, liveLogId) : 0;
                    long totalMin = ChronoUnit.MINUTES.between(pIn.toLocalDateTime(), LocalDateTime.now());
                    row.netMin   = Math.max(0, totalMin - liveBreak);
                    row.breakMin = liveBreak;
 
                    int liveShiftId = 0;
                    if (liveLogId != -1) {
                        try (PreparedStatement shPs = conn.prepareStatement(
                                "SELECT COALESCE(shift_id,0) FROM attendance_logs WHERE log_id=?")) {
                            shPs.setInt(1, liveLogId);
                            ResultSet shRs = shPs.executeQuery();
                            if (shRs.next()) liveShiftId = shRs.getInt(1);
                        }
                    }
                    row.status = computeStatus(pIn, row.netMin, liveShiftId);
                }
 
                logMap.put(d, row);
            }
        }
 
        for (long i = 0; i <= 29; i++) {
            LocalDate day = today.minusDays(i);
            if (day.isAfter(today)) continue;
 
            if (!first) sb.append(",");
            first = false;
 
            if (logMap.containsKey(day)) {
                ResultRow r = logMap.get(day);
                sb.append("{")
                  .append("\"date\":\"").append(r.date).append("\",")
                  .append("\"punchIn\":").append(r.punchIn  != null ? "\""+r.punchIn+"\"" : "null").append(",")
                  .append("\"punchOut\":").append(r.punchOut != null ? "\""+r.punchOut+"\"" : "null").append(",")
                  .append("\"breakMin\":").append(r.breakMin).append(",")
                  .append("\"workHours\":\"").append(fmtMin(r.netMin)).append("\",")
                  .append("\"status\":\"").append(r.status != null ? r.status : "ABSENT").append("\"")
                  .append("}");
            } else {
                sb.append("{")
                  .append("\"date\":\"").append(day).append("\",")
                  .append("\"punchIn\":null,")
                  .append("\"punchOut\":null,")
                  .append("\"breakMin\":0,")
                  .append("\"workHours\":\"0h 0m\",")
                  .append("\"status\":\"ABSENT\"")
                  .append("}");
            }
        }
 
        sb.append("]}");
        out.print(sb);
    }
 
    // =========================================================
    // BREAK LOG
    // =========================================================
    private void getBreakLog(Connection conn, int userId, PrintWriter out) throws Exception {
        LocalDate today = LocalDate.now();
        StringBuilder sb = new StringBuilder("{\"success\":true,\"breaks\":[");
 
        int logId = -1;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT log_id FROM attendance_logs WHERE user_id=? AND log_date=?")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(today));
            ResultSet rs = ps.executeQuery();
            if (rs.next()) logId = rs.getInt("log_id");
        }
 
        if (logId != -1) {
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT break_start, break_end, duration_min FROM staff_break_logs " +
                    "WHERE log_id=? ORDER BY break_id")) {
                ps.setInt(1, logId);
                ResultSet rs = ps.executeQuery();
                boolean first = true;
                while (rs.next()) {
                    if (!first) sb.append(",");
                    first = false;
 
                    String start = rs.getTimestamp("break_start") != null
                            ? rs.getTimestamp("break_start").toLocalDateTime().toLocalTime()
                                 .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                    String end = rs.getTimestamp("break_end") != null
                            ? rs.getTimestamp("break_end").toLocalDateTime().toLocalTime()
                                 .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                    Integer duration = rs.getObject("duration_min") != null
                            ? rs.getInt("duration_min") : null;
 
                    sb.append("{")
                      .append("\"start\":").append(start    != null ? "\"" + start    + "\"" : "null")
                      .append(",\"end\":").append(end       != null ? "\"" + end       + "\"" : "null")
                      .append(",\"duration\":").append(duration != null ? duration : "null")
                      .append("}");
                }
            }
        }
        sb.append("]}");
        out.print(sb);
    }
 
    // =========================================================
    // ADMIN SUMMARY
    // =========================================================
    private void getAdminSummary(Connection conn, PrintWriter out) throws Exception {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"rows\":[");
 
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT u.id, CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS full_name, " +
                "u.role, al.log_id, al.punch_in, al.punch_out, al.log_date, " +
                "COALESCE(al.shift_id, 0)       AS shift_id, " +
                "COALESCE(al.total_break_min,0) AS total_break_min, " +
                "COALESCE(al.net_work_min,0)    AS net_work_min, " +
                "COALESCE(al.status,'ABSENT')   AS day_status " +
                "FROM users u " +
                "LEFT JOIN attendance_logs al ON al.user_id=u.id AND al.log_date=CURDATE() " +
                "WHERE u.role IN ('staff','admin','viewer') " +
                "ORDER BY al.punch_in DESC")) {
 
            ResultSet rs = ps.executeQuery();
            boolean first = true;
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
 
                Timestamp pInTs  = rs.getTimestamp("punch_in");
                Timestamp pOutTs = rs.getTimestamp("punch_out");
 
                String pIn  = pInTs  != null
                        ? pInTs.toLocalDateTime().toLocalTime()
                               .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                String pOut = pOutTs != null
                        ? pOutTs.toLocalDateTime().toLocalTime()
                                .truncatedTo(ChronoUnit.SECONDS).toString() : null;
 
                boolean isLate = false;
                String  lateBy = "";
                int     sId    = rs.getInt("shift_id");
                java.sql.Date logDate = rs.getDate("log_date");
 
                if (pInTs != null && sId >= 1 && sId <= 3 && logDate != null) {
                    int[][] shiftStarts = {{6, 0}, {14, 0}, {22, 0}};
                    int[]   s           = shiftStarts[sId - 1];
                    java.time.LocalDateTime shiftStart =
                        logDate.toLocalDate().atTime(s[0], s[1]);
                    java.time.LocalDateTime bufferEnd  = shiftStart.plusMinutes(10);
                    java.time.LocalDateTime actualIn   = pInTs.toLocalDateTime();
 
                    if (actualIn.isAfter(bufferEnd)) {
                        isLate = true;
                        long lateMin = ChronoUnit.MINUTES.between(bufferEnd, actualIn);
                        lateBy = lateMin + " min late";
                    }
                }
 
                String state;
                if (pInTs == null)        { state = "NOT_IN"; }
                else if (pOutTs != null)  { state = "PUNCHED_OUT"; }
                else {
                    int logId = rs.getInt("log_id");
                    state = hasOpenBreak(conn, logId) ? "ON_BREAK" : "WORKING";
                }
 
                sb.append("{")
                  .append("\"name\":\"").append(esc(rs.getString("full_name"))).append("\"")
                  .append(",\"role\":\"").append(rs.getString("role")).append("\"")
                  .append(",\"punchIn\":").append(pIn  != null ? "\"" + pIn  + "\"" : "null")
                  .append(",\"punchOut\":").append(pOut != null ? "\"" + pOut + "\"" : "null")
                  .append(",\"breakMin\":").append(rs.getInt("total_break_min"))
                  .append(",\"netMin\":").append(rs.getLong("net_work_min"))
                  .append(",\"dayStatus\":\"").append(rs.getString("day_status")).append("\"")
                  .append(",\"state\":\"").append(state).append("\"")
                  .append(",\"isLate\":").append(isLate)
                  .append(",\"lateBy\":\"").append(esc(lateBy)).append("\"")
                  .append("}");
            }
        }
        sb.append("]}");
        out.print(sb);
    }
 
    // =========================================================
    // SLOT SUMMARY
    // =========================================================
    private void getSlotSummary(Connection conn, int userId, PrintWriter out) throws Exception {
        String role = "";
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT role FROM users WHERE id = ?")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) role = rs.getString("role");
        }
        if (!"delivery_staff".equals(role)) {
            out.print("{\"success\":false,\"message\":\"Not a delivery staff account\"}");
            return;
        }
 
        com.sibs.dao.SlotDAO slotDAO = new com.sibs.dao.SlotDAO();
        java.util.List<java.util.Map<String, Object>> slots = slotDAO.getTodaySlotSummary(userId);
 
        StringBuilder sb = new StringBuilder("{\"success\":true,\"slots\":[");
        boolean first = true;
        for (java.util.Map<String, Object> s : slots) {
            if (!first) sb.append(",");
            first = false;
            sb.append("{")
              .append("\"bookingId\":").append(s.get("bookingId")).append(",")
              .append("\"slotId\":").append(s.get("slotId")).append(",")
              .append("\"label\":\"").append(esc((String) s.get("label"))).append("\",")
              .append("\"startTime\":\"").append(s.get("startTime")).append("\",")
              .append("\"endTime\":\"").append(s.get("endTime")).append("\",")
              .append("\"status\":\"").append(s.get("status")).append("\",")
              .append("\"deliveriesDone\":").append(s.get("deliveriesDone")).append(",")
              .append("\"bonusPaid\":").append(s.get("bonusPaid")).append(",")
              .append("\"breakMinutes\":").append(s.get("breakMinutes"))
              .append("}");
        }
        sb.append("]}");
        out.print(sb);
    }
 
    // =========================================================
    // HELPERS
    // =========================================================
 
    /**
     * Returns the wall-clock time when the given shift ends,
     * accounting for night shift crossing midnight.
     */
    private LocalDateTime getShiftEnd(int shiftId, LocalDate logDate) {
        switch (shiftId) {
            case 1: return logDate.atTime(14, 0);
            case 2: return logDate.atTime(22, 0);
            case 3: return logDate.plusDays(1).atTime(6, 0);  // night shift ends next day
            default: return null;
        }
    }
 
    private java.time.LocalTime getShiftStart(int shiftId) {
        switch (shiftId) {
            case 1:  return java.time.LocalTime.of(6,  0);
            case 2:  return java.time.LocalTime.of(14, 0);
            case 3:  return java.time.LocalTime.of(22, 0);
            default: return null;
        }
    }
 
    private String computeStatus(java.sql.Timestamp punchIn, long netMin, int shiftId) {
        if (punchIn == null) return "ABSENT";
 
        java.time.LocalTime shiftStart = getShiftStart(shiftId);
        boolean isLate = false;
 
        if (shiftStart != null) {
            java.time.LocalTime buffer   = shiftStart.plusMinutes(10);
            java.time.LocalTime actualIn = punchIn.toLocalDateTime().toLocalTime();
            isLate = actualIn.isAfter(buffer);
        }
 
        String workStatus;
        if      (netMin >= 450) workStatus = "PRESENT";
        else if (netMin >= 240) workStatus = "HALF_DAY";
        else                    workStatus = "ABSENT";
 
        if (isLate) {
            switch (workStatus) {
                case "PRESENT":  return "LATE_PRESENT";
                case "HALF_DAY": return "LATE_HALF_DAY";
                default:         return "LATE_ABSENT";
            }
        }
        return workStatus;
    }
 
    private int getOpenLogId(Connection conn, int userId, LocalDate date) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT log_id FROM attendance_logs " +
                "WHERE user_id=? AND log_date=? AND punch_out IS NULL")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(date));
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt("log_id") : -1;
        }
    }
 
    private boolean hasOpenBreak(Connection conn, int logId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT break_id FROM staff_break_logs " +
                "WHERE log_id=? AND break_end IS NULL LIMIT 1")) {
            ps.setInt(1, logId);
            return ps.executeQuery().next();
        }
    }
 
    private void closeOpenBreak(Connection conn, int logId, Timestamp now) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE staff_break_logs SET break_end=?, " +
                "duration_min=TIMESTAMPDIFF(MINUTE,break_start,?) " +
                "WHERE log_id=? AND break_end IS NULL")) {
            ps.setTimestamp(1, now);
            ps.setTimestamp(2, now);
            ps.setInt(3, logId);
            ps.executeUpdate();
        }
    }
 
    private int getTotalBreakMin(Connection conn, int logId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COALESCE(SUM(duration_min),0) FROM staff_break_logs WHERE log_id=?")) {
            ps.setInt(1, logId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        }
    }
 
    private int getLiveBreakMinutes(Connection conn, int logId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COALESCE(SUM(TIMESTAMPDIFF(MINUTE,break_start,COALESCE(break_end,NOW()))),0) " +
                "FROM staff_break_logs WHERE log_id=?")) {
            ps.setInt(1, logId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        }
    }
 
    private void updateUserStatus(Connection conn, int userId, String status) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE users SET status=? WHERE id=?")) {
            ps.setString(1, status);
            ps.setInt(2, userId);
            ps.executeUpdate();
        }
    }
 
    private String fmtMin(long min) { return (min / 60) + "h " + (min % 60) + "m"; }
 
    private String esc(String s) {
        return s == null ? "" : s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
 
    private static class ResultRow {
        LocalDate date;
        String punchIn, punchOut, status;
        int    breakMin;
        long   netMin;
    }
}