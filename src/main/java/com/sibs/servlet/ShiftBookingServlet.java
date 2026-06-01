package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
import com.sibs.dao.StaffNotificationHelper;
import jakarta.servlet.http.*;
import java.io.*;
import java.sql.*;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

public class ShiftBookingServlet extends HttpServlet {

    private static final String[] SHIFT_NAMES = {
        "Morning (6 AM \u2013 2 PM)",
        "Evening (2 PM \u2013 10 PM)",
        "Night   (10 PM \u2013 6 AM)"
    };

    private static final int[] SHIFT_START_H = {6, 14, 22};
    private static final int[] SHIFT_END_H   = {14, 22, 6};

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse res) throws IOException {
        process(req, res);
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse res) throws IOException {
        process(req, res);
    }

    private void process(HttpServletRequest req, HttpServletResponse res) throws IOException {
        res.setContentType("application/json");
        PrintWriter out = res.getWriter();

        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Session expired\"}");
            return;
        }

        int     userId = (Integer) session.getAttribute("userId");
        String action = req.getParameter("action");

        try (Connection conn = DBConnection.getConnection()) {
            switch (action == null ? "" : action) {
                case "select":        staffSelectShift(conn, userId, req, out);   break;
                case "myShift":       getMyTodayShift(conn, userId, out);         break;
                case "todayShifts":   getTodayShifts(conn, out);                  break;
                case "preBook":       preBookShift(conn, userId, req, out);       break;
                case "myBookings":    getMyUpcomingBookings(conn, userId, out);   break;
                case "cancelBooking": cancelBooking(conn, userId, req, out);      break;
                default:
                    out.print("{\"success\":false,\"message\":\"Invalid action\"}");
            }
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":\"" + esc(e.getMessage()) + "\"}");
        }
    }

    // ── Staff selects / changes today's shift ────────────────────────────────
    private void staffSelectShift(Connection conn, int userId,
                                  HttpServletRequest req, PrintWriter out) throws Exception {
        int shiftId = parseShiftId(req, out);
        if (shiftId == -1) return;

        LocalDate today = LocalDate.now();

        if (hasCheckedInToday(conn, userId, today)) {
            out.print("{\"success\":false,\"message\":\"Cannot change shift after checking in\"}");
            return;
        }

        upsertShiftBooking(conn, userId, shiftId, today);

        String shiftName = SHIFT_NAMES[shiftId - 1];

        // ── Notifications ─────────────────────────────────────────────────────
        fireShiftNotifications(conn, userId, shiftId, shiftName, today.toString(), false);
        // ─────────────────────────────────────────────────────────────────────

        out.print("{\"success\":true,"
                + "\"message\":\"Shift selected: " + shiftName + "\","
                + "\"shiftId\":"     + shiftId + ","
                + "\"shiftName\":\"" + shiftName + "\"}");
    }

    // ── PRE-BOOKING ───────────────────────────────────────────────────────────
    private void preBookShift(Connection conn, int userId,
                              HttpServletRequest req, PrintWriter out) throws Exception {
        int shiftId = parseShiftId(req, out);
        if (shiftId == -1) return;

        String dateParam = req.getParameter("date");
        if (dateParam == null || dateParam.isBlank()) {
            out.print("{\"success\":false,\"message\":\"Date is required\"}");
            return;
        }

        LocalDate bookDate;
        try {
            bookDate = LocalDate.parse(dateParam);
        } catch (Exception e) {
            out.print("{\"success\":false,\"message\":\"Invalid date format\"}");
            return;
        }

        LocalDate today = LocalDate.now();

        if (bookDate.isBefore(today)) {
            out.print("{\"success\":false,\"message\":\"Cannot pre-book a past date\"}");
            return;
        }

        if (bookDate.isEqual(today)) {
            if (hasCheckedInToday(conn, userId, today)) {
                out.print("{\"success\":false,\"message\":\"Cannot change shift after checking in\"}");
                return;
            }
        }

        if (ChronoUnit.DAYS.between(today, bookDate) > 14) {
            out.print("{\"success\":false,\"message\":\"Cannot pre-book more than 14 days in advance\"}");
            return;
        }

        upsertShiftBooking(conn, userId, shiftId, bookDate);

        String shiftName = SHIFT_NAMES[shiftId - 1];

        // ── Notifications (pre-book) ──────────────────────────────────────────
        fireShiftNotifications(conn, userId, shiftId, shiftName, bookDate.toString(), true);
        // ─────────────────────────────────────────────────────────────────────

        out.print("{\"success\":true,"
                + "\"message\":\"Pre-booked " + shiftName + " for " + bookDate + "\","
                + "\"shiftId\":"     + shiftId + ","
                + "\"shiftName\":\"" + shiftName + "\","
                + "\"date\":\"" + bookDate + "\"}");
    }

    // ── Fire shift-booked notifications + email ───────────────────────────────
    private void fireShiftNotifications(Connection conn, int userId,
                                         int shiftId, String shiftName,
                                         String dateStr, boolean isPreBook) throws Exception {
        String staffName  = StaffNotificationHelper.getStaffName(userId);
        String staffEmail = StaffNotificationHelper.getStaffEmail(userId);
        String label      = isPreBook ? "Pre-booked" : "Shift selected";

        // Staff bell notification
        StaffNotificationHelper.pushStaff(
            userId,
            "SHIFT_BOOKED",
            label + ": " + shiftName,
            dateStr
        );

        // Admin bell notification
        StaffNotificationHelper.pushAdmin(
            "SHIFT_BOOKED",
            staffName + " booked " + shiftName,
            staffName + " has " + (isPreBook ? "pre-booked" : "selected") +
                " the " + shiftName + " shift for " + dateStr + ".",
            userId,
            staffName
        );

        // New unified notification engine hook (Triggers both admin & staff bells)
        StaffNotificationHelper.pushShiftBooked(userId, staffName, shiftName, dateStr);

        // Email to staff
        if (staffEmail != null) {
            new Thread(() ->
                EmailService.sendShiftBookedConfirmation(
                    staffEmail,
                    staffName.contains(" ") ? staffName.substring(0, staffName.indexOf(' ')) : staffName,
                    shiftName,
                    dateStr,
                    getShiftStartTime(shiftId),
                    getShiftEndTime(shiftId),
                    userId   // use userId as a loose booking reference
                )
            ).start();
        }
    }

    private String getShiftStartTime(int shiftId) {
        switch (shiftId) {
            case 1: return "6:00 AM";
            case 2: return "2:00 PM";
            case 3: return "10:00 PM";
            default: return "";
        }
    }

    private String getShiftEndTime(int shiftId) {
        switch (shiftId) {
            case 1: return "2:00 PM";
            case 2: return "10:00 PM";
            case 3: return "6:00 AM";
            default: return "";
        }
    }

    // ── Cancel a pre-booking ──────────────────────────────────────────────────
    private void cancelBooking(Connection conn, int userId,
                               HttpServletRequest req, PrintWriter out) throws Exception {
        String dateParam = req.getParameter("date");
        if (dateParam == null) {
            out.print("{\"success\":false,\"message\":\"Date required\"}");
            return;
        }
        LocalDate date;
        try { date = LocalDate.parse(dateParam); }
        catch (Exception e) {
            out.print("{\"success\":false,\"message\":\"Invalid date\"}");
            return;
        }

        LocalDate today = LocalDate.now();
        if (date.isEqual(today) && hasCheckedInToday(conn, userId, today)) {
            out.print("{\"success\":false,\"message\":\"Cannot cancel today\\'s shift after checking in\"}");
            return;
        }
        if (date.isBefore(today)) {
            out.print("{\"success\":false,\"message\":\"Cannot cancel a past booking\"}");
            return;
        }

        try (PreparedStatement ps = conn.prepareStatement(
                "DELETE FROM shift_bookings WHERE user_id=? AND work_date=?")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(date));
            int rows = ps.executeUpdate();
            if (rows == 0) {
                out.print("{\"success\":false,\"message\":\"No booking found for that date\"}");
            } else {
                out.print("{\"success\":true,\"message\":\"Booking cancelled for " + date + "\"}");
            }
        }
    }

    // ── My upcoming bookings ──────────────────────────────────────────────────
    private void getMyUpcomingBookings(Connection conn, int userId, PrintWriter out) throws Exception {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"bookings\":[");
        boolean first = true;

        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT work_date, shift_id FROM shift_bookings " +
                "WHERE user_id=? AND work_date >= CURDATE() " +
                "ORDER BY work_date LIMIT 14")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
                int sid = rs.getInt("shift_id");
                String d = rs.getDate("work_date").toString();
                sb.append("{")
                  .append("\"date\":\"").append(d).append("\",")
                  .append("\"shiftId\":").append(sid).append(",")
                  .append("\"shiftName\":\"").append(SHIFT_NAMES[sid - 1]).append("\"")
                  .append("}");
            }
        }
        sb.append("]}");
        out.print(sb);
    }

    // ── Staff: get my shift for today ─────────────────────────────────────────
    private void getMyTodayShift(Connection conn, int userId, PrintWriter out) throws Exception {
        boolean checkedIn = hasCheckedInToday(conn, userId, LocalDate.now());

        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT shift_id FROM shift_bookings WHERE user_id=? AND work_date=CURDATE()")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                int sid = rs.getInt("shift_id");
                out.print("{\"success\":true,\"hasShift\":true,"
                        + "\"checkedIn\":" + checkedIn + ","
                        + "\"shiftId\":"    + sid + ","
                        + "\"shiftName\":\"" + SHIFT_NAMES[sid - 1] + "\"}");
                return;
            }
        }

        if (checkedIn) {
            int inferredShift = inferShiftFromPunchIn(conn, userId);
            if (inferredShift >= 1 && inferredShift <= 3) {
                upsertShiftBooking(conn, userId, inferredShift, LocalDate.now());
                patchAttendanceShiftId(conn, userId, inferredShift);
                out.print("{\"success\":true,\"hasShift\":true,"
                        + "\"checkedIn\":true,"
                        + "\"shiftId\":"    + inferredShift + ","
                        + "\"shiftName\":\"" + SHIFT_NAMES[inferredShift - 1] + "\"}");
                return;
            }
            out.print("{\"success\":true,\"hasShift\":true,\"checkedIn\":true,"
                    + "\"shiftId\":0,\"shiftName\":\"Unknown Shift\"}");
            return;
        }

        out.print("{\"success\":true,\"hasShift\":false,"
                + "\"checkedIn\":false,"
                + "\"allShifts\":" + buildAllShiftsJson() + "}");
    }

    // ── Admin: today's shift overview ─────────────────────────────────────────
    private void getTodayShifts(Connection conn, PrintWriter out) throws Exception {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"shifts\":[");
        java.text.SimpleDateFormat tf = new java.text.SimpleDateFormat("hh:mm a");

        for (int i = 1; i <= 3; i++) {
            if (i > 1) sb.append(",");
            sb.append("{")
              .append("\"shiftId\":").append(i).append(",")
              .append("\"shiftName\":\"").append(SHIFT_NAMES[i - 1]).append("\",");

            StringBuilder staffArr = new StringBuilder("[");
            boolean firstStaff = true;

            String sql =
                "SELECT sb.user_id, " +
                "CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS staff_name, " +
                "al.punch_in, al.punch_out, " +
                "CASE WHEN al.punch_out IS NOT NULL THEN 'CHECKED_OUT' " +
                "     WHEN al.punch_in  IS NOT NULL THEN 'ACTIVE' " +
                "     ELSE 'NOT_PUNCHED' END AS punch_state " +
                "FROM shift_bookings sb " +
                "JOIN users u ON u.id = sb.user_id " +
                "LEFT JOIN attendance_logs al " +
                "       ON al.user_id = sb.user_id AND al.log_date = CURDATE() " +
                "WHERE sb.shift_id = ? AND sb.work_date = CURDATE() " +
                "UNION " +
                "SELECT al2.user_id, " +
                "CONCAT(u2.first_name,' ',COALESCE(u2.last_name,'')) AS staff_name, " +
                "al2.punch_in, al2.punch_out, " +
                "CASE WHEN al2.punch_out IS NOT NULL THEN 'CHECKED_OUT' " +
                "     WHEN al2.punch_in  IS NOT NULL THEN 'ACTIVE' " +
                "     ELSE 'NOT_PUNCHED' END AS punch_state " +
                "FROM attendance_logs al2 " +
                "JOIN users u2 ON u2.id = al2.user_id " +
                "LEFT JOIN shift_bookings sb2 " +
                "       ON sb2.user_id = al2.user_id AND sb2.work_date = CURDATE() " +
                "WHERE al2.log_date = CURDATE() " +
                "  AND sb2.user_id IS NULL " +
                "  AND u2.role IN ('staff','admin','viewer') " +
                "  AND CASE " +
                "         WHEN ? = 1 THEN HOUR(al2.punch_in) >= 6  AND HOUR(al2.punch_in) < 14 " +
                "         WHEN ? = 2 THEN HOUR(al2.punch_in) >= 14 AND HOUR(al2.punch_in) < 22 " +
                "         WHEN ? = 3 THEN (HOUR(al2.punch_in) >= 22 OR HOUR(al2.punch_in) < 6) " +
                "       END";

            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                ps.setInt(1, i); ps.setInt(2, i); ps.setInt(3, i); ps.setInt(4, i);
                ResultSet rs = ps.executeQuery();
                int shiftStartH = SHIFT_START_H[i - 1];

                while (rs.next()) {
                    if (!firstStaff) staffArr.append(",");
                    firstStaff = false;

                    java.sql.Timestamp pIn  = rs.getTimestamp("punch_in");
                    java.sql.Timestamp pOut = rs.getTimestamp("punch_out");
                    String punchState = rs.getString("punch_state");

                    boolean isLate = false;
                    String  lateBy = "";
                    if (pIn != null) {
                        java.time.LocalDateTime shiftStart =
                            java.time.LocalDate.now().atTime(shiftStartH, 0);
                        java.time.LocalDateTime bufferEnd = shiftStart.plusMinutes(10);
                        java.time.LocalDateTime actualIn  = pIn.toLocalDateTime();
                        if (actualIn.isAfter(bufferEnd)) {
                            isLate = true;
                            long lateMin = ChronoUnit.MINUTES.between(bufferEnd, actualIn);
                            lateBy = lateMin + " min late";
                        }
                    }

                    staffArr.append("{")
                      .append("\"staffName\":\"").append(esc(rs.getString("staff_name"))).append("\",")
                      .append("\"punchState\":\"").append(punchState).append("\",")
                      .append("\"isLate\":").append(isLate).append(",")
                      .append("\"lateBy\":\"").append(lateBy).append("\",")
                      .append("\"punchIn\":").append(pIn  != null ? "\"" + tf.format(pIn)  + "\"" : "null").append(",")
                      .append("\"punchOut\":").append(pOut != null ? "\"" + tf.format(pOut) + "\"" : "null")
                      .append("}");
                }
            }

            staffArr.append("]");
            sb.append("\"staff\":").append(staffArr).append("}");
        }

        sb.append("]}");
        out.print(sb);
    }

    // ── Helpers ───────────────────────────────────────────────────────────────
    private void upsertShiftBooking(Connection conn, int userId,
                                    int shiftId, LocalDate date) throws Exception {
        try (PreparedStatement del = conn.prepareStatement(
                "DELETE FROM shift_bookings WHERE user_id=? AND work_date=?")) {
            del.setInt(1, userId);
            del.setDate(2, Date.valueOf(date));
            del.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO shift_bookings (user_id, shift_id, work_date) VALUES (?,?,?)")) {
            ps.setInt(1, userId);
            ps.setInt(2, shiftId);
            ps.setDate(3, Date.valueOf(date));
            ps.executeUpdate();
        }
    }

    private boolean hasCheckedInToday(Connection conn, int userId, LocalDate today) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT log_id FROM attendance_logs WHERE user_id=? AND log_date=?")) {
            ps.setInt(1, userId);
            ps.setDate(2, Date.valueOf(today));
            return ps.executeQuery().next();
        }
    }

    private int inferShiftFromPunchIn(Connection conn, int userId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COALESCE(shift_id,0) AS sid, punch_in " +
                "FROM attendance_logs WHERE user_id=? AND log_date=CURDATE() LIMIT 1")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                int sid = rs.getInt("sid");
                if (sid >= 1 && sid <= 3) return sid;
                java.sql.Timestamp pIn = rs.getTimestamp("punch_in");
                if (pIn != null) {
                    int h = pIn.toLocalDateTime().getHour();
                    if (h >= 6  && h < 14) return 1;
                    if (h >= 14 && h < 22) return 2;
                    return 3;
                }
            }
        }
        return -1;
    }

    private void patchAttendanceShiftId(Connection conn, int userId, int shiftId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE attendance_logs SET shift_id=? " +
                "WHERE user_id=? AND log_date=CURDATE() AND shift_id IS NULL")) {
            ps.setInt(1, shiftId);
            ps.setInt(2, userId);
            ps.executeUpdate();
        }
    }

    private int parseShiftId(HttpServletRequest req, PrintWriter out) throws IOException {
        try {
            int sid = Integer.parseInt(req.getParameter("shiftId"));
            if (sid < 1 || sid > 3) {
                out.print("{\"success\":false,\"message\":\"Shift ID must be 1, 2, or 3\"}");
                return -1;
            }
            return sid;
        } catch (Exception e) {
            out.print("{\"success\":false,\"message\":\"Invalid shift ID\"}");
            return -1;
        }
    }

    private String buildAllShiftsJson() {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 1; i <= 3; i++) {
            if (i > 1) sb.append(",");
            sb.append("{\"shiftId\":").append(i)
              .append(",\"shiftName\":\"").append(SHIFT_NAMES[i - 1]).append("\"}");
        }
        sb.append("]");
        return sb.toString();
    }

    private String esc(String s) {
        return s == null ? "" : s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}