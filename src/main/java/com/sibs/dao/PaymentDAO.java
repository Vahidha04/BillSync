package com.sibs.dao;
 
import com.sibs.model.Payment;
import java.math.BigDecimal;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
 
public class PaymentDAO {
 
    // ── Record payment ────────────────────────────────────────────────────
    public int recordPayment(Payment payment) throws SQLException {
        String sql = "INSERT INTO payments (order_id, customer_id, payment_method, amount, status, " +
                "transaction_id, razorpay_order_id, razorpay_signature, failure_reason) " +
                "VALUES (?,?,?,?,?,?,?,?,?)";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setInt(1, payment.getOrderId());
            ps.setInt(2, payment.getCustomerId());
            ps.setString(3, payment.getPaymentMethod());
            ps.setBigDecimal(4, payment.getAmount());
            ps.setString(5, payment.getStatus());
            ps.setString(6, payment.getTransactionId());
            ps.setString(7, payment.getRazorpayOrderId());
            ps.setString(8, payment.getRazorpaySignature());
            ps.setString(9, payment.getFailureReason());
            ps.executeUpdate();
            ResultSet rs = ps.getGeneratedKeys();
            int id = rs.next() ? rs.getInt(1) : -1;
            rs.close();
            return id;
        }
    }
 
    // ── Update payment status ─────────────────────────────────────────────
    public void updatePaymentStatus(int paymentId, String status, String transactionId,
                                    String signature, String failureReason) throws SQLException {
        String sql = "UPDATE payments SET status=?, transaction_id=?, razorpay_signature=?, failure_reason=? WHERE payment_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, status);
            ps.setString(2, transactionId);
            ps.setString(3, signature);
            ps.setString(4, failureReason);
            ps.setInt(5, paymentId);
            ps.executeUpdate();
        }
    }
 
    // ── Payments by order ─────────────────────────────────────────────────
    public List<Payment> getPaymentsByOrder(int orderId) throws SQLException {
        String sql = "SELECT p.*, c.username AS customer_name FROM payments p " +
                "JOIN customers c ON p.customer_id = c.id " +
                "WHERE p.order_id = ? ORDER BY p.payment_date DESC";
        List<Payment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) list.add(mapPayment(rs));
            }
        }
        return list;
    }
 
    // ── Payments by customer (includes failed history) ────────────────────
    public List<Payment> getPaymentsByCustomer(int customerId) throws SQLException {
        String sql = "SELECT p.*, c.username AS customer_name FROM payments p " +
                "JOIN customers c ON p.customer_id = c.id " +
                "WHERE p.customer_id = ? ORDER BY p.payment_date DESC";
        List<Payment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) list.add(mapPayment(rs));
            }
        }
        return list;
    }
 
    // ── All payments (admin/staff dashboard) ──────────────────────────────
    public List<Payment> getAllPayments() throws SQLException {
        String sql = "SELECT p.*, c.username AS customer_name FROM payments p " +
                "JOIN customers c ON p.customer_id = c.id " +
                "ORDER BY p.payment_date DESC";
        List<Payment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapPayment(rs));
        }
        return list;
    }
 
    // ── Get failed payments for an order (for retry UI) ───────────────────
    public List<Payment> getFailedPaymentsByOrder(int orderId) throws SQLException {
        String sql = "SELECT p.*, c.username AS customer_name FROM payments p " +
                "JOIN customers c ON p.customer_id = c.id " +
                "WHERE p.order_id=? AND p.status='FAILED' ORDER BY p.payment_date DESC";
        List<Payment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) list.add(mapPayment(rs));
            }
        }
        return list;
    }
 
    // ── Latest successful payment ─────────────────────────────────────────
    public Payment getSuccessfulPayment(int orderId) throws SQLException {
        String sql = "SELECT p.*, c.username AS customer_name FROM payments p " +
                "JOIN customers c ON p.customer_id = c.id " +
                "WHERE p.order_id = ? AND p.status = 'SUCCESS' " +
                "ORDER BY p.payment_date DESC LIMIT 1";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? mapPayment(rs) : null;
            }
        }
    }
 
    // ── Duplicate payment guard ───────────────────────────────────────────
    public boolean paymentExists(String transactionId) throws SQLException {
        String sql = "SELECT COUNT(*) FROM payments WHERE transaction_id = ? AND status = 'SUCCESS'";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, transactionId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && rs.getInt(1) > 0;
            }
        }
    }
 
    // ── Get attempt count for an order ────────────────────────────────────
    public int getAttemptCount(int orderId) throws SQLException {
        String sql = "SELECT payment_attempts FROM orders WHERE order_id=?";
        // If you use a bills table instead of orders:
        String sqlBills = "SELECT payment_attempts FROM bills WHERE bill_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sqlBills)) {
            ps.setInt(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getInt(1) : 0;
            }
        }
    }
 
    // ── Increment attempt counter ─────────────────────────────────────────
    public int incrementAttempts(int orderId) throws SQLException {
        // Update bills table (adjust if your table is named differently)
        String sql = "UPDATE bills SET payment_attempts = COALESCE(payment_attempts, 0) + 1 WHERE bill_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            ps.executeUpdate();
        }
        return getAttemptCount(orderId);
    }
 
    // ── Look up order ID from Razorpay order ID ───────────────────────────
    public int getOrderIdByRzpOrderId(String rzpOrderId) throws SQLException {
        String sql = "SELECT bill_id FROM bills WHERE razorpay_order_id=? LIMIT 1";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, rzpOrderId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getInt(1) : 0;
            }
        }
    }
 
    // ── Refund ────────────────────────────────────────────────────────────
    public void markRefunded(int orderId) throws SQLException {
        String sql = "UPDATE payments SET status='REFUNDED' WHERE order_id=? AND status='SUCCESS'";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            ps.executeUpdate();
        }
    }
 
    // ── Stats ─────────────────────────────────────────────────────────────
    public int[] getPaymentStats() throws SQLException {
        String sql = "SELECT COUNT(*) AS total, " +
                "SUM(status='SUCCESS') AS success, SUM(status='FAILED') AS failed, " +
                "SUM(status='PENDING') AS pending, SUM(status='REFUNDED') AS refunded " +
                "FROM payments";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            if (rs.next()) {
                return new int[]{rs.getInt("total"), rs.getInt("success"),
                    rs.getInt("failed"), rs.getInt("pending"), rs.getInt("refunded")};
            }
        }
        return new int[]{0, 0, 0, 0, 0};
    }
 
    public BigDecimal getTotalRevenue() throws SQLException {
        String sql = "SELECT COALESCE(SUM(amount),0) FROM payments WHERE status='SUCCESS'";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            return rs.next() ? rs.getBigDecimal(1) : BigDecimal.ZERO;
        }
    }
 
    // ── Mapper ────────────────────────────────────────────────────────────
    private Payment mapPayment(ResultSet rs) throws SQLException {
        Payment p = new Payment();
        p.setPaymentId(rs.getInt("payment_id"));
        p.setOrderId(rs.getInt("order_id"));
        p.setCustomerId(rs.getInt("customer_id"));
        p.setCustomerName(rs.getString("customer_name"));
        p.setPaymentMethod(rs.getString("payment_method"));
        p.setAmount(rs.getBigDecimal("amount"));
        p.setStatus(rs.getString("status"));
        p.setTransactionId(rs.getString("transaction_id"));
        p.setRazorpayOrderId(rs.getString("razorpay_order_id"));
        p.setRazorpaySignature(rs.getString("razorpay_signature"));
        p.setFailureReason(rs.getString("failure_reason"));
        p.setPaymentDate(rs.getTimestamp("payment_date"));
        p.setUpdatedAt(rs.getTimestamp("updated_at"));
        return p;
    }
}