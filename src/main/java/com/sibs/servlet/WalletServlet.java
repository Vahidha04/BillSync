package com.sibs.servlet;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;
 
import java.io.*;
import java.math.BigDecimal;
import java.sql.*;
 
import com.sibs.dao.DBConnection;
 
/**
 * WalletServlet — handles wallet-pay during checkout.
 *
 * POST /wallet
 *   action=getBalance   → JSON { balance: 142.50 }
 *   action=deduct       → JSON { success: true, deducted: 50.00, remaining: 92.50 }
 *                          or  { success: false, error: "..." }
 */
public class WalletServlet extends HttpServlet {
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        PrintWriter out = resp.getWriter();
 
        HttpSession session = req.getSession(false);
        Integer customerId  = session != null ? (Integer) session.getAttribute("customerId") : null;
 
        if (customerId == null) {
            out.print("{\"success\":false,\"error\":\"Not logged in.\"}");
            return;
        }
 
        String action = req.getParameter("action");
 
        if ("getBalance".equals(action)) {
            double balance = getBalance(customerId);
            out.print("{\"success\":true,\"balance\":" + String.format("%.2f", balance) + "}");
            return;
        }
 
        if ("deduct".equals(action)) {
            String amtStr = req.getParameter("amount");
            String remark = req.getParameter("remark");
            if (amtStr == null || amtStr.isBlank()) {
                out.print("{\"success\":false,\"error\":\"Amount is required.\"}");
                return;
            }
            double amount;
            try { amount = Double.parseDouble(amtStr.trim()); }
            catch (NumberFormatException e) {
                out.print("{\"success\":false,\"error\":\"Invalid amount.\"}");
                return;
            }
            if (amount <= 0) {
                out.print("{\"success\":false,\"error\":\"Amount must be positive.\"}");
                return;
            }
 
            double balance = getBalance(customerId);
            if (balance < amount) {
                out.print("{\"success\":false,\"error\":\"Insufficient wallet balance. Available: ₹"
                    + String.format("%.2f", balance) + "\","
                    + "\"balance\":" + String.format("%.2f", balance) + "}");
                return;
            }
 
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(
                     "INSERT INTO wallet_transactions (customer_id, amount, type, remark, created_at) " +
                     "VALUES (?, ?, 'DEBIT', ?, NOW())")) {
                ps.setInt(1, customerId);
                ps.setDouble(2, amount);
                ps.setString(3, remark != null && !remark.isBlank() ? remark : "Used for purchase");
                ps.executeUpdate();
            } catch (SQLException e) {
                e.printStackTrace();
                out.print("{\"success\":false,\"error\":\"Database error: " + e.getMessage() + "\"}");
                return;
            }
 
            double remaining = getBalance(customerId);
            // Store deducted amount in session so RazorpayServlet can use it
            session.setAttribute("walletDeducted", amount);
            out.print("{\"success\":true,"
                + "\"deducted\":" + String.format("%.2f", amount) + ","
                + "\"remaining\":" + String.format("%.2f", remaining) + "}");
            return;
        }
 
        out.print("{\"success\":false,\"error\":\"Unknown action.\"}");
    }
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        PrintWriter out = resp.getWriter();
 
        HttpSession session = req.getSession(false);
        Integer customerId  = session != null ? (Integer) session.getAttribute("customerId") : null;
 
        if (customerId == null) {
            out.print("{\"success\":false,\"error\":\"Not logged in.\"}");
            return;
        }
 
        double balance = getBalance(customerId);
        out.print("{\"success\":true,\"balance\":" + String.format("%.2f", balance) + "}");
    }
 
    /** Net wallet balance = SUM(CREDIT) - SUM(DEBIT) */
    public static double getBalance(int customerId) {
        String sql = "SELECT COALESCE(SUM(CASE WHEN type='CREDIT' THEN amount ELSE -amount END), 0) " +
                     "FROM wallet_transactions WHERE customer_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) return rs.getDouble(1);
            }
        } catch (Exception e) {
            e.printStackTrace();
        }
        return 0.0;
    }
    public static void refundBalance(int customerId, BigDecimal amount, String remark) throws Exception {
        // Use the same DB connection/datasource your WalletServlet already uses
        try (Connection conn = DBConnection.getConnection()) {   // replace DBConnection with your actual util
            conn.setAutoCommit(false);
            try {
                // 1. Insert a CREDIT transaction
                String insertSql = "INSERT INTO wallet_transactions " +
                                   "(customer_id, amount, type, remark) VALUES (?, ?, 'CREDIT', ?)";
                try (PreparedStatement ps = conn.prepareStatement(insertSql)) {
                    ps.setInt(1, customerId);
                    ps.setBigDecimal(2, amount);
                    ps.setString(3, remark != null ? remark : "System refund");
                    ps.executeUpdate();
                }
     
                // 2. Update the wallet balance (INSERT if row missing, UPDATE if exists)
                String upsertSql = "INSERT INTO customer_wallet (customer_id, balance) " +
                                   "VALUES (?, ?) " +
                                   "ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance)";
                try (PreparedStatement ps = conn.prepareStatement(upsertSql)) {
                    ps.setInt(1, customerId);
                    ps.setBigDecimal(2, amount);
                    ps.executeUpdate();
                }
     
                conn.commit();
     
            } catch (Exception e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        }
    }
}