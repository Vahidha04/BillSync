package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import jakarta.servlet.http.*;
import java.io.*;
import java.sql.*;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

public class AdminStaffAttendanceServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse res)
            throws IOException {
        res.setContentType("application/json");
        PrintWriter out = res.getWriter();

        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Session expired\"}");
            return;
        }

        String range = req.getParameter("range");
        if (range == null) range = "daily";

        try (Connection conn = DBConnection.getConnection()) {

            StringBuilder sb = new StringBuilder("{\"success\":true,\"range\":\"")
                    .append(range).append("\",\"staff\":[");
            boolean first = true;

            if ("monthly".equals(range)) {

                String sql =
                    "SELECT u.id, " +
                    "CONCAT(u.first_name,' ',COALESCE(u.last_name,'')) AS name, u.role, " +
                    "COUNT(al.log_id)                                  AS total_days, " +
                    "COALESCE(SUM(al.net_work_min),0)                  AS total_work_min, " +
                    "COALESCE(SUM(al.total_break_min),0)               AS total_break_min, " +
                    "COALESCE(AVG(al.net_work_min),0)                  AS avg_work_min, " +
                    "SUM(CASE WHEN al.status IN ('PRESENT','LATE_PRESENT')            THEN 1 ELSE 0 END) AS present_days, " +
                    "SUM(CASE WHEN al.status IN ('ABSENT','LATE_ABSENT')              THEN 1 ELSE 0 END) AS absent_days, " +
                    "SUM(CASE WHEN al.status IN ('HALF_DAY','LATE_HALF_DAY')          THEN 1 ELSE 0 END) AS half_days, " +
                    "SUM(CASE WHEN al.status IN ('LATE_PRESENT','LATE_HALF_DAY','LATE_ABSENT') THEN 1 ELSE 0 END) AS late_days, " +
                    // Virtual absent: days in last 30 with no log at all
                    "(SELECT COUNT(*) FROM (" +
                    "  SELECT CURDATE() - INTERVAL seq DAY AS d FROM (" +
                    "    SELECT 0 seq UNION SELECT 1  UNION SELECT 2  UNION SELECT 3  UNION SELECT 4  " +
                    "    UNION SELECT 5  UNION SELECT 6  UNION SELECT 7  UNION SELECT 8  UNION SELECT 9  " +
                    "    UNION SELECT 10 UNION SELECT 11 UNION SELECT 12 UNION SELECT 13 UNION SELECT 14 " +
                    "    UNION SELECT 15 UNION SELECT 16 UNION SELECT 17 UNION SELECT 18 UNION SELECT 19 " +
                    "    UNION SELECT 20 UNION SELECT 21 UNION SELECT 22 UNION SELECT 23 UNION SELECT 24 " +
                    "    UNION SELECT 25 UNION SELECT 26 UNION SELECT 27 UNION SELECT 28 UNION SELECT 29" +
                    "  ) days" +
                    ") all_days " +
                    "LEFT JOIN attendance_logs al2 ON al2.user_id = u.id AND al2.log_date = all_days.d " +
                    "WHERE al2.log_id IS NULL) AS virtual_absent_days " +
                    "FROM users u " +
                    "LEFT JOIN attendance_logs al " +
                    "       ON al.user_id = u.id " +
                    "      AND al.log_date >= CURDATE() - INTERVAL 29 DAY " +
                    "WHERE u.role IN ('staff','admin','viewer') " +
                    "GROUP BY u.id, u.first_name, u.last_name, u.role " +
                    "ORDER BY u.first_name";

                try (PreparedStatement ps = conn.prepareStatement(sql);
                     ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        if (!first) sb.append(",");
                        first = false;

                        long   tw           = rs.getLong("total_work_min");
                        long   tb           = rs.getLong("total_break_min");
                        double avg          = rs.getDouble("avg_work_min");
                        int    absentDb     = rs.getInt("absent_days");
                        int    virtualAbsent = rs.getInt("virtual_absent_days");
                        int    totalAbsent  = absentDb + virtualAbsent;

                        sb.append("{")
                          .append("\"id\":").append(rs.getInt("id")).append(",")
                          .append("\"name\":\"").append(esc(rs.getString("name"))).append("\",")
                          .append("\"role\":\"").append(esc(rs.getString("role"))).append("\",")
                          .append("\"totalDays\":").append(rs.getInt("total_days")).append(",")
                          .append("\"presentDays\":").append(rs.getInt("present_days")).append(",")
                          .append("\"absentDays\":").append(totalAbsent).append(",")
                          .append("\"halfDays\":").append(rs.getInt("half_days")).append(",")
                          .append("\"lateDays\":").append(rs.getInt("late_days")).append(",")
                          .append("\"totalWorkMin\":").append(tw).append(",")
                          .append("\"totalBreakMin\":").append(tb).append(",")
                          .append("\"avgWorkMin\":").append(Math.round(avg)).append(",")
                          .append("\"totalWorkFmt\":\"").append(fmtMin(tw)).append("\",")
                          .append("\"avgWorkFmt\":\"").append(fmtMin(Math.round(avg))).append("\"")
                          .append("}");
                    }
                }

            } else {

                // ── DAILY / WEEKLY ──────────────────────────────────────────────
                String attSql = "weekly".equals(range)
                    ? "SELECT log_id, log_date, punch_in, punch_out, " +
                      "total_break_min, net_work_min, status AS day_status " +
                      "FROM attendance_logs WHERE user_id=? " +
                      "AND log_date >= CURDATE() - INTERVAL 6 DAY ORDER BY log_date DESC"
                    : "SELECT log_id, log_date, punch_in, punch_out, " +
                      "total_break_min, net_work_min, status AS day_status " +
                      "FROM attendance_logs WHERE user_id=? AND log_date = CURDATE()";

                try (PreparedStatement userPs = conn.prepareStatement(
                        "SELECT id, CONCAT(first_name,' ',COALESCE(last_name,'')) AS name, role " +
                        "FROM users WHERE role IN ('staff','admin','viewer') ORDER BY first_name");
                     ResultSet userRs = userPs.executeQuery()) {

                    while (userRs.next()) {
                        int    uid  = userRs.getInt("id");
                        String name = userRs.getString("name");
                        String role = userRs.getString("role");

                        // Collect dates that have logs (used for weekly gap-fill)
                        java.util.Set<String> foundDates = new java.util.HashSet<>();

                        try (PreparedStatement attPs = conn.prepareStatement(attSql)) {
                            attPs.setInt(1, uid);
                            try (ResultSet attRs = attPs.executeQuery()) {

                                boolean hasAny = false;

                                while (attRs.next()) {
                                    hasAny = true;

                                    int     logId     = attRs.getInt("log_id");
                                    boolean logIdNull = attRs.wasNull();

                                    Timestamp     pIn     = attRs.getTimestamp("punch_in");
                                    Timestamp     pOut    = attRs.getTimestamp("punch_out");
                                    java.sql.Date logDate = attRs.getDate("log_date");

                                    String dateStr = logDate != null ? logDate.toString() : null;
                                    if (dateStr != null) foundDates.add(dateStr);

                                    String pInStr  = pIn  != null
                                        ? pIn.toLocalDateTime().toLocalTime()
                                             .truncatedTo(ChronoUnit.SECONDS).toString() : null;
                                    String pOutStr = pOut != null
                                        ? pOut.toLocalDateTime().toLocalTime()
                                               .truncatedTo(ChronoUnit.SECONDS).toString() : null;

                                    int    breakMin  = attRs.getInt("total_break_min");
                                    long   netMin    = attRs.getLong("net_work_min");
                                    String dayStatus = attRs.getString("day_status");
                                    if (dayStatus == null) dayStatus = "ABSENT";

                                    String state = "NOT_IN";

                                    if (pIn != null && pOut == null && !logIdNull && logId > 0) {
                                        // Still checked in — compute live values
                                        int  liveBreak = getLiveBreakMin(conn, logId);
                                        long totalMin  = ChronoUnit.MINUTES.between(
                                            pIn.toLocalDateTime(),
                                            java.time.LocalDateTime.now());
                                        netMin   = Math.max(0, totalMin - liveBreak);
                                        breakMin = liveBreak;
                                        state    = isOnBreak(conn, logId) ? "ON_BREAK" : "WORKING";

                                        int liveShiftId = 0;
                                        try (PreparedStatement shPs = conn.prepareStatement(
                                                "SELECT COALESCE(shift_id,0) FROM attendance_logs WHERE log_id=?")) {
                                            shPs.setInt(1, logId);
                                            ResultSet shRs = shPs.executeQuery();
                                            if (shRs.next()) liveShiftId = shRs.getInt(1);
                                        }

                                        java.time.LocalTime shiftStart =
                                            liveShiftId == 1 ? java.time.LocalTime.of(6,  0) :
                                            liveShiftId == 2 ? java.time.LocalTime.of(14, 0) :
                                            liveShiftId == 3 ? java.time.LocalTime.of(22, 0) : null;

                                        boolean isLate = shiftStart != null
                                            && pIn.toLocalDateTime().toLocalTime()
                                                  .isAfter(shiftStart.plusMinutes(10));

                                        String workPart = netMin >= 450 ? "PRESENT"
                                                        : netMin >= 240 ? "HALF_DAY"
                                                        : "ABSENT";
                                        dayStatus = isLate ? "LATE_" + workPart : workPart;

                                    } else if (pOut != null) {
                                        state = "PUNCHED_OUT";
                                    }

                                    if (!first) sb.append(",");
                                    first = false;

                                    sb.append("{")
                                      .append("\"id\":").append(uid).append(",")
                                      .append("\"name\":\"").append(esc(name)).append("\",")
                                      .append("\"role\":\"").append(esc(role)).append("\",")
                                      .append("\"date\":").append(dateStr != null ? "\""+dateStr+"\"" : "null").append(",")
                                      .append("\"punchIn\":").append(pInStr  != null ? "\""+pInStr+"\""  : "null").append(",")
                                      .append("\"punchOut\":").append(pOutStr != null ? "\""+pOutStr+"\"" : "null").append(",")
                                      .append("\"breakMin\":").append(breakMin).append(",")
                                      .append("\"netMin\":").append(netMin).append(",")
                                      .append("\"workFmt\":\"").append(fmtMin(netMin)).append("\",")
                                      .append("\"dayStatus\":\"").append(dayStatus).append("\",")
                                      .append("\"state\":\"").append(state).append("\"")
                                      .append("}");
                                }

                                // ── DAILY: show ABSENT if no record today ──────────
                                if (!hasAny && "daily".equals(range)) {
                                    if (!first) sb.append(",");
                                    first = false;
                                    sb.append("{")
                                      .append("\"id\":").append(uid).append(",")
                                      .append("\"name\":\"").append(esc(name)).append("\",")
                                      .append("\"role\":\"").append(esc(role)).append("\",")
                                      .append("\"date\":\"").append(LocalDate.now()).append("\",")
                                      .append("\"punchIn\":null,\"punchOut\":null,")
                                      .append("\"breakMin\":0,\"netMin\":0,")
                                      .append("\"workFmt\":\"0h 0m\",")
                                      .append("\"dayStatus\":\"ABSENT\",")
                                      .append("\"state\":\"NOT_IN\"")
                                      .append("}");
                                }

                                // ── WEEKLY: fill missing days as ABSENT ───────────
                                if ("weekly".equals(range)) {
                                    for (int d = 0; d <= 6; d++) {
                                        LocalDate day = LocalDate.now().minusDays(d);
                                        if (!foundDates.contains(day.toString())) {
                                            if (!first) sb.append(",");
                                            first = false;
                                            sb.append("{")
                                              .append("\"id\":").append(uid).append(",")
                                              .append("\"name\":\"").append(esc(name)).append("\",")
                                              .append("\"role\":\"").append(esc(role)).append("\",")
                                              .append("\"date\":\"").append(day).append("\",")
                                              .append("\"punchIn\":null,\"punchOut\":null,")
                                              .append("\"breakMin\":0,\"netMin\":0,")
                                              .append("\"workFmt\":\"0h 0m\",")
                                              .append("\"dayStatus\":\"ABSENT\",")
                                              .append("\"state\":\"NOT_IN\"")
                                              .append("}");
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            sb.append("]}");
            out.print(sb);

        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"success\":false,\"message\":\"" + esc(e.getMessage()) + "\"}");
        }
    }

    // ── helpers ───────────────────────────────────────────────────────────

    private int getLiveBreakMin(Connection conn, int logId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COALESCE(SUM(TIMESTAMPDIFF(MINUTE,break_start," +
                "COALESCE(break_end,NOW()))),0) FROM staff_break_logs WHERE log_id=?")) {
            ps.setInt(1, logId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        }
    }

    private boolean isOnBreak(Connection conn, int logId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT break_id FROM staff_break_logs " +
                "WHERE log_id=? AND break_end IS NULL LIMIT 1")) {
            ps.setInt(1, logId);
            return ps.executeQuery().next();
        }
    }

    private String fmtMin(long min) {
        return (min / 60) + "h " + (min % 60) + "m";
    }

    private String esc(String s) {
        return s == null ? "" : s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}