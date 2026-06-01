
package com.sibs.dao;
 
import com.sibs.dao.DBConnection;
import java.sql.*;
 
/**
 * ItemCancelNotificationHelper
 *
 * Inserts a notification row into delivery_assignments whenever a customer
 * requests cancellation of one or more items BEFORE the order is delivered.
 *
 * The delivery_staff assigned to the bill (if any) will see a status of
 * ITEM_CANCEL_REQUESTED in their delivery app / dashboard so they know NOT
 * to hand over the flagged item(s).
 *
 * If no delivery assignment exists yet (order not yet dispatched) we still
 * insert a pending-notification row so the staff portal shows it.
 */
public class ItemCancelNotificationHelper {
 
    /**
     * Notify assigned delivery staff (if any) about an item cancellation request.
     *
     * @param billId      The bill / order ID
     * @param billItemIds Comma-separated item IDs being cancelled (for the note)
     * @param productInfo Human-readable product names / summary for the note
     * @param requestIds  The newly created order_item_request IDs (for linking)
     */
    public static void notifyDeliveryStaff(int billId,
                                           String productInfo,
                                           String requestIds) {
        try (Connection conn = DBConnection.getConnection()) {
            notifyDeliveryStaff(conn, billId, productInfo, requestIds);
        } catch (Exception e) {
            // Non-fatal — log but don't blow up the customer-facing flow
            System.err.println("[ItemCancelNotify] Failed for bill #" + billId + ": " + e.getMessage());
            e.printStackTrace();
        }
    }
 
    /**
     * Overload that reuses an existing connection (for use inside a transaction).
     */
    public static void notifyDeliveryStaff(Connection conn,
                                            int billId,
                                            String productInfo,
                                            String requestIds) throws SQLException {
 
        // 1. Check order status — only notify if order hasn't been delivered yet
        String orderStatus = getOrderStatus(conn, billId);
        if (orderStatus == null) return;
        if ("DELIVERED".equalsIgnoreCase(orderStatus)
                || "CANCELLED".equalsIgnoreCase(orderStatus)
                || "REFUNDED".equalsIgnoreCase(orderStatus)) {
            System.out.println("[ItemCancelNotify] Skipped — order #" + billId
                    + " already in terminal state: " + orderStatus);
            return;
        }
 
        String note = buildNote(productInfo, requestIds);
 
        // 2. Try to update existing active delivery_assignment row
        int updated = updateExistingAssignment(conn, billId, note);
 
        // 3. If no active assignment exists, insert a notification-only row
        if (updated == 0) {
            insertNotificationRow(conn, billId, note);
        }
 
        // 4. Mark order status as ITEM_CANCEL_REQUESTED (if it isn't already a cancellation state)
        markOrderStatus(conn, billId, orderStatus);
 
        System.out.println("[ItemCancelNotify] Notified delivery_assignments for bill #" + billId
                + " | items: " + productInfo);
    }
 
    // ── helpers ──────────────────────────────────────────────────────────────
 
    private static String getOrderStatus(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT order_status FROM bills WHERE bill_id = ?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString("order_status") : null;
            }
        }
    }
 
    /**
     * Update the delivery_notes on any active (non-terminal) delivery assignment.
     * Returns number of rows updated.
     */
    private static int updateExistingAssignment(Connection conn,
                                                  int billId,
                                                  String note) throws SQLException {
        String sql =
            "UPDATE delivery_assignments " +
            "SET delivery_status  = 'ITEM_CANCEL_REQUESTED', " +
            "    delivery_notes   = CONCAT(COALESCE(delivery_notes, ''), ' | ', ?) " +
            "WHERE order_id = ? " +
            "  AND delivery_status NOT IN ('DELIVERED', 'FAILED_ATTEMPT', 'CANCELLED')";
 
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, note);
            ps.setInt(2, billId);
            return ps.executeUpdate();
        }
    }
 
    /**
     * Insert a placeholder notification row when no delivery assignment exists yet.
     * assigned_by = 0 means system / auto-generated.
     */
    private static void insertNotificationRow(Connection conn,
                                               int billId,
                                               String note) throws SQLException {
        // Get the customer_id from bills so we have some context
        int customerId = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT customer_id FROM bills WHERE bill_id = ?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) customerId = rs.getInt("customer_id");
            }
        }
 
        String sql =
            "INSERT INTO delivery_assignments " +
            "  (order_id, delivery_staff_id, assigned_by, delivery_status, delivery_notes, assigned_at) " +
            "VALUES (?, NULL, 0, 'ITEM_CANCEL_REQUESTED', ?, NOW())";
 
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ps.setString(2, note);
            ps.executeUpdate();
        }
    }
 
    /**
     * Set order_status to ITEM_CANCEL_REQUESTED unless it's already a more specific
     * cancel/processing status that we don't want to overwrite.
     */
    private static void markOrderStatus(Connection conn,
                                         int billId,
                                         String currentStatus) throws SQLException {
        // Don't overwrite terminal or higher-priority statuses
        if (currentStatus.equalsIgnoreCase("CANCEL_REQUESTED")
                || currentStatus.equalsIgnoreCase("CANCELLED")
                || currentStatus.equalsIgnoreCase("DELIVERED")
                || currentStatus.equalsIgnoreCase("REFUNDED")
                || currentStatus.equalsIgnoreCase("ITEM_CANCEL_REQUESTED")) {
            return;
        }
 
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status = 'ITEM_CANCEL_REQUESTED' WHERE bill_id = ?")) {
            ps.setInt(1, billId);
            ps.executeUpdate();
        }
    }
 
    private static String buildNote(String productInfo, String requestIds) {
        StringBuilder sb = new StringBuilder("[ITEM CANCEL REQUEST]");
        if (productInfo != null && !productInfo.isBlank()) {
            sb.append(" Items: ").append(productInfo);
        }
        if (requestIds != null && !requestIds.isBlank()) {
            sb.append(" | Request IDs: ").append(requestIds);
        }
        return sb.toString();
    }
}