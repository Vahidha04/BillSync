package com.sibs.dao;
 
import java.sql.*;
 

public class StaffNotificationDAO {
 
    // ── Type constants ── keep in sync with JS NOTIF_ICON map ──────────
    public static final String TYPE_SHIFT_BOOKED   = "SHIFT_BOOKED";
    public static final String TYPE_CHECK_IN        = "CHECK_IN";
    public static final String TYPE_CHECK_OUT       = "CHECK_OUT";
    public static final String TYPE_AUTO_CHECKOUT   = "AUTO_CHECKOUT";
    public static final String TYPE_BREAK_IN        = "BREAK_IN";
    public static final String TYPE_BREAK_OUT       = "BREAK_OUT";
    public static final String TYPE_LEAVE_REVIEWED  = "LEAVE_REVIEWED"; // approve/reject feedback
 
    public static void push(Integer staffId, String type, String title, String meta) {
        String sql =
            "INSERT INTO staff_notifications (staff_id, notif_type, title, meta) " +
            "VALUES (?, ?, ?, ?)";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            if (staffId != null && staffId > 0) ps.setInt(1, staffId);
            else                                ps.setNull(1, Types.INTEGER);
            ps.setString(2, type);
            ps.setString(3, title);
            ps.setString(4, meta);
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[StaffNotificationDAO] push failed: " + e.getMessage());
        }
    }
 
    // ── Domain helpers ──────────────────────────────────────────────────
 
    public static void pushShiftBooked(int staffId, String shiftName, String date) {
        push(staffId, TYPE_SHIFT_BOOKED,
             "📅 Shift confirmed: " + shiftName,
             date);
    }
 
    public static void pushCheckIn(int staffId, String timeStr, boolean isLate) {
        String lateTag = isLate ? " (late)" : "";
        push(staffId, TYPE_CHECK_IN,
             "☀️ You checked in at " + timeStr + lateTag,
             null);
    }
 
    public static void pushCheckOut(int staffId, String timeStr, String netStr) {
        push(staffId, TYPE_CHECK_OUT,
             "🌙 You checked out at " + timeStr,
             "Net work: " + netStr);
    }
 
    public static void pushAutoCheckout(int staffId, String timeStr,
                                        String shiftLabel, String netStr) {
        push(staffId, TYPE_AUTO_CHECKOUT,
             "⏻ Auto-checked out at " + timeStr,
             shiftLabel + " ended · " + netStr + " worked");
    }
 
    public static void pushBreakIn(int staffId, String timeStr, int remaining) {
        push(staffId, TYPE_BREAK_IN,
             "⏸ Break started at " + timeStr,
             remaining + " break" + (remaining != 1 ? "s" : "") + " remaining today");
    }
 
    public static void pushBreakOut(int staffId, String timeStr, int durationMin) {
        String detail = durationMin > 0 ? "Break lasted " + durationMin + " min" : null;
        push(staffId, TYPE_BREAK_OUT,
             "▶ Back to work at " + timeStr,
             detail);
    }
 
  
    public static void pushLeaveReviewed(int staffId, boolean approved,
                                         String leaveType, String fromDate,
                                         String toDate, String rejectionReason) {
        String title = approved
                ? "✅ Leave approved: " + leaveType
                : "❌ Leave rejected: " + leaveType;
        String meta = fromDate + " – " + toDate;
        if (!approved && rejectionReason != null && !rejectionReason.trim().isEmpty()) {
            meta += " · " + rejectionReason;
        }
        push(staffId, TYPE_LEAVE_REVIEWED, title, meta);
    }
}
 