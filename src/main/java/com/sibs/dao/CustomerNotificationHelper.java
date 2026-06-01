package com.sibs.dao;

import java.sql.*;

public class CustomerNotificationHelper {

    /** Direct send by customer ID — use when you already have customerId */
    public static void send(int customerId, String title, String message, String type) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO customer_notifications " +
                "(user_id, title, message, type, is_read, created_at) " +
                "VALUES (?, ?, ?, ?, 0, NOW())")) {
            ps.setInt(1, customerId);
            ps.setString(2, title);
            ps.setString(3, message);
            ps.setString(4, type);
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[CustomerNotif] send failed: " + e.getMessage());
        }
    }

    /** Send by billId using an existing open connection — use inside transactions */
    public static void sendByBillId(Connection conn, int billId,
            String title, String message, String type) {
        try {
            int custId = 0;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT customer_id FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) custId = rs.getInt(1);
            }
            if (custId == 0) return;
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO customer_notifications " +
                    "(user_id, title, message, type, is_read, created_at) " +
                    "VALUES (?, ?, ?, ?, 0, NOW())")) {
                ps.setInt(1, custId);
                ps.setString(2, title);
                ps.setString(3, message);
                ps.setString(4, type);
                ps.executeUpdate();
            }
        } catch (Exception e) {
            System.err.println("[CustomerNotif] sendByBillId failed: " + e.getMessage());
        }
    }

    /** Send by billId opening its own connection — use when no open connection available */
    public static void sendByBillIdStatic(int billId, String title, String message, String type) {
        try (Connection conn = DBConnection.getConnection()) {
            sendByBillId(conn, billId, title, message, type);
        } catch (Exception e) {
            System.err.println("[CustomerNotif] sendByBillIdStatic failed: " + e.getMessage());
        }
    }
}