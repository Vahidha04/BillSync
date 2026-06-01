package com.sibs.dao;
 
import java.sql.*;
 
/**
 * StaffNotificationHelper
 * -----------------------
 * Central helper used by servlets to push notifications to BOTH:
 *   • the staff member (staff_notifications table)
 *   • the admin panel  (admin_notifications table)
 *
 * All existing callers in AttendanceServlet continue to work because
 * the  pushBoth()  signature is unchanged.
 * New domain methods added at the bottom for Shift, Leave, Helpdesk, Low-stock.
 */
public class StaffNotificationHelper {
 
    // ══════════════════════════════════════════════════════════════════
    // EXISTING API  (called by AttendanceServlet — keep signature intact)
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Push a notification to both the staff member and the admin panel.
     *
     * @param staffId    Target staff user id.
     * @param staffName  Display name of the staff member.
     * @param type       Notification type constant (e.g. "CHECK_IN").
     * @param staffTitle Title shown in the staff notification bell.
     * @param adminTitle Title shown in the admin notification bell.
     * @param meta       Short detail line for the staff bell (may be null).
     * @param adminBody  Longer detail line for the admin bell (may be null).
     */
    public static void pushBoth(int staffId, String staffName,
                                String type,
                                String staffTitle, String adminTitle,
                                String meta,       String adminBody) {
        // 1. Staff bell
        StaffNotificationDAO.push(staffId, type, staffTitle, meta);
 
        // 2. Admin bell
        AdminNotificationDAO.push(type, adminTitle, adminBody, staffId, staffName);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // LOW-LEVEL SINGLE-TARGET PUSH  (called by ShiftBookingServlet)
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Push a notification to the staff member's bell only.
     *
     * @param staffId  Target staff user id.
     * @param type     Notification type constant (e.g. "SHIFT_BOOKED").
     * @param title    Title shown in the staff notification bell.
     * @param body     Body / detail line (may be null).
     */
    public static void pushStaff(int staffId, String type, String title, String body) {
        StaffNotificationDAO.push(staffId, type, title, body);
    }
 
    /**
     * Push a notification to the admin bell only.
     *
     * @param type       Notification type constant (e.g. "SHIFT_BOOKED").
     * @param title      Title shown in the admin notification bell.
     * @param body       Body / detail line shown in the admin bell (may be null).
     * @param staffId    The staff user id that triggered the event (for linking).
     * @param staffName  Display name of the staff member (shown in admin bell).
     */
    public static void pushAdmin(String type, String title, String body,
                                 int staffId, String staffName) {
        AdminNotificationDAO.push(type, title, body, staffId, staffName);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // DATABASE HELPERS
    // ══════════════════════════════════════════════════════════════════
 
    public static String getStaffName(int userId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT CONCAT(first_name,' ',COALESCE(last_name,'')) FROM users WHERE id=?")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getString(1).trim();
        } catch (Exception e) {
            System.err.println("[StaffNotificationHelper] getStaffName: " + e.getMessage());
        }
        return "Staff";
    }
 
    public static String getStaffEmail(int userId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT email FROM users WHERE id=?")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getString(1);
        } catch (Exception e) {
            System.err.println("[StaffNotificationHelper] getStaffEmail: " + e.getMessage());
        }
        return null;
    }
 
    // ══════════════════════════════════════════════════════════════════
    // SHIFT BOOKING  — called by ShiftBookingServlet
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Push shift-booked notifications to both staff and admin.
     *
     * @param staffId    Staff user id.
     * @param staffName  Staff display name.
     * @param shiftName  Human-readable shift label (e.g. "Morning (6 AM – 2 PM)").
     * @param date       Date string shown in notification.
     */
    public static void pushShiftBooked(int staffId, String staffName,
                                       String shiftName, String date) {
        // Staff bell
        StaffNotificationDAO.pushShiftBooked(staffId, shiftName, date);
 
        // Admin bell
        AdminNotificationDAO.pushShiftBooked(staffId, staffName, shiftName, date);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // LEAVE REQUEST  — called by LeaveServlet (apply)
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Admin-only push when a new leave request is submitted.
     * The staff member does not need a notification for their own submission.
     */
    public static void pushLeaveRequestToAdmin(int staffId, String staffName,
                                               String leaveType, String fromDate,
                                               String toDate, int days) {
        AdminNotificationDAO.pushLeaveRequest(staffId, staffName,
                                              leaveType, fromDate, toDate, days);
    }
 
    /**
     * Push leave review result to the staff member only.
     * Called by LeaveServlet (approve / reject).
     */
    public static void pushLeaveReviewedToStaff(int staffId, boolean approved,
                                                String leaveType, String fromDate,
                                                String toDate, String rejectionReason) {
        StaffNotificationDAO.pushLeaveReviewed(staffId, approved,
                                               leaveType, fromDate, toDate, rejectionReason);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // HELPDESK TICKET  — called by HelpdeskActionServlet
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Admin-only notification when a helpdesk ticket is raised.
     *
     * @param ticketId    Ticket primary key.
     * @param raiserName  Name of the person who opened the ticket.
     * @param reason      Short reason / category text.
     * @param source      "STAFF" or "CUSTOMER".
     */
    public static void pushHelpdeskTicketToAdmin(int ticketId, String raiserName,
                                                 String reason, String source) {
        AdminNotificationDAO.pushHelpdeskTicket(ticketId, raiserName, reason, source);
    }
 
    // ══════════════════════════════════════════════════════════════════
    // LOW STOCK  — called by ProductServlet / AddProductServlet / stock update
    // ══════════════════════════════════════════════════════════════════
 
    /**
     * Admin-only notification when a product's stock falls at or below threshold.
     *
     * @param productName  Name of the product.
     * @param qty          Current stock level.
     */
    public static void pushLowStockToAdmin(String productName, int qty) {
        AdminNotificationDAO.pushLowStock(productName, qty);
    }
}