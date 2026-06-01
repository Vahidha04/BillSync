package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;

public class BillAlertServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        resp.setContentType("application/json");
        resp.setCharacterEncoding("UTF-8");

        String action = req.getParameter("action");

        // ── Count unread new bills ──────────────────────────────
        if ("count".equals(action)) {
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "SELECT COUNT(*) FROM bills b " +
                     "LEFT JOIN staff_bill_alerts a ON a.bill_id = b.bill_id " +
                     "WHERE a.bill_id IS NULL OR a.is_read = 0")) {
                ResultSet rs = ps.executeQuery();
                int count = rs.next() ? rs.getInt(1) : 0;
                resp.getWriter().write("{\"count\":" + count + "}");
            } catch (Exception e) {
                e.printStackTrace();
                resp.getWriter().write("{\"count\":0}");
            }
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        resp.setContentType("application/json");

        String action = req.getParameter("action");

        // ── Mark a specific bill as read ────────────────────────
        if ("markRead".equals(action)) {
            try {
                int billId = Integer.parseInt(req.getParameter("billId"));
                try (Connection c = DBConnection.getConnection();
                     PreparedStatement ps = c.prepareStatement(
                         "INSERT INTO staff_bill_alerts (bill_id, is_read) " +
                         "VALUES (?, 1) ON DUPLICATE KEY UPDATE is_read = 1")) {
                    ps.setInt(1, billId);
                    ps.executeUpdate();
                }
                resp.getWriter().write("{\"success\":true}");
            } catch (Exception e) {
                e.printStackTrace();
                resp.getWriter().write("{\"success\":false}");
            }

        // ── Mark ALL bills as read ──────────────────────────────
        } else if ("markAllRead".equals(action)) {
            try (Connection c = DBConnection.getConnection();
                 PreparedStatement ps = c.prepareStatement(
                     "INSERT INTO staff_bill_alerts (bill_id, is_read) " +
                     "SELECT bill_id, 1 FROM bills " +
                     "ON DUPLICATE KEY UPDATE is_read = 1")) {
                ps.executeUpdate();
                resp.getWriter().write("{\"success\":true}");
            } catch (Exception e) {
                e.printStackTrace();
                resp.getWriter().write("{\"success\":false}");
            }
        }
    }
}