package com.sibs.servlet;
 
import com.sibs.dao.BillDAO;
import com.sibs.dao.DBConnection;
import com.sibs.dao.OrderDAO;
import com.sibs.model.Bill;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.List;
 
/**
 * Handles order/bill management for admin and staff.
 * web.xml mapping: /orderManagement
 *
 * Staff check-in gate: staff cannot mark orders PACKED (or any status) unless
 * they have an open attendance_logs row for today (punch_out IS NULL).
 */
public class OrderServlet extends HttpServlet {
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
        if (session == null) { resp.sendRedirect("login.jsp"); return; }
 
        String role = (String) session.getAttribute("role");
        if (role == null) { resp.sendRedirect("login.jsp"); return; }
        String roleUpper = role.toUpperCase();
 
        if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
            resp.sendRedirect("login.jsp?msg=access_denied"); return;
        }
 
        String action = req.getParameter("action");
        if (action == null) action = "listOrders";
 
        try {
            BillDAO billDAO = new BillDAO();
 
            if ("listOrders".equals(action)) {
                String orderFilter   = req.getParameter("orderStatus");
                String paymentFilter = req.getParameter("paymentStatus");
                int page = 1;
                try { page = Integer.parseInt(req.getParameter("page")); } catch (Exception ignored) {}
 
                List<Bill> bills   = billDAO.getAllBillsPaged(orderFilter, paymentFilter);
                java.math.BigDecimal revenue = billDAO.getTodayRevenue();
                int count          = billDAO.getTodayCount();
 
                req.setAttribute("bills",         bills);
                req.setAttribute("currentPage",   page);
                req.setAttribute("orderFilter",   orderFilter   != null ? orderFilter   : "");
                req.setAttribute("paymentFilter", paymentFilter != null ? paymentFilter : "");
                req.setAttribute("todayRevenue",  revenue);
                req.setAttribute("todayCount",    count);
 
                if (roleUpper.equals("ADMIN")) {
                    try {
                        OrderDAO orderDAO = new OrderDAO();
                        req.setAttribute("pendingRequests", orderDAO.getPendingRequests());
                        req.setAttribute("allRequests",     orderDAO.getAllRequests());
                    } catch (Exception ignored) {}
                    req.getRequestDispatcher("adminOrders.jsp").forward(req, resp);
                } else {
                    req.getRequestDispatcher("staffOrders.jsp").forward(req, resp);
                }
 
            } else if ("counts".equals(action)) {
                resp.setContentType("application/json;charset=UTF-8");
                resp.setHeader("Cache-Control", "no-cache");
                try {
                    int processCount = new BillDAO().countByStatuses(
                        new String[]{"PENDING", "CONFIRMED"});
 
                    int assignCount = 0;
                    Connection conn = DBConnection.getConnection();
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT COUNT(*) FROM bills b " +
                            "WHERE b.order_status = 'PACKED' " +
                            "AND NOT EXISTS (" +
                            "  SELECT 1 FROM delivery_assignments da " +
                            "  WHERE da.order_id = b.bill_id " +
                            "  AND da.delivery_status NOT IN ('CANCELLED','FAILED_ATTEMPT')" +
                            ")")) {
                        ResultSet rs = ps.executeQuery();
                        if (rs.next()) assignCount = rs.getInt(1);
                    } finally { conn.close(); }
 
                    int requestCount = new OrderDAO().countPendingRequests();
 
                    resp.getWriter().print(
                        "{\"processOrders\":"    + processCount  +
                        ",\"assignOrders\":"     + assignCount   +
                        ",\"customerRequests\":" + requestCount  + "}");
                } catch (Exception e) {
                    resp.getWriter().print(
                        "{\"processOrders\":0,\"assignOrders\":0,\"customerRequests\":0}");
                }
                return;
 
            } else if ("viewOrder".equals(action)) {
                int billId = Integer.parseInt(req.getParameter("orderId"));
                Bill bill  = billDAO.getBillWithItems(billId);
                req.setAttribute("bill", bill);
                try {
                    OrderDAO orderDAO = new OrderDAO();
                    req.setAttribute("history", orderDAO.getTrackingHistory(billId));
                } catch (Exception ignored) {}
                req.getRequestDispatcher("viewBill.jsp").forward(req, resp);
 
            } else {
                resp.sendRedirect("orderManagement?action=listOrders");
            }
 
        } catch (Exception e) {
            req.setAttribute("error", "Could not load orders: " + e.getMessage());
            req.getRequestDispatcher("adminOrders.jsp").forward(req, resp);
        }
    }
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
        if (session == null) { resp.sendRedirect("login.jsp"); return; }
 
        String role = (String) session.getAttribute("role");
        if (role == null) { resp.sendRedirect("login.jsp"); return; }
        String roleUpper = role.toUpperCase();
 
        if (!roleUpper.equals("ADMIN") && !roleUpper.equals("STAFF")) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
        }
 
        String action = req.getParameter("action");
 
        if ("updateStatus".equals(action)) {
            try {
                // ── Server-side check-in gate for staff ───────────────────────────
                // Admins bypass the gate — only staff need to be physically present.
                if (roleUpper.equals("STAFF")) {
                    Object uidObj = session.getAttribute("userId");
                    if (uidObj == null) {
                        resp.sendRedirect("orderManagement?action=listOrders&msg=not_checked_in");
                        return;
                    }
                    int staffUserId = (Integer) uidObj;
                    if (!isStaffCheckedIn(staffUserId)) {
                        // Not checked in — reject the action and bounce back with message
                        resp.sendRedirect("orderManagement?action=listOrders&tab=process&msg=not_checked_in");
                        return;
                    }
                }
 
                int    billId    = Integer.parseInt(req.getParameter("orderId"));
                String newStatus = req.getParameter("newStatus");
                String remarks   = req.getParameter("remarks");
                if (remarks == null || remarks.isEmpty()) remarks = "Status updated by " + role;
 
                // Staff can only set PACKED, SHIPPED, or OUT_FOR_DELIVERY
                if (roleUpper.equals("STAFF") &&
                    !"PACKED".equals(newStatus) && !"SHIPPED".equals(newStatus) &&
                    !"OUT_FOR_DELIVERY".equals(newStatus)) {
                    resp.sendError(HttpServletResponse.SC_FORBIDDEN, "Staff cannot set this status.");
                    return;
                }
 
                BillDAO billDAO = new BillDAO();
                billDAO.updateOrderStatus(billId, newStatus);
 
                if ("CANCELLED".equals(newStatus)) billDAO.cancelBill(billId);
 
                // Try to add tracking entry
                try {
                    int userId = 0;
                    Object uid = session.getAttribute("userId");
                    if (uid != null) userId = (int) uid;
                    new OrderDAO().updateOrderStatus(billId, newStatus, roleUpper, userId, remarks);
                } catch (Exception ignored) {}
 
                // Notify customer
                try {
                    String notifTitle = switch (newStatus.toUpperCase()) {
                        case "CONFIRMED"                  -> "Order #" + billId + " Confirmed ✅";
                        case "PROCESSING"                 -> "Order #" + billId + " is Being Processed 🔄";
                        case "PACKED"                     -> "Order #" + billId + " Packed & Ready 📦";
                        case "OUT_FOR_DELIVERY", "SHIPPED" -> "Order #" + billId + " is On the Way! 🛵";
                        case "DELIVERED"                  -> "Order #" + billId + " Delivered! 🏠";
                        case "CANCELLED"                  -> "Order #" + billId + " Cancelled ✖";
                        default                           -> null;
                    };
                    String notifMsg = switch (newStatus.toUpperCase()) {
                        case "CONFIRMED"                   -> "Great news! Your order #" + billId + " has been confirmed and will be prepared shortly.";
                        case "PROCESSING"                  -> "Your order #" + billId + " is currently being prepared by our team.";
                        case "PACKED"                      -> "Your order #" + billId + " is packed and ready for dispatch.";
                        case "OUT_FOR_DELIVERY", "SHIPPED" -> "Your order #" + billId + " is out for delivery. Expect it to arrive soon!";
                        case "DELIVERED"                   -> "Your order #" + billId + " has been delivered successfully. Enjoy your fresh produce! 🥦";
                        case "CANCELLED"                   -> "Your order #" + billId + " has been cancelled by our team.";
                        default                            -> null;
                    };
                    if (notifTitle != null) {
                        com.sibs.dao.CustomerNotificationHelper.sendByBillIdStatic(
                            billId, notifTitle, notifMsg, newStatus);
                    }
                } catch (Exception ne) {
                    System.err.println("[OrderServlet] Notification failed: " + ne.getMessage());
                }
 
                resp.sendRedirect("orderManagement?action=listOrders&msg=updated");
 
            } catch (Exception e) {
                resp.sendRedirect("orderManagement?action=listOrders&msg=error");
            }
 
        } else {
            resp.sendRedirect("orderManagement?action=listOrders");
        }
    }
 
    // ── Helper: check if staff has an open attendance log for today ────────────
    /**
     * Returns true if the given userId has a row in attendance_logs for today
     * with punch_out IS NULL — meaning they are currently checked in.
     *
     * Uses your existing AttendanceServlet's table (attendance_logs).
     */
    private boolean isStaffCheckedIn(int userId) {
        String sql =
            "SELECT log_id FROM attendance_logs " +
            "WHERE user_id = ? AND log_date = CURDATE() AND punch_out IS NULL " +
            "LIMIT 1";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            return rs.next();
        } catch (Exception e) {
            // If the table doesn't exist yet or DB error, fail open for safety
            System.err.println("[OrderServlet] isStaffCheckedIn error: " + e.getMessage());
            return false;
        }
    }
}
 