package com.sibs.dao;
 
import java.sql.*;
import java.util.*;
 

public class AdminNotificationDAO {
 
    // ── Notification type constants ────────────────────────────────────
    public static final String TYPE_LOW_STOCK      = "LOW_STOCK";
    public static final String TYPE_HELPDESK_TICKET= "HELPDESK_TICKET";
    public static final String TYPE_LEAVE_REQUEST  = "LEAVE_REQUEST";
    public static final String TYPE_LEAVE_REVIEWED = "LEAVE_REVIEWED";   // to staff
    public static final String TYPE_SHIFT_BOOKED   = "SHIFT_BOOKED";
    public static final String TYPE_CHECK_IN        = "CHECK_IN";
    public static final String TYPE_CHECK_OUT       = "CHECK_OUT";
    public static final String TYPE_AUTO_CHECKOUT   = "AUTO_CHECKOUT";
    public static final String TYPE_BREAK_IN        = "BREAK_IN";
    public static final String TYPE_BREAK_OUT       = "BREAK_OUT";
 
    // ══════════════════════════════════════════════════════════════════
    // PUSH  — insert one notification into admin_notifications
    // ══════════════════════════════════════════════════════════════════
 
    
    public static void push(String type, String title, String body,
                            int staffId, String staffName) {
        String sql =
            "INSERT INTO admin_notifications " +
            "(notif_type, title, body, staff_id, staff_name) " +
            "VALUES (?, ?, ?, ?, ?)";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, type);
            ps.setString(2, title);
            ps.setString(3, body);
            if (staffId > 0) ps.setInt(4, staffId);   else ps.setNull(4, Types.INTEGER);
            ps.setString(5, staffName);
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] push failed: " + e.getMessage());
        }
    }
 
    /** Convenience overload — no staff context (e.g. low-stock alert). */
    public static void push(String type, String title, String body) {
        push(type, title, body, 0, null);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // DOMAIN-SPECIFIC HELPERS
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Low-stock alert.
     * @param productName  Name of the product.
     * @param qty          Current stock quantity.
     */
 // AdminNotificationDAO.java — replace your existing pushLowStock()

    public static void pushLowStock(String productName, int qty) {
        // One alert per product per day only
        String checkSql =
            "SELECT COUNT(*) FROM admin_notifications " +
            "WHERE notif_type = 'LOW_STOCK' " +
            "  AND title = ? " +
            "  AND DATE(created_at) = CURDATE()";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(checkSql)) {
            ps.setString(1, "⚠️ Low Stock: " + productName);
            ResultSet rs = ps.executeQuery();
            if (rs.next() && rs.getInt(1) > 0) {
                return; // already sent today — skip
            }
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] pushLowStock check: " + e.getMessage());
        }

        push(TYPE_LOW_STOCK,
             "⚠️ Low Stock: " + productName,
             "Only " + qty + " unit(s) remaining — please restock.");
    }
 
    /**
     * Helpdesk ticket raised (staff or customer side).
     * @param ticketId     Helpdesk ticket id.
     * @param raiserName   Name of the person who raised the ticket.
     * @param reason       Short reason / category.
     * @param source       "STAFF" or "CUSTOMER".
     */
    public static void pushHelpdeskTicket(int ticketId, String raiserName,
                                          String reason, String source) {
        String icon = "CUSTOMER".equalsIgnoreCase(source) ? "🛒" : "🚚";
        push(TYPE_HELPDESK_TICKET,
             icon + " Helpdesk ticket #" + ticketId + " from " + raiserName,
             reason,
             0, raiserName);
    }
 
    /**
     * Leave request submitted by a staff member.
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param leaveType  e.g. SICK, CASUAL, etc.
     * @param fromDate   Leave start date string.
     * @param toDate     Leave end date string.
     * @param days       Number of days.
     */
    public static void pushLeaveRequest(int staffId, String staffName,
                                        String leaveType, String fromDate,
                                        String toDate, int days) {
        push(TYPE_LEAVE_REQUEST,
             "🗓️ Leave request from " + staffName,
             leaveType + " · " + fromDate + " – " + toDate + " (" + days + " day" + (days > 1 ? "s" : "") + ")",
             staffId, staffName);
    }
 
    /**
     * Shift booked by a staff member (admin side notification).
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param shiftName  Human-readable shift label.
     * @param date       Date string (yyyy-MM-dd or formatted).
     */
    public static void pushShiftBooked(int staffId, String staffName,
                                       String shiftName, String date) {
        push(TYPE_SHIFT_BOOKED,
             "📅 Shift booked by " + staffName,
             shiftName + " on " + date,
             staffId, staffName);
    }
 
    /**
     * Staff checked in.
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param timeStr    Formatted time string (e.g. "06:02 AM").
     * @param isLate     Whether the check-in was after the grace buffer.
     * @param status     Day status string (e.g. PRESENT, LATE_PRESENT).
     */
    public static void pushCheckIn(int staffId, String staffName,
                                   String timeStr, boolean isLate, String status) {
        String lateTag = isLate ? " (late)" : "";
        push(TYPE_CHECK_IN,
             "☀️ " + staffName + " checked in at " + timeStr + lateTag,
             "Status: " + status,
             staffId, staffName);
    }
 
    /**
     * Staff checked out (manual).
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param timeStr    Formatted time string.
     * @param netStr     Net working hours string (e.g. "7h 45m").
     * @param status     Final day status.
     */
    public static void pushCheckOut(int staffId, String staffName,
                                    String timeStr, String netStr, String status) {
        push(TYPE_CHECK_OUT,
             "🌙 " + staffName + " checked out at " + timeStr,
             "Net work: " + netStr + " · Status: " + status,
             staffId, staffName);
    }
 
    /**
     * Staff was auto-checked out at shift end.
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param timeStr    Formatted time of auto-checkout.
     * @param netStr     Net working hours string.
     * @param shiftLabel Human-readable shift name.
     * @param status     Final day status.
     */
    public static void pushAutoCheckout(int staffId, String staffName,
                                        String timeStr, String netStr,
                                        String shiftLabel, String status) {
        push(TYPE_AUTO_CHECKOUT,
             "⏻ Auto-checkout: " + staffName + " at " + timeStr,
             shiftLabel + " ended · Net work: " + netStr + " · Status: " + status,
             staffId, staffName);
    }
 
    /**
     * Staff started a break.
     * @param staffId       Staff user id.
     * @param staffName     Staff display name.
     * @param timeStr       Formatted time.
     * @param breakCount    Which break number (1 or 2).
     * @param remaining     Breaks remaining after this one.
     */
    public static void pushBreakIn(int staffId, String staffName,
                                   String timeStr, int breakCount, int remaining) {
        push(TYPE_BREAK_IN,
             "⏸ " + staffName + " started break #" + breakCount + " at " + timeStr,
             remaining + " break" + (remaining != 1 ? "s" : "") + " remaining",
             staffId, staffName);
    }
 
    /**
     * Staff ended a break.
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param timeStr    Formatted time.
     * @param durationMin Break duration in minutes (0 if unknown).
     */
    public static void pushBreakOut(int staffId, String staffName,
                                    String timeStr, int durationMin) {
        String detail = durationMin > 0 ? "Duration: " + durationMin + " min" : null;
        push(TYPE_BREAK_OUT,
             "▶ " + staffName + " resumed work at " + timeStr,
             detail,
             staffId, staffName);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // READ / MARK-READ
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Fetch the most recent {@code limit} admin notifications (newest first).
     */
    public static List<Map<String, Object>> getRecent(int limit) {
        List<Map<String, Object>> list = new ArrayList<>();
        String sql =
            "SELECT notif_id, notif_type, title, body, staff_id, staff_name, " +
            "       is_read, created_at " +
            "FROM admin_notifications " +
            "ORDER BY created_at DESC " +
            "LIMIT ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, limit);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                Map<String, Object> row = new LinkedHashMap<>();
                row.put("notif_id",    rs.getInt("notif_id"));
                row.put("notif_type",  rs.getString("notif_type"));
                row.put("title",       rs.getString("title"));
                row.put("body",        rs.getString("body"));
                row.put("staff_id",    rs.getObject("staff_id"));   // nullable
                row.put("staff_name",  rs.getString("staff_name"));
                row.put("is_read",     rs.getInt("is_read"));
                row.put("created_at",  rs.getTimestamp("created_at"));
                list.add(row);
            }
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] getRecent: " + e.getMessage());
        }
        return list;
    }
 
    /**
     * Count unread admin notifications.
     */
    public static int countUnread() {
        String sql = "SELECT COUNT(*) FROM admin_notifications WHERE is_read = 0";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getInt(1);
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] countUnread: " + e.getMessage());
        }
        return 0;
    }
 
    /**
     * Mark a single notification as read (only if it belongs to admin context).
     */
    public static void markRead(int notifId) {
        String sql = "UPDATE admin_notifications SET is_read = 1 WHERE notif_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, notifId);
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] markRead: " + e.getMessage());
        }
    }
 
    /**
     * Mark ALL admin notifications as read.
     */
    public static void markAllRead() {
        String sql = "UPDATE admin_notifications SET is_read = 1 WHERE is_read = 0";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[AdminNotificationDAO] markAllRead: " + e.getMessage());
        }
    }
}
 