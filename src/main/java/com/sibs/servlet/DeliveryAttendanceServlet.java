package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import java.io.*;
import java.sql.*;
import java.time.*;
 

public class DeliveryAttendanceServlet extends HttpServlet {
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        PrintWriter out = resp.getWriter();
 
        String action   = req.getParameter("action");
        String staffIdP = req.getParameter("staffId");
 
        // close_expired is called by the client-side 60s poll — no session needed
        if ("close_expired".equals(action)) {
            try (Connection conn = DBConnection.getConnection()) {
                closeExpiredSessions(conn, out);
            } catch (Exception e) {
                e.printStackTrace();
                out.print("{\"success\":false,\"message\":\"" + esc(e.getMessage()) + "\"}");
            }
            return;
        }
 
        // All other actions require authentication
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Not authenticated\"}");
            return;
        }
 
        try (Connection conn = DBConnection.getConnection()) {
            if ("today_all".equals(action)) {
                getTodayAll(conn, out);
 
            } else if ("week_summary".equals(action) && staffIdP != null) {
                int staffId = Integer.parseInt(staffIdP);
                getWeekSummary(conn, staffId, out);
 
            } else if ("monthly_report".equals(action) && staffIdP != null) {
                int staffId = Integer.parseInt(staffIdP);
                getMonthlyReport(conn, staffId,
                        req.getParameter("month"), req.getParameter("year"), out);
 
            } else {
                out.print("{\"success\":false,\"message\":\"Unknown action or missing staffId\"}");
            }
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":\"" + esc(e.getMessage()) + "\"}");
        }
    }
 
    // ═════════════════════════════════════════════════════════════════════
    //  TODAY ALL
    // ═════════════════════════════════════════════════════════════════════
    private void getTodayAll(Connection conn, PrintWriter out) throws SQLException {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"staff\":[");
 
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT u.id AS staff_id, " +
                "       COALESCE(da.hours_worked, " +
                "         ROUND(TIMESTAMPDIFF(SECOND,da.punch_in," +
                "               COALESCE(da.punch_out,NOW()))/3600.0,2)) AS today_hours, " +
                "       (da.punch_out IS NULL AND da.punch_in IS NOT NULL) AS is_active " +
                "FROM users u " +
                "LEFT JOIN delivery_attendance da ON da.staff_id=u.id AND da.work_date=CURDATE() " +
                "WHERE u.role='delivery_staff'")) {
            ResultSet rs = ps.executeQuery();
            boolean first = true;
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
                sb.append("{\"staffId\":").append(rs.getInt("staff_id"))
                  .append(",\"todayHours\":").append(
                      rs.getBigDecimal("today_hours") != null
                      ? rs.getBigDecimal("today_hours").setScale(2, java.math.RoundingMode.HALF_UP)
                      : 0)
                  .append(",\"isActive\":").append(rs.getInt("is_active") == 1)
                  .append("}");
            }
        }
        sb.append("]}");
        out.print(sb);
    }
 
    // ═════════════════════════════════════════════════════════════════════
    //  WEEK SUMMARY
    // ═════════════════════════════════════════════════════════════════════
    private void getWeekSummary(Connection conn, int staffId, PrintWriter out) throws SQLException {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"rows\":[");
 
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT da.work_date, da.punch_in, da.punch_out, " +
                "       COALESCE(da.hours_worked, " +
                "         ROUND(TIMESTAMPDIFF(SECOND,da.punch_in," +
                "               COALESCE(da.punch_out,NOW()))/3600.0,2)) AS hours_worked, " +
                "       (da.punch_out IS NULL AND da.punch_in IS NOT NULL) AS is_active " +
                "FROM delivery_attendance da " +
                "WHERE da.staff_id=? " +
                "ORDER BY da.work_date DESC LIMIT 7")) {
            ps.setInt(1, staffId);
            ResultSet rs = ps.executeQuery();
 
            boolean first = true;
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
 
                java.sql.Date sqlDate = rs.getDate("work_date");
                String workDateStr    = sqlDate != null ? sqlDate.toString() : "";
                Timestamp piTs   = rs.getTimestamp("punch_in");
                Timestamp poTs   = rs.getTimestamp("punch_out");
                String punchIn   = piTs != null ? fmtTime(piTs) : null;
                String punchOut  = poTs != null ? fmtTime(poTs) : null;
                boolean isActive = rs.getInt("is_active") == 1;
                double hoursWorked = rs.getBigDecimal("hours_worked") != null
                                     ? rs.getBigDecimal("hours_worked").doubleValue() : 0.0;
 
                int breakCount = 0, totalBreakMin = 0;
                try (PreparedStatement bp = conn.prepareStatement(
                        "SELECT COUNT(*) AS cnt, " +
                        "COALESCE(SUM(TIMESTAMPDIFF(MINUTE,bl.break_start," +
                        "  COALESCE(bl.break_end,NOW()))),0) AS total_min " +
                        "FROM break_logs bl " +
                        "WHERE bl.staff_id=? AND DATE(bl.break_start)=?")) {
                    bp.setInt(1, staffId);
                    bp.setDate(2, sqlDate);
                    ResultSet br = bp.executeQuery();
                    if (br.next()) {
                        breakCount    = br.getInt("cnt");
                        totalBreakMin = br.getInt("total_min");
                    }
                }
 
                String dayStatus;
                if (piTs == null) {
                    dayStatus = "ABSENT";
                } else if (isActive) {
                    dayStatus = hoursWorked >= 8 ? "PRESENT" : "IN_PROGRESS";
                } else {
                    if (hoursWorked >= 8)      dayStatus = "PRESENT";
                    else if (hoursWorked >= 4) dayStatus = "HALF_DAY";
                    else                        dayStatus = "ABSENT";
                }
 
                sb.append("{")
                  .append("\"workDate\":\"").append(esc(workDateStr)).append("\"")
                  .append(",\"punchIn\":").append(jsonStr(punchIn))
                  .append(",\"punchOut\":").append(jsonStr(punchOut))
                  .append(",\"hoursWorked\":").append(String.format("%.2f", hoursWorked))
                  .append(",\"breakCount\":").append(breakCount)
                  .append(",\"totalBreakMin\":").append(totalBreakMin)
                  .append(",\"isActive\":").append(isActive)
                  .append(",\"dayStatus\":\"").append(esc(dayStatus)).append("\"")
                  .append("}");
            }
        }
        sb.append("]}");
        out.print(sb);
    }
 
    // ═════════════════════════════════════════════════════════════════════
    //  MONTHLY REPORT
    // ═════════════════════════════════════════════════════════════════════
    private void getMonthlyReport(Connection conn, int staffId,
                                  String monthParam, String yearParam,
                                  PrintWriter out) throws SQLException {
        int year  = yearParam  != null ? Integer.parseInt(yearParam)  : LocalDate.now().getYear();
        int month = monthParam != null ? Integer.parseInt(monthParam) : LocalDate.now().getMonthValue();
 
        StringBuilder sb = new StringBuilder();
        sb.append("{\"success\":true,\"year\":").append(year)
          .append(",\"month\":").append(month).append(",\"rows\":[");
 
        int totalPresent = 0, totalHalf = 0, totalAbsent = 0;
        double totalHours = 0;
 
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT da.work_date, da.punch_in, da.punch_out, " +
                "       COALESCE(da.hours_worked, " +
                "         ROUND(TIMESTAMPDIFF(SECOND,da.punch_in," +
                "               COALESCE(da.punch_out,NOW()))/3600.0,2)) AS hours_worked " +
                "FROM delivery_attendance da " +
                "WHERE da.staff_id=? AND MONTH(da.work_date)=? AND YEAR(da.work_date)=? " +
                "ORDER BY da.work_date ASC")) {
            ps.setInt(1, staffId);
            ps.setInt(2, month);
            ps.setInt(3, year);
            ResultSet rs = ps.executeQuery();
 
            boolean first = true;
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
 
                java.sql.Date sqlDate = rs.getDate("work_date");
                String workDateStr    = sqlDate != null ? sqlDate.toString() : "";
                Timestamp piTs        = rs.getTimestamp("punch_in");
                Timestamp poTs        = rs.getTimestamp("punch_out");
                double hrs            = rs.getBigDecimal("hours_worked") != null
                                        ? rs.getBigDecimal("hours_worked").doubleValue() : 0.0;
 
                int breakCount = 0, breakMin = 0;
                try (PreparedStatement bp = conn.prepareStatement(
                        "SELECT COUNT(*) AS cnt, " +
                        "COALESCE(SUM(TIMESTAMPDIFF(MINUTE,bl.break_start," +
                        "  COALESCE(bl.break_end,NOW()))),0) AS total_min " +
                        "FROM break_logs bl WHERE bl.staff_id=? AND DATE(bl.break_start)=?")) {
                    bp.setInt(1, staffId);
                    bp.setDate(2, sqlDate);
                    ResultSet br = bp.executeQuery();
                    if (br.next()) { breakCount = br.getInt("cnt"); breakMin = br.getInt("total_min"); }
                }
 
                String dayStatus;
                if (piTs == null)        dayStatus = "ABSENT";
                else if (hrs >= 8)       { dayStatus = "PRESENT";  totalPresent++; }
                else if (hrs >= 4)       { dayStatus = "HALF_DAY"; totalHalf++;    }
                else                     { dayStatus = "ABSENT";   totalAbsent++;  }
 
                totalHours += hrs;
 
                sb.append("{")
                  .append("\"workDate\":\"").append(esc(workDateStr)).append("\"")
                  .append(",\"punchIn\":").append(jsonStr(piTs != null ? fmtTime(piTs) : null))
                  .append(",\"punchOut\":").append(jsonStr(poTs != null ? fmtTime(poTs) : null))
                  .append(",\"hoursWorked\":").append(String.format("%.2f", hrs))
                  .append(",\"breakCount\":").append(breakCount)
                  .append(",\"totalBreakMin\":").append(breakMin)
                  .append(",\"dayStatus\":\"").append(esc(dayStatus)).append("\"")
                  .append("}");
            }
        }
 
        sb.append("]")
          .append(",\"summary\":{")
          .append("\"totalPresent\":").append(totalPresent)
          .append(",\"totalHalf\":").append(totalHalf)
          .append(",\"totalAbsent\":").append(totalAbsent)
          .append(",\"totalHours\":").append(String.format("%.2f", totalHours))
          .append("}}");
 
        out.print(sb);
    }
 
    // ═════════════════════════════════════════════════════════════════════
    //  CLOSE EXPIRED SESSIONS
    //
    //  Three cases that force offline:
    //    A. punched_in_at is from a previous day  → close at 23:59:59 of that day
    //    B. no slot booked today at all            → close at NOW()
    //    C. today's slot has expired               → close at slot end_time
    // ═════════════════════════════════════════════════════════════════════
    private void closeExpiredSessions(Connection conn, PrintWriter out) throws SQLException {
 
        // Find all delivery staff who are ONLINE or BREAK
        String findStaffSql =
            "SELECT u.id AS staff_id, u.punched_in_at " +
            "FROM users u " +
            "WHERE u.role = 'delivery_staff' " +
            "  AND u.status IN ('ONLINE','BREAK') " +
            "  AND u.punched_in_at IS NOT NULL";
 
        int closedCount = 0;
 
        try (PreparedStatement findPs = conn.prepareStatement(findStaffSql);
             ResultSet staffRs = findPs.executeQuery()) {
 
            while (staffRs.next()) {
                int       staffId   = staffRs.getInt("staff_id");
                Timestamp punchedIn = staffRs.getTimestamp("punched_in_at");
 
                boolean       shouldOffline    = false;
                boolean       isPreviousDay    = false;
                boolean       noSlotToday      = false;
                int           expiredBookingId = 0;
                java.sql.Time expiredSlotEnd   = null;
 
                // ── Case A: punched in from a previous calendar day ────────
                LocalDate punchDate = punchedIn.toLocalDateTime().toLocalDate();
                if (punchDate.isBefore(LocalDate.now())) {
                    isPreviousDay = true;
                    shouldOffline = true;
                }
 
                if (!shouldOffline) {
                    // ── Case B: no slot booked today at all ────────────────
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT COUNT(*) FROM staff_slot_bookings " +
                            "WHERE staff_id = ? AND booking_date = CURDATE() " +
                            "  AND status NOT IN ('CANCELLED')")) {
                        ps.setInt(1, staffId);
                        ResultSet rs = ps.executeQuery();
                        if (rs.next() && rs.getInt(1) == 0) {
                            noSlotToday   = true;
                            shouldOffline = true;
                        }
                    }
                }
 
                if (!shouldOffline) {
                    // ── Case C: today's slot has expired ───────────────────
                    // ✅ FIX 2: Cast punch_in to TIME explicitly in SQL
                    //    instead of relying on JDBC Timestamp → TIME comparison
                    //    which behaves differently across MySQL versions
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT ssb.booking_id, ds.end_time " +
                            "FROM staff_slot_bookings ssb " +
                            "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
                            "WHERE ssb.staff_id = ? " +
                            "  AND ssb.booking_date = CURDATE() " +
                            "  AND ssb.status IN ('BOOKED','ACTIVE','BLOCKED') " +
                            "  AND ds.end_time <= CURTIME() " +
                            "ORDER BY ds.end_time DESC LIMIT 1")) {
                        // ✅ FIX 3: Removed the ds.start_time <= TIME(punchedIn) check —
                        //    that was the main bug: if punch happened at e.g. 09:58 and
                        //    slot starts at 10:00, the condition failed and nothing closed.
                        //    We only need end_time <= NOW() to know the slot is over.
                        ps.setInt(1, staffId);
                        ResultSet rs = ps.executeQuery();
                        if (rs.next()) {
                            expiredBookingId = rs.getInt("booking_id");
                            expiredSlotEnd   = rs.getTime("end_time");
                            shouldOffline    = true;
                        }
                    }
                }
 
                if (!shouldOffline) continue;
 
                // ── a. Set OFFLINE ─────────────────────────────────────────
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET status='OFFLINE', is_online=0, punched_in_at=NULL " +
                        "WHERE id=?")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }
 
                // ── b. Close any open break log ────────────────────────────
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE break_logs SET break_end=NOW() " +
                        "WHERE staff_id=? AND break_end IS NULL")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }
 
                // ── c. Punch out delivery_attendance ───────────────────────
                Timestamp closeAt;
                if (isPreviousDay) {
                    // Close at 23:59:59 of the day they punched in
                    closeAt = Timestamp.valueOf(punchDate.atTime(23, 59, 59));
                } else if (expiredSlotEnd != null) {
                    // Close at exact slot end (fair — no poll-delay penalty)
                    closeAt = Timestamp.valueOf(
                        LocalDate.now().atTime(expiredSlotEnd.toLocalTime()));
                } else {
                    // No slot at all — close at NOW()
                    closeAt = new Timestamp(System.currentTimeMillis());
                }
 
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE delivery_attendance " +
                        "SET punch_out = ?, " +
                        "    hours_worked = ROUND(" +
                        "        TIMESTAMPDIFF(SECOND, punch_in, ?) / 3600.0, 2) " +
                        "WHERE staff_id = ? AND punch_out IS NULL")) {
                    ps.setTimestamp(1, closeAt);
                    ps.setTimestamp(2, closeAt);
                    ps.setInt(3, staffId);
                    ps.executeUpdate();
                }
 
                // ── d. Mark slot COMPLETED ─────────────────────────────────
                if (expiredBookingId > 0) {
                    try (PreparedStatement ps = conn.prepareStatement(
                            "UPDATE staff_slot_bookings SET status='COMPLETED' " +
                            "WHERE booking_id=?")) {
                        ps.setInt(1, expiredBookingId);
                        ps.executeUpdate();
                    }
                }
 
                // ── e. Notify staff ────────────────────────────────────────
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO staff_notifications " +
                        "(staff_id, message, is_read, created_at) " +
                        "VALUES (?, ?, 0, NOW())")) {
                    ps.setInt(1, staffId);
                    ps.setString(2,
                        "⏰ Your slot has ended. You have been automatically taken " +
                        "offline and attendance has been recorded.");
                    ps.executeUpdate();
                }
 
                closedCount++;
                System.out.println("[closeExpiredSessions] staffId=" + staffId
                    + (isPreviousDay  ? " — previous day cleanup"
                     : noSlotToday    ? " — no slot booked today"
                     : " — slot ended at " + expiredSlotEnd));
            }
        }
 
        out.print("{\"success\":true,\"closed\":" + closedCount + "}");
    }
 
    // ─────────────────────────────────────────────────────────────────────
    //  Helpers
    // ─────────────────────────────────────────────────────────────────────
    private String fmtTime(Timestamp ts) {
        LocalTime t  = ts.toLocalDateTime().toLocalTime();
        int hour     = t.getHour();
        int min      = t.getMinute();
        String ampm  = hour >= 12 ? "PM" : "AM";
        int h12      = hour % 12;
        if (h12 == 0) h12 = 12;
        return String.format("%02d:%02d %s", h12, min, ampm);
    }
 
    private String jsonStr(String val) {
        return val != null ? "\"" + val + "\"" : "null";
    }
 
    private String esc(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}
 