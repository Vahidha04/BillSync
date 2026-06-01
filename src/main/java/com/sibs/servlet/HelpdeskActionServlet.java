package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
import com.sibs.dao.StaffNotificationHelper;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import java.io.IOException;
import java.io.PrintWriter;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.*;
 
/**
 * HelpdeskActionServlet  —  Tomcat 10.1 (jakarta.servlet)
 * Mapped via web.xml:  /helpdeskAction
 *
 * Actions:
 *   createticket   — raise a new helpdesk ticket (customer or staff)
 *   cancel         — cancel an order
 *   refund         — refund to wallet
 *   noanswer       — cancel + auto-refund if paid
 *   reassign       — reassign delivery partner
 *   getstaff       — list online delivery staff
 *   notifycustomer — send manual notification to customer
 *   notifydelivery — send manual notification to delivery staff
 *   opencount      — count of open helpdesk tickets (badge)
 */
public class HelpdeskActionServlet extends HttpServlet {
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        resp.setHeader("Cache-Control", "no-cache");
        PrintWriter out = resp.getWriter();
 
        /* ── auth ── */
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print(json(false, "Not authenticated")); return;
        }
        String role = nvl((String) session.getAttribute("role"), "");
 
        String action = nvl(req.getParameter("action"), "").trim().toLowerCase();
 
        // createticket is allowed for customers too
        if ("createticket".equals(action)) {
            out.print(handleCreateTicket(req, session));
            return;
        }
 
        // All other actions require staff / admin / viewer
        if (!role.equalsIgnoreCase("staff") && !role.equalsIgnoreCase("admin")
                && !role.equalsIgnoreCase("viewer")) {
            out.print(json(false, "Insufficient privileges")); return;
        }
 
        switch (action) {
            case "cancel":         out.print(handleCancel(req));         break;
            case "refund":         out.print(handleRefund(req));         break;
            case "noanswer":       out.print(handleNoAnswer(req));       break;
            case "reassign":       out.print(handleReassign(req));       break;
            case "getstaff":       out.print(handleGetStaff(req));       break;
            case "notifycustomer": out.print(handleNotifyCustomer(req)); break;
            case "notifydelivery": out.print(handleNotifyDelivery(req)); break;
            case "opencount":      out.print(handleOpenCount(req));      break;
            default:               out.print(json(false, "Unknown action: " + action));
        }
    }
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        String action = nvl(req.getParameter("action"), "").trim().toLowerCase();
        if ("opencount".equals(action)) {
            resp.setContentType("application/json;charset=UTF-8");
            resp.setHeader("Cache-Control", "no-cache");
            resp.getWriter().print(handleOpenCount(req));
        } else {
            resp.sendError(HttpServletResponse.SC_METHOD_NOT_ALLOWED);
        }
    }
 
    /* ═══════════════════════════════════════════════
       0. CREATE HELPDESK TICKET
          Works for both customers and staff/admin.
          Parameters:
            orderId    (optional) — linked order
            reason     (required) — short category / subject
            message    (optional) — longer description
    ═══════════════════════════════════════════════ */
    private String handleCreateTicket(HttpServletRequest req, HttpSession session) {
 
        String reason    = nvl(req.getParameter("reason"),  "").trim();
        String message   = nvl(req.getParameter("message"), "").trim();
        String orderIdStr = req.getParameter("orderId");
 
        if (reason.isEmpty()) return json(false, "reason is required");
 
        int userId = (Integer) session.getAttribute("userId");
        String role = nvl((String) session.getAttribute("role"), "");
 
        // Determine whether this is a customer or staff ticket
        boolean isCustomer = role.equalsIgnoreCase("customer");
 
        try (Connection conn = DBConnection.getConnection()) {
 
            // ── resolve raiser name ──────────────────────────────────
            String raiserName;
            int    customerId = 0;
 
            if (isCustomer) {
                // Customer: read name from customers table
                raiserName = "Customer";
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT CONCAT(first_name,' ',COALESCE(last_name,'')) AS name, id " +
                        "FROM customers WHERE user_id = ?")) {
                    ps.setInt(1, userId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) {
                        raiserName = nvl(rs.getString("name"), "Customer").trim();
                        customerId = rs.getInt("id");
                    }
                }
            } else {
                // Staff / admin: read name from users table
                raiserName = StaffNotificationHelper.getStaffName(userId);
                customerId = 0;
            }
 
            // ── optional order validation ────────────────────────────
            Integer orderId = null;
            if (!isEmpty(orderIdStr)) {
                try {
                    orderId = Integer.parseInt(orderIdStr.trim());
                    // Verify the order exists
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT bill_id FROM bills WHERE bill_id = ?")) {
                        ps.setInt(1, orderId);
                        if (!ps.executeQuery().next()) {
                            return json(false, "Order #" + orderId + " not found");
                        }
                    }
                } catch (NumberFormatException e) {
                    return json(false, "Invalid orderId");
                }
            }
 
            // ── insert ticket ────────────────────────────────────────
            int ticketId;
            String insertSql = isCustomer
                ? "INSERT INTO helpdesk_tickets " +
                  "(customer_id, order_id, reason, message, status, created_at) " +
                  "VALUES (?, ?, ?, ?, 'OPEN', NOW())"
                : "INSERT INTO helpdesk_tickets " +
                  "(raised_by_staff_id, order_id, reason, message, status, created_at) " +
                  "VALUES (?, ?, ?, ?, 'OPEN', NOW())";
 
            try (PreparedStatement ps = conn.prepareStatement(
                    insertSql, Statement.RETURN_GENERATED_KEYS)) {
 
                if (isCustomer) {
                    ps.setInt(1, customerId);
                } else {
                    ps.setInt(1, userId);
                }
 
                if (orderId != null) {
                    ps.setInt(2, orderId);
                } else {
                    ps.setNull(2, Types.INTEGER);
                }
 
                ps.setString(3, reason);
                ps.setString(4, message.isEmpty() ? null : message);
                ps.executeUpdate();
 
                ResultSet keys = ps.getGeneratedKeys();
                if (!keys.next()) return json(false, "Ticket creation failed");
                ticketId = keys.getInt(1);
            }
 
            // ── push admin notification ──────────────────────────────
            String source = isCustomer ? "CUSTOMER" : "STAFF";
            StaffNotificationHelper.pushHelpdeskTicketToAdmin(
                ticketId, raiserName, reason, source
            );
 
            return "{\"success\":true,\"message\":\"Ticket #" + ticketId +
                   " raised successfully\",\"ticketId\":" + ticketId + "}";
 
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       1. CANCEL ORDER
    ═══════════════════════════════════════════════ */
    private String handleCancel(HttpServletRequest req) {
        String billIdStr = req.getParameter("billId");
        if (isEmpty(billIdStr)) return json(false, "billId is required");
 
        try (Connection conn = DBConnection.getConnection()) {
            int billId = Integer.parseInt(billIdStr.trim());
 
            String[] statusHolder = new String[1];
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT order_status FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return json(false, "Bill #" + billId + " not found");
                statusHolder[0] = nvl(rs.getString("order_status"), "");
            }
            if ("CANCELLED".equalsIgnoreCase(statusHolder[0]))
                return json(false, "Order already cancelled");
            if ("DELIVERED".equalsIgnoreCase(statusHolder[0]))
                return json(false, "Delivered orders cannot be cancelled");
 
            exec(conn, "UPDATE bills SET order_status='CANCELLED', updated_at=NOW() WHERE bill_id=?", billId);
 
            notifyCustomerByBill(conn, billId,
                "Order Cancelled",
                "Your order #" + billId + " has been cancelled by our support team.",
                "ORDER_CANCELLED");
 
            removeDeliveryAssignment(conn, billId,
                "Order Cancelled",
                "Order #" + billId + " has been cancelled. No delivery required.",
                "ORDER_CANCELLED");
 
            // Auto-approve related helpdesk ticket
            try (PreparedStatement updateTicket = conn.prepareStatement(
                    "UPDATE helpdesk_tickets SET status='APPROVED', " +
                    "admin_reply='Order cancelled as requested by support.', " +
                    "replied_at=NOW() " +
                    "WHERE order_id=? AND status='OPEN'")) {
                updateTicket.setInt(1, billId);
                updateTicket.executeUpdate();
            } catch (Exception ignored) {}
 
            return json(true, "Order #" + billId + " cancelled");
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid billId");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       2. REFUND
    ═══════════════════════════════════════════════ */
    private String handleRefund(HttpServletRequest req) {
        String billIdStr = req.getParameter("billId");
        String amtStr    = req.getParameter("amount");
        if (isEmpty(billIdStr)) return json(false, "billId is required");
 
        try (Connection conn = DBConnection.getConnection()) {
            int billId = Integer.parseInt(billIdStr.trim());
 
            BigDecimal totalAmt, delCharge, walletUsed, refundAmt;
            int customerId;
            String payStatus, razorPayId;
 
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT (subtotal - total_discount + total_tax + delivery_charge - wallet_amount_used) AS grand_total, " +
                    "delivery_charge, wallet_amount_used, customer_id, " +
                    "payment_status, razorpay_payment_id " +
                    "FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return json(false, "Bill #" + billId + " not found");
                totalAmt   = nvlBD(rs.getBigDecimal("grand_total"));
                delCharge  = nvlBD(rs.getBigDecimal("delivery_charge"));
                walletUsed = nvlBD(rs.getBigDecimal("wallet_amount_used"));
                customerId = rs.getInt("customer_id");
                payStatus  = nvl(rs.getString("payment_status"), "");
                razorPayId = nvl(rs.getString("razorpay_payment_id"), "");
            }
 
            if (!"PAID".equalsIgnoreCase(payStatus))
                return json(false, "Order is not paid — refund not applicable");
 
            BigDecimal maxRefund = totalAmt;
            if (maxRefund.compareTo(BigDecimal.ZERO) <= 0)
                return json(false, "No refundable amount");
 
            if (!isEmpty(amtStr)) {
                try {
                    refundAmt = new BigDecimal(amtStr.trim()).setScale(2, RoundingMode.HALF_UP);
                } catch (NumberFormatException ex) {
                    return json(false, "Invalid refund amount");
                }
                if (refundAmt.compareTo(BigDecimal.ZERO) <= 0)
                    return json(false, "Refund amount must be > 0");
                if (refundAmt.compareTo(maxRefund) > 0)
                    return json(false, "Refund amount exceeds maximum (₹" + maxRefund + ")");
            } else {
                refundAmt = maxRefund;
            }
 
            // Duplicate check
            try (PreparedStatement dup = conn.prepareStatement(
                    "SELECT id FROM refunds WHERE order_id=? AND status!='FAILED'")) {
                dup.setInt(1, billId);
                if (dup.executeQuery().next())
                    return json(false, "Refund already initiated for this order");
            }
 
            // 1. Credit wallet
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE customers SET wallet_balance = wallet_balance + ? WHERE id = ?")) {
                ps.setBigDecimal(1, refundAmt);
                ps.setInt(2, customerId);
                ps.executeUpdate();
            }
 
            // 2. Log wallet transaction
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO wallet_transactions (customer_id, amount, type, remark, created_at) " +
                    "VALUES (?, ?, 'CREDIT', ?, NOW())")) {
                ps.setInt(1, customerId);
                ps.setBigDecimal(2, refundAmt);
                ps.setString(3, "Refund for Bill #" + billId);
                ps.executeUpdate();
            }
 
            // 3. Log in refunds table
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO refunds (order_id, customer_id, amount, status, initiated_at) " +
                    "VALUES (?, ?, ?, 'COMPLETED', NOW())")) {
                ps.setInt(1, billId);
                ps.setInt(2, customerId);
                ps.setBigDecimal(3, refundAmt);
                ps.executeUpdate();
            }
 
            // 4. Log Razorpay refund record if online payment
            if (!razorPayId.isEmpty()) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT IGNORE INTO refund_records " +
                        "(bill_id, razorpay_refund_id, amount, refund_mode, created_at) " +
                        "VALUES (?, NULL, ?, 'wallet', NOW())")) {
                    ps.setInt(1, billId);
                    ps.setBigDecimal(2, refundAmt);
                    ps.executeUpdate();
                }
            }
 
            // 5. Update bill payment status
            exec(conn,
                "UPDATE bills SET payment_status='REFUNDED', updated_at=NOW() WHERE bill_id=?",
                billId);
 
            String amtDisplay = String.format("₹%.2f", refundAmt);
 
            // 6. Notify customer
            notifyCustomerDirect(conn, customerId,
                "Refund Credited — ₹" + String.format("%.2f", refundAmt),
                "Your refund of " + amtDisplay + " for Bill #" + billId
                + " has been credited to your wallet instantly.",
                "REFUND");
 
            // 7. Notify delivery staff
            notifyDeliveryByBill(conn, billId,
                "Refund Processed — Order #" + billId,
                "Customer refund of " + amtDisplay + " credited to wallet for order #" + billId + ".",
                "REFUND");
 
            // 8. Auto-approve related helpdesk ticket
            try (PreparedStatement updateTicket = conn.prepareStatement(
                    "UPDATE helpdesk_tickets SET status='APPROVED', " +
                    "admin_reply='Refund processed successfully.', " +
                    "replied_at=NOW() " +
                    "WHERE status='OPEN' AND (" +
                    "  order_id=? " +
                    "  OR (order_id IS NULL AND customer_id_fk=?) " +
                    "  OR (order_id IS NULL AND customer_id=?) " +
                    ")")) {
                updateTicket.setInt(1, billId);
                updateTicket.setInt(2, customerId);
                updateTicket.setInt(3, customerId);
                updateTicket.executeUpdate();
            } catch (Exception ignored) {}
 
            return json(true, "Refund of " + amtDisplay + " credited to wallet successfully");
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid billId");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       3. NO ANSWER → cancel + auto-refund if paid
    ═══════════════════════════════════════════════ */
    private String handleNoAnswer(HttpServletRequest req) {
        String billIdStr = req.getParameter("billId");
        if (isEmpty(billIdStr)) return json(false, "billId is required");
 
        try (Connection conn = DBConnection.getConnection()) {
            int billId = Integer.parseInt(billIdStr.trim());
 
            BigDecimal totalAmt, delCharge;
            int customerId;
            String payStatus, orderStatus, razorPayId;
 
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT total_amount, delivery_charge, customer_id, " +
                    "payment_status, order_status, razorpay_payment_id FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return json(false, "Bill #" + billId + " not found");
                totalAmt    = nvlBD(rs.getBigDecimal("total_amount"));
                delCharge   = nvlBD(rs.getBigDecimal("delivery_charge"));
                customerId  = rs.getInt("customer_id");
                payStatus   = nvl(rs.getString("payment_status"), "");
                orderStatus = nvl(rs.getString("order_status"), "");
                razorPayId  = nvl(rs.getString("razorpay_payment_id"), "");
            }
 
            if ("CANCELLED".equalsIgnoreCase(orderStatus)) return json(false, "Order already cancelled");
            if ("DELIVERED".equalsIgnoreCase(orderStatus))  return json(false, "Delivered orders cannot be cancelled");
 
            exec(conn, "UPDATE bills SET order_status='CANCELLED',updated_at=NOW() WHERE bill_id=?", billId);
 
            String resultMsg = "Order #" + billId + " cancelled";
            boolean refunded = false;
            BigDecimal refundAmt = BigDecimal.ZERO;
 
            if ("PAID".equalsIgnoreCase(payStatus)) {
                refundAmt = totalAmt.subtract(delCharge);
                if (refundAmt.compareTo(BigDecimal.ZERO) > 0) {
                    boolean dupExists = false;
                    try (PreparedStatement dup = conn.prepareStatement(
                            "SELECT id FROM refunds WHERE order_id=? AND status!='FAILED'")) {
                        dup.setInt(1, billId);
                        dupExists = dup.executeQuery().next();
                    }
                    if (!dupExists) {
                        try (PreparedStatement ps = conn.prepareStatement(
                                "INSERT INTO refunds (order_id,customer_id,amount,status,initiated_at) " +
                                "VALUES (?,?,?,'INITIATED',NOW())")) {
                            ps.setInt(1, billId); ps.setInt(2, customerId);
                            ps.setBigDecimal(3, refundAmt); ps.executeUpdate();
                        }
                        if (!razorPayId.isEmpty()) {
                            try (PreparedStatement ps = conn.prepareStatement(
                                    "INSERT IGNORE INTO refund_records " +
                                    "(bill_id,razorpay_refund_id,amount,refund_mode,created_at) " +
                                    "VALUES (?,NULL,?,'online',NOW())")) {
                                ps.setInt(1, billId); ps.setBigDecimal(2, refundAmt);
                                ps.executeUpdate();
                            }
                        }
                        exec(conn,
                            "UPDATE bills SET payment_status='REFUND_INITIATED',updated_at=NOW() WHERE bill_id=?",
                            billId);
                        refunded = true;
                        resultMsg += String.format(" + refund of ₹%.2f initiated", refundAmt);
                    }
                }
            }
 
            String custMsg = "Your order #" + billId + " was cancelled as we could not reach you.";
            if (refunded) {
                custMsg += String.format(
                    " A refund of ₹%.2f has been initiated (delivery charge non-refundable).", refundAmt);
            }
            notifyCustomerDirect(conn, customerId,
                "Order Cancelled — Not Reachable", custMsg, "ORDER_CANCELLED");
 
            removeDeliveryAssignment(conn, billId,
                "Order Cancelled — Customer Unreachable",
                "Order #" + billId + " cancelled. Customer was not reachable. No delivery required.",
                "ORDER_CANCELLED");
 
            // Auto-approve related helpdesk ticket
            try (PreparedStatement updateTicket = conn.prepareStatement(
                    "UPDATE helpdesk_tickets SET status='APPROVED', " +
                    "admin_reply='Order cancelled — customer was unreachable.', " +
                    "replied_at=NOW() " +
                    "WHERE order_id=? AND status='OPEN'")) {
                updateTicket.setInt(1, billId);
                updateTicket.executeUpdate();
            } catch (Exception ignored) {}
 
            return json(true, resultMsg);
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid billId");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       4. REASSIGN DELIVERY PARTNER
    ═══════════════════════════════════════════════ */
    private String handleReassign(HttpServletRequest req) {
        String billIdStr     = req.getParameter("billId");
        String newStaffIdStr = req.getParameter("newStaffId");
        String oldStaffIdStr = req.getParameter("oldStaffId");
 
        if (isEmpty(billIdStr) || isEmpty(newStaffIdStr))
            return json(false, "billId and newStaffId are required");
 
        HttpSession session = req.getSession(false);
        int assignedBy = (session != null && session.getAttribute("userId") != null)
                         ? (Integer) session.getAttribute("userId") : 0;
 
        try (Connection conn = DBConnection.getConnection()) {
            int billId     = Integer.parseInt(billIdStr.trim());
            int newStaffId = Integer.parseInt(newStaffIdStr.trim());
 
            String newName;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT CONCAT(first_name,' ',COALESCE(last_name,'')) AS name " +
                    "FROM users WHERE id=? AND status = 'ONLINE'")) {
                ps.setInt(1, newStaffId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return json(false, "Selected partner is not online");
                newName = rs.getString("name");
            }
 
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT order_status FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return json(false, "Bill #" + billId + " not found");
                String os = nvl(rs.getString("order_status"), "");
                if ("CANCELLED".equalsIgnoreCase(os)) return json(false, "Cannot reassign cancelled order");
                if ("DELIVERED".equalsIgnoreCase(os))  return json(false, "Cannot reassign delivered order");
            }
 
            int oldStaffId = 0;
            if (!isEmpty(oldStaffIdStr)) {
                try { oldStaffId = Integer.parseInt(oldStaffIdStr.trim()); } catch (Exception ignored) {}
            }
            if (oldStaffId == 0) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT delivery_staff_id FROM delivery_assignments WHERE order_id=?")) {
                    ps.setInt(1, billId);
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) oldStaffId = rs.getInt("delivery_staff_id");
                }
            }
 
            // Delete old assignment, insert fresh for new staff
            try (PreparedStatement ps = conn.prepareStatement(
                    "DELETE FROM delivery_assignments WHERE order_id=?")) {
                ps.setInt(1, billId);
                ps.executeUpdate();
            }
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO delivery_assignments " +
                    "(order_id, delivery_staff_id, delivery_status, assigned_by) VALUES (?, ?, 'ASSIGNED', ?)")) {
                ps.setInt(1, billId);
                ps.setInt(2, newStaffId);
                ps.setInt(3, assignedBy);
                ps.executeUpdate();
            }
 
            if (oldStaffId > 0 && oldStaffId != newStaffId) {
                insertDeliveryNotif(conn, oldStaffId,
                    "Order Reassigned",
                    "Order #" + billId + " has been reassigned to another partner. No further action needed.",
                    "ORDER_REASSIGNED");
            }
 
            insertDeliveryNotif(conn, newStaffId,
                "New Order Assigned",
                "Order #" + billId + " has been assigned to you. Please pick it up at the earliest.",
                "NEW_ASSIGNMENT");
 
            notifyCustomerByBill(conn, billId,
                "Delivery Partner Updated",
                "Your order #" + billId + " has a new delivery partner: " + newName + ". They will contact you shortly.",
                "ORDER_UPDATE");
 
            // Auto-approve related helpdesk ticket
            try (PreparedStatement updateTicket = conn.prepareStatement(
                    "UPDATE helpdesk_tickets SET status='APPROVED', " +
                    "admin_reply='Order reassigned to a new delivery partner.', " +
                    "replied_at=NOW() " +
                    "WHERE order_id=? AND status='OPEN'")) {
                updateTicket.setInt(1, billId);
                updateTicket.executeUpdate();
            } catch (Exception ignored) {}
 
            return json(true, "Order #" + billId + " reassigned to " + newName);
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid ID");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       5. GET ONLINE STAFF LIST
    ═══════════════════════════════════════════════ */
    private String handleGetStaff(HttpServletRequest req) {
        String billIdStr = req.getParameter("billId");
 
        try (Connection conn = DBConnection.getConnection()) {
            int excludeId = 0;
            if (!isEmpty(billIdStr)) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT delivery_staff_id FROM delivery_assignments WHERE order_id=?")) {
                    ps.setInt(1, Integer.parseInt(billIdStr.trim()));
                    ResultSet rs = ps.executeQuery();
                    if (rs.next()) excludeId = rs.getInt("delivery_staff_id");
                } catch (Exception ignored) {}
            }
 
            String sql = excludeId > 0
                ? "SELECT id, CONCAT(first_name,' ',COALESCE(last_name,'')) AS name, phone " +
                  "FROM users WHERE status = 'ONLINE' " +
                  "AND role='delivery_staff' AND id != ? ORDER BY first_name"
                : "SELECT id, CONCAT(first_name,' ',COALESCE(last_name,'')) AS name, phone " +
                  "FROM users WHERE status = 'ONLINE' " +
                  "AND role='delivery_staff' ORDER BY first_name";
 
            StringBuilder sb = new StringBuilder("{\"success\":true,\"staff\":[");
            boolean first = true;
 
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                if (excludeId > 0) ps.setInt(1, excludeId);
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        if (!first) sb.append(',');
                        first = false;
                        sb.append("{\"id\":").append(rs.getInt("id"))
                          .append(",\"name\":\"").append(escJ(rs.getString("name"))).append("\"")
                          .append(",\"phone\":\"").append(escJ(nvl(rs.getString("phone"), ""))).append("\"}");
                    }
                }
            }
            sb.append("]}");
            return sb.toString();
 
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       6. NOTIFY CUSTOMER
    ═══════════════════════════════════════════════ */
    private String handleNotifyCustomer(HttpServletRequest req) {
        String customerIdStr = req.getParameter("customerId");
        String billIdStr     = req.getParameter("billId");
        String message       = req.getParameter("message");
 
        if (isEmpty(customerIdStr)) return json(false, "customerId is required");
        if (isEmpty(message))       return json(false, "message cannot be empty");
 
        try (Connection conn = DBConnection.getConnection()) {
            int custId = Integer.parseInt(customerIdStr.trim());
            String title = isEmpty(billIdStr)
                ? "Message from Support"
                : "Update on Order #" + billIdStr;
 
            insertCustomerNotif(conn, custId, title, message.trim(), "SUPPORT_MESSAGE");
            return json(true, "Notification sent to customer");
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid customerId");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       7. NOTIFY DELIVERY STAFF
    ═══════════════════════════════════════════════ */
    private String handleNotifyDelivery(HttpServletRequest req) {
        String staffIdStr = req.getParameter("staffId");
        String billIdStr  = req.getParameter("billId");
        String message    = req.getParameter("message");
 
        if (isEmpty(staffIdStr)) return json(false, "staffId is required");
        if (isEmpty(message))    return json(false, "message cannot be empty");
 
        try (Connection conn = DBConnection.getConnection()) {
            int staffId = Integer.parseInt(staffIdStr.trim());
            String title = isEmpty(billIdStr)
                ? "Message from Support"
                : "Update on Order #" + billIdStr;
 
            insertDeliveryNotif(conn, staffId, title, message.trim(), "SUPPORT_MESSAGE");
            return json(true, "Notification sent to delivery staff");
 
        } catch (NumberFormatException e) {
            return json(false, "Invalid staffId");
        } catch (Exception e) {
            return json(false, "DB error: " + e.getMessage());
        }
    }
 
    /* ═══════════════════════════════════════════════
       8. OPEN TICKET COUNT (for dashboard badge)
    ═══════════════════════════════════════════════ */
    private String handleOpenCount(HttpServletRequest req) {
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null)
            return "{\"count\":0}";
 
        try (Connection conn = DBConnection.getConnection()) {
            int count = 0;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT COUNT(*) FROM helpdesk_tickets WHERE status = 'OPEN'")) {
                ResultSet rs = ps.executeQuery();
                if (rs.next()) count = rs.getInt(1);
            }
            return "{\"count\":" + count + "}";
        } catch (Exception e) {
            return "{\"count\":0}";
        }
    }
 
    /* ═══════════════════════════════════════════════
       HELPERS
    ═══════════════════════════════════════════════ */
 
    private void exec(Connection conn, String sql, int param) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, param);
            ps.executeUpdate();
        }
    }
 
    private void notifyCustomerByBill(Connection conn, int billId,
            String title, String msg, String type) {
        try {
            int custId;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT customer_id FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return;
                custId = rs.getInt("customer_id");
            }
            insertCustomerNotif(conn, custId, title, msg, type);
        } catch (Exception ignored) {}
    }
 
    private void notifyCustomerDirect(Connection conn, int custId,
            String title, String msg, String type) {
        try { insertCustomerNotif(conn, custId, title, msg, type); }
        catch (Exception ignored) {}
    }
 
    private void removeDeliveryAssignment(Connection conn, int billId,
            String title, String msg, String type) {
        try {
            int staffId;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT delivery_staff_id FROM delivery_assignments WHERE order_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return;
                staffId = rs.getInt("delivery_staff_id");
            }
            insertDeliveryNotif(conn, staffId, title, msg, type);
            try (PreparedStatement ps = conn.prepareStatement(
                    "DELETE FROM delivery_assignments WHERE order_id=?")) {
                ps.setInt(1, billId);
                ps.executeUpdate();
            }
        } catch (Exception ignored) {}
    }
 
    private void notifyDeliveryByBill(Connection conn, int billId,
            String title, String msg, String type) {
        try {
            int staffId;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT delivery_staff_id FROM delivery_assignments WHERE order_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (!rs.next()) return;
                staffId = rs.getInt("delivery_staff_id");
            }
            insertDeliveryNotif(conn, staffId, title, msg, type);
        } catch (Exception ignored) {}
    }
 
    /** Insert into customer_notifications */
    private void insertCustomerNotif(Connection conn, int userId,
            String title, String message, String type) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO customer_notifications (user_id,title,message,type,is_read) VALUES (?,?,?,?,0)")) {
            ps.setInt(1, userId);
            ps.setString(2, title);
            ps.setString(3, message);
            ps.setString(4, type);
            ps.executeUpdate();
        } catch (SQLException e) {
            if (!e.getMessage().toLowerCase().contains("doesn't exist")) throw e;
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO customer_notifications (user_id,title,message,type,is_read) VALUES (?,?,?,?,0)")) {
                ps.setInt(1, userId); ps.setString(2, title);
                ps.setString(3, message); ps.setString(4, type);
                ps.executeUpdate();
            } catch (SQLException e2) {
                if (!e2.getMessage().toLowerCase().contains("doesn't exist")) throw e2;
            }
        }
    }
 
    /** Insert into delivery_notifications */
    private void insertDeliveryNotif(Connection conn, int userId,
            String title, String message, String type) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO delivery_notifications (user_id,title,message,type,is_read) VALUES (?,?,?,?,0)")) {
            ps.setInt(1, userId);
            ps.setString(2, title);
            ps.setString(3, message);
            ps.setString(4, type);
            ps.executeUpdate();
        } catch (SQLException e) {
            if (!e.getMessage().toLowerCase().contains("doesn't exist")) throw e;
        }
    }
 
    private String json(boolean ok, String msg) {
        return "{\"success\":" + ok + ",\"message\":\"" + escJ(msg) + "\"}";
    }
 
    private String escJ(String s) {
        if (s == null) return "";
        return s.replace("\\","\\\\").replace("\"","\\\"")
                .replace("\n","\\n").replace("\r","\\r").replace("\t","\\t");
    }
 
    private boolean isEmpty(String s) { return s == null || s.trim().isEmpty(); }
    private String  nvl(String s, String def) { return (s == null || s.isEmpty()) ? def : s; }
    private BigDecimal nvlBD(BigDecimal v) { return v == null ? BigDecimal.ZERO : v; }
}
 