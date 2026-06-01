package com.sibs.servlet;
 
import com.sibs.dao.BillDAO;
import com.sibs.dao.DBConnection;
import com.sibs.dao.DeliveryDAO;
import com.sibs.dao.UserDAO;
import com.sibs.model.Bill;
import com.sibs.model.DeliveryAssignment;
import com.sibs.model.User;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.List;
 
/**
 * BUSINESS RULES:
 * - Only STAFF role can assign orders to delivery partners (admin CANNOT assign)
 * - Delivery partner must be ONLINE (status = 'ONLINE') to receive an assignment
 * - Delivery partner must have zero active deliveries (one order at a time)
 * - Admin can still: add/edit/delete partners, view all tabs
 */
public class AdminDeliveryServlet extends HttpServlet {
 
    // ── Role helpers ──────────────────────────────────────────────────────
 
    private boolean isAdmin(HttpSession session) {
        if (session == null) return false;
        Object r = session.getAttribute("role");
        return r != null && r.toString().equalsIgnoreCase("admin");
    }
 
    private boolean isStaff(HttpSession session) {
        if (session == null) return false;
        Object r = session.getAttribute("role");
        return r != null && r.toString().equalsIgnoreCase("staff");
    }
 
    private boolean isAuthorized(HttpSession session) {
        return isAdmin(session) || isStaff(session);
    }
 
    private Integer getCallerId(HttpSession session) {
        if (session == null) return null;
        Object uid = session.getAttribute("userId");
        if (uid != null) return (Integer) uid;
        Object did = session.getAttribute("deliveryStaffId");
        if (did != null) return (Integer) did;
        return null;
    }
 
    // ── GET ───────────────────────────────────────────────────────────────
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
 
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect(req.getContextPath() + "/login.jsp");
            return;
        }
 
        if (!isAuthorized(session)) {
            resp.sendRedirect(req.getContextPath() + "/login.jsp?error=unauthorized");
            return;
        }
 
        try {
            DeliveryDAO dao     = new DeliveryDAO();
            BillDAO     billDAO = new BillDAO();
 
            // ── Delivery staff with stats ──────────────────────────────
            List<User> allStaff = new ArrayList<>();
            String staffSql =
                "SELECT u.id, u.first_name, u.last_name, u.email, u.phone, " +
                "       u.username, u.gender, " +
                "       COALESCE(u.status, 'OFFLINE') AS status, " +
                "       COALESCE(u.wallet_balance, 0) AS wallet_balance, " +
                "       COALESCE(u.vehicle_number, '') AS vehicle_number, " +
                "       COUNT(da.assignment_id) AS active_orders, " +
                "       COALESCE(SUM(se.earning_amount), 0) AS total_earned, " +
                "       (SELECT COUNT(*) FROM delivery_assignments da2 " +
                "        WHERE da2.delivery_staff_id = u.id " +
                "          AND da2.delivery_status NOT IN ('DELIVERED','CANCELLED')) AS pending_count " +
                "FROM users u " +
                "LEFT JOIN delivery_assignments da " +
                "       ON da.delivery_staff_id = u.id " +
                "      AND da.delivery_status NOT IN ('DELIVERED','CANCELLED') " +
                "LEFT JOIN staff_earnings se ON se.staff_id = u.id " +
                "WHERE u.role = 'delivery_staff' " +
                "GROUP BY u.id " +
                "ORDER BY u.first_name";
 
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(staffSql);
                 ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    User u = new User();
                    u.setId(rs.getInt("id"));
                    u.setFirstName(rs.getString("first_name"));
                    u.setLastName(rs.getString("last_name") != null ? rs.getString("last_name") : "");
                    u.setUsername(rs.getString("username"));
                    u.setEmail(rs.getString("email"));
                    u.setPhone(rs.getString("phone"));
                    u.setGender(rs.getString("gender"));
                    u.setVehicleNumber(rs.getString("vehicle_number"));
                    u.setStatus(rs.getString("status"));
                    u.setWalletBalance(rs.getBigDecimal("wallet_balance"));
                    u.setTotalEarned(rs.getBigDecimal("total_earned"));
                    u.setActiveOrders(rs.getInt("active_orders"));
                    u.setPendingDeliveries(rs.getInt("pending_count"));
                    allStaff.add(u);
                }
            }
 
            // ── All assignments ────────────────────────────────────────
            List<DeliveryAssignment> allAssign = dao.getAllAssignments();
 
            // ── Orders that can be assigned (only shown to staff) ──────
            List<Bill> packedOrders = new ArrayList<>();
            packedOrders = billDAO.getAssignableBills();
            // ── Already-assigned active orders ─────────────────────────
            List<Object[]> alreadyAssigned = new ArrayList<>();
            String assignedSql =
                "SELECT b.bill_id, da.delivery_status, " +
                "       u.first_name, u.last_name, " +
                "       b.customer_name, da.assigned_at " +
                "FROM bills b " +
                "JOIN delivery_assignments da ON da.order_id = b.bill_id " +
                "JOIN users u ON u.id = da.delivery_staff_id " +
                "WHERE b.order_status IN ('CONFIRMED','PACKED','OUT_FOR_DELIVERY') " +
                "  AND da.delivery_status NOT IN ('CANCELLED','FAILED_ATTEMPT','DELIVERED')";
 
            try (Connection conn = DBConnection.getConnection();
                 PreparedStatement ps = conn.prepareStatement(assignedSql);
                 ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    alreadyAssigned.add(new Object[]{
                        rs.getInt("bill_id"),
                        rs.getString("delivery_status"),
                        rs.getString("first_name"),
                        rs.getString("last_name"),
                        rs.getString("customer_name"),
                        rs.getString("assigned_at")
                    });
                }
            }
 
            // ── Flash messages ─────────────────────────────────────────
            String assignMsg   = (String) session.getAttribute("assignMsg");
            String assignError = (String) session.getAttribute("assignError");
            session.removeAttribute("assignMsg");
            session.removeAttribute("assignError");
 
            req.setAttribute("allStaff",        allStaff);
            req.setAttribute("allAssignments",   allAssign);
            req.setAttribute("packedOrders",     packedOrders);
            req.setAttribute("alreadyAssigned",  alreadyAssigned);
            req.setAttribute("assignMsg",        assignMsg);
            req.setAttribute("assignError",      assignError);
            req.setAttribute("activeTab",
                req.getParameter("tab") != null ? req.getParameter("tab") : "staff");
 
            req.getRequestDispatcher("/adminDeliveryManagement.jsp").forward(req, resp);
 
        } catch (Exception e) {
            e.printStackTrace();
            HttpSession s = req.getSession(false);
            if (s != null) s.setAttribute("assignError", "Error: " + e.getMessage());
            resp.sendRedirect(req.getContextPath() + "/adminDelivery");
        }
    }
 
    // ── POST ──────────────────────────────────────────────────────────────
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
 
        if (session == null || session.getAttribute("userId") == null) {
            resp.sendRedirect(req.getContextPath() + "/login.jsp");
            return;
        }
 
        if (!isAuthorized(session)) {
            resp.sendRedirect(req.getContextPath() + "/login.jsp?error=unauthorized");
            return;
        }
 
        String action    = req.getParameter("action");
        Integer callerId = getCallerId(session);
        if (callerId == null) callerId = 0;
 
        try {
            DeliveryDAO dao     = new DeliveryDAO();
            UserDAO     userDAO = new UserDAO();
 
            // ── ASSIGN ORDER — STAFF ONLY ─────────────────────────────
            if ("assign".equals(action)) {
 
                // ── Rule 1: Only staff can assign ──────────────────────
                if (!isStaff(session)) {
                    session.setAttribute("assignError",
                        "❌ Only staff members can assign orders to delivery partners.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
                    return;
                }
 
                int orderId = Integer.parseInt(req.getParameter("orderId"));
                int staffId = Integer.parseInt(req.getParameter("staffId"));
 
                // ── Rule 2: Delivery partner must be ONLINE ────────────
                String partnerStatus = null;
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "SELECT COALESCE(status,'OFFLINE') AS status FROM users WHERE id = ? AND role='delivery_staff'")) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) partnerStatus = rs.getString("status");
                }
 
                if (partnerStatus == null) {
                    session.setAttribute("assignError", "❌ Delivery partner not found.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
                    return;
                }
 
                if (!"ONLINE".equalsIgnoreCase(partnerStatus)) {
                    String reason = "BREAK".equalsIgnoreCase(partnerStatus) ? "on break" : "offline";
                    session.setAttribute("assignError",
                        "❌ Cannot assign — delivery partner is currently " + reason +
                        ". Partner must be Online to receive orders.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
                    return;
                }
 
                // ── Rule 3: Partner must have no active deliveries ─────
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "SELECT COUNT(*) FROM delivery_assignments " +
                         "WHERE delivery_staff_id = ? " +
                         "AND delivery_status NOT IN ('DELIVERED','CANCELLED')")) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next() && rs.getInt(1) > 0) {
                        session.setAttribute("assignError",
                            "❌ This delivery partner already has an active delivery in progress. " +
                            "Only one order at a time is allowed.");
                        resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
                        return;
                    }
                }
 
                // ── Rule 4: Order must not already be assigned ─────────
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "SELECT COUNT(*) FROM delivery_assignments WHERE order_id = ? " +
                         "AND delivery_status NOT IN ('CANCELLED','FAILED_ATTEMPT')")) {
                    ps.setInt(1, orderId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next() && rs.getInt(1) > 0) {
                        session.setAttribute("assignError",
                            "❌ Order #BILL-" + orderId + " is already assigned to a delivery partner.");
                        resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
                        return;
                    }
                }
 
                // All checks passed — assign
                int assignmentId = dao.assignOrder(orderId, staffId, callerId);
                if (assignmentId > 0) {
                    new BillDAO().updateOrderStatus(orderId, "OUT_FOR_DELIVERY");
                    session.setAttribute("assignMsg",
                        "✅ Order #BILL-" + orderId + " assigned successfully!");
                } else {
                    session.setAttribute("assignError", "❌ Failed to assign order. Please try again.");
                }
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=assign");
 
            // ── ADD DELIVERY STAFF — ADMIN ONLY ──────────────────────
            } else if ("addStaff".equals(action)) {
                if (!isAdmin(session)) {
                    session.setAttribute("assignError", "Only admins can add delivery partners.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                    return;
                }
 
                String firstName     = req.getParameter("firstName");
                String lastName      = req.getParameter("lastName");
                String username      = req.getParameter("username");
                String password      = req.getParameter("password");
                String email         = req.getParameter("email");
                String phone         = req.getParameter("phone");
                String gender        = req.getParameter("gender");
                String vehicleNumber = req.getParameter("vehicleNumber");
 
                if (isBlank(firstName) || isBlank(username) || isBlank(password)) {
                    session.setAttribute("assignError", "Required fields missing.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=addstaff");
                    return;
                }
 
                if (password.length() < 8) {
                    session.setAttribute("assignError", "Password must be at least 8 characters.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=addstaff");
                    return;
                }
 
                if (userDAO.usernameExists(username.trim())) {
                    session.setAttribute("assignError",
                        "Username '" + username + "' already exists.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=addstaff");
                    return;
                }
 
                User staff = new User();
                staff.setFirstName(firstName.trim());
                staff.setLastName(lastName != null ? lastName.trim() : "");
                staff.setUsername(username.trim());
                staff.setEmail(email);
                staff.setPhone(phone);
                staff.setGender(gender);
                staff.setPassword(password);
                staff.setRole("delivery_staff");
                staff.setStatus("ACTIVE");
                staff.setVehicleNumber(vehicleNumber);
                staff.setWalletBalance(BigDecimal.ZERO);
 
                boolean saved = userDAO.createUser(staff);
                if (saved) {
                    if (email != null && !email.trim().isEmpty()) {
                        final String fe = email.trim();
                        final String fn = firstName.trim() + " " + (lastName != null ? lastName.trim() : "");
                        final String fu = username.trim();
                        final String fp = password;
                        final String loginUrl = req.getScheme() + "://" +
                            req.getServerName() + ":" + req.getServerPort() +
                            req.getContextPath() + "/delivery?action=login";
                        new Thread(() ->
                            com.sibs.dao.EmailService.sendStaffCredentials(
                                fe, fn, fu, fp, "delivery_staff", loginUrl)
                        ).start();
                    }
                    session.setAttribute("assignMsg",
                        "✅ Delivery partner '" + firstName + "' added successfully.");
                } else {
                    session.setAttribute("assignError", "❌ Failed to add partner.");
                }
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
 
            // ── EDIT STAFF — ADMIN ONLY ───────────────────────────────
            } else if ("editStaff".equals(action)) {
                if (!isAdmin(session)) {
                    session.setAttribute("assignError", "Only admins can edit delivery partners.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                    return;
                }
 
                int  staffId  = Integer.parseInt(req.getParameter("staffId"));
                User existing = userDAO.getUserById(staffId);
                if (existing != null) {
                    existing.setFirstName(req.getParameter("firstName"));
                    existing.setLastName(req.getParameter("lastName"));
                    existing.setEmail(req.getParameter("email"));
                    existing.setPhone(req.getParameter("phone"));
                    existing.setVehicleNumber(req.getParameter("vehicleNumber"));
                    existing.setStatus(req.getParameter("status"));
                    userDAO.updateUser(existing);
                    session.setAttribute("assignMsg", "✅ Staff updated successfully.");
                } else {
                    session.setAttribute("assignError", "❌ Staff not found.");
                }
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
 
            // ── DELETE STAFF — ADMIN ONLY ─────────────────────────────
            } else if ("deleteStaff".equals(action)) {
                if (!isAdmin(session)) {
                    session.setAttribute("assignError", "Only admins can delete delivery partners.");
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                    return;
                }
 
                int staffId = Integer.parseInt(req.getParameter("staffId"));
 
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "SELECT COUNT(*) FROM delivery_assignments " +
                         "WHERE delivery_staff_id = ? " +
                         "AND delivery_status NOT IN ('DELIVERED','CANCELLED')")) {
                    ps.setInt(1, staffId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next() && rs.getInt(1) > 0) {
                        session.setAttribute("assignError",
                            "❌ Cannot delete: partner has active deliveries. Complete or reassign first.");
                        resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                        return;
                    }
                }
 
                boolean deleted = userDAO.deleteUser(staffId);
                session.setAttribute(deleted ? "assignMsg" : "assignError",
                    deleted ? "✅ Partner deleted successfully." : "❌ Failed to delete partner.");
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
 
            // ── PUT STAFF ON BREAK — ADMIN ONLY ──────────────────────
            } else if ("putStaffOnBreak".equals(action)) {
                if (!isAdmin(session)) {
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                    return;
                }
                int staffId = Integer.parseInt(req.getParameter("staffId"));
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "UPDATE users SET status='BREAK' WHERE id=? AND role='delivery_staff'")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                    session.setAttribute("assignMsg", "✅ Staff put on break.");
                } catch (Exception e) {
                    session.setAttribute("assignError", "Error: " + e.getMessage());
                }
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
 
            // ── RESUME STAFF FROM BREAK — ADMIN ONLY ─────────────────
            } else if ("resumeStaff".equals(action)) {
                if (!isAdmin(session)) {
                    resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
                    return;
                }
                int staffId = Integer.parseInt(req.getParameter("staffId"));
                try (Connection conn = DBConnection.getConnection();
                     PreparedStatement ps = conn.prepareStatement(
                         "UPDATE users SET status='ONLINE' WHERE id=? AND role='delivery_staff'")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                    session.setAttribute("assignMsg", "✅ Staff resumed from break.");
                } catch (Exception e) {
                    session.setAttribute("assignError", "Error: " + e.getMessage());
                }
                resp.sendRedirect(req.getContextPath() + "/adminDelivery?tab=staff");
 
            } else {
                resp.sendRedirect(req.getContextPath() + "/adminDelivery");
            }
 
        } catch (Exception e) {
            e.printStackTrace();
            session.setAttribute("assignError", "Error: " + e.getMessage());
            resp.sendRedirect(req.getContextPath() + "/adminDelivery");
        }
    }
 
    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}