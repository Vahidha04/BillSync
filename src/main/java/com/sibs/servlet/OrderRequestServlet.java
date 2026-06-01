package com.sibs.servlet;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.sql.*;
import java.util.*;
import java.util.Base64;

import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;

public class OrderRequestServlet extends HttpServlet {

    private static final String RZP_KEY_ID         = "rzp_test_SfesgPlqWQ3fr2";
    private static final String RZP_KEY_SECRET      = "9OhUePVDI1GQGkfuR3jgWagN";
    private static final String ORDER_REQUESTS_PAGE = "orderRequest.jsp";

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        String action = req.getParameter("action");
        System.out.println("=== ORDER REQUEST HIT === action=" + action);
        HttpSession session = req.getSession(false);

        if ("initiateRefund".equals(action)) {
            resp.setContentType("application/json;charset=UTF-8");
            resp.setCharacterEncoding("UTF-8");
            safeHandleInitiateRefund(req, resp, session);
            return;
        }

        if (action == null) action = "";
        switch (action) {
            case "cancel"                 -> handleCancel(req, resp, session);
            case "submit"                 -> handleSubmitRequest(req, resp, session);
            case "resolve"                -> handleResolve(req, resp, session);
            case "dispatchReplacement"    -> handleDispatchReplacement(req, resp, session);
            case "assignReplacementStaff" -> handleAssignReplacementStaff(req, resp, session);
            default                       -> resp.sendRedirect("myOrders.jsp");
        }
    }

    // =========================================================================
    // CUSTOMER: Cancel an order
    // =========================================================================
    private void handleCancel(HttpServletRequest req, HttpServletResponse resp,
            HttpSession session) throws IOException {

        if (session == null) { resp.sendRedirect("login.jsp"); return; }
        Integer customerId = (Integer) session.getAttribute("customerId");
        if (customerId == null) { resp.sendRedirect("login.jsp"); return; }

        int billId;
        try {
            billId = Integer.parseInt(req.getParameter("orderId"));
        } catch (Exception e) {
            flashError(session, "Invalid order ID.");
            resp.sendRedirect("myOrders.jsp");
            return;
        }

        String reason     = req.getParameter("reason");
        String refundDest = req.getParameter("refundDestination");
        if (refundDest == null || refundDest.isBlank()) refundDest = "bank";

        try (Connection conn = DBConnection.getConnection()) {

            String checkSql =
                "SELECT order_status, payment_method, customer_id " +
                "FROM bills WHERE bill_id=? AND customer_id=?";

            String orderStatus, paymentMethod;

            try (PreparedStatement ps = conn.prepareStatement(checkSql)) {
                ps.setInt(1, billId); ps.setInt(2, customerId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        flashError(session, "Order not found.");
                        resp.sendRedirect("myOrders.jsp"); return;
                    }
                    orderStatus   = rs.getString("order_status");
                    paymentMethod = rs.getString("payment_method");
                }
            }

            if ("DELIVERED".equalsIgnoreCase(orderStatus)) {
                flashError(session, "Cannot cancel a delivered order. Use Refund/Replacement instead.");
                resp.sendRedirect("myOrders.jsp"); return;
            }
            if ("CANCELLED".equalsIgnoreCase(orderStatus)) {
                flashError(session, "This order is already cancelled.");
                resp.sendRedirect("myOrders.jsp"); return;
            }
            if ("CANCEL_REQUESTED".equalsIgnoreCase(orderStatus)) {
                flashError(session, "A cancellation request is already pending for this order.");
                resp.sendRedirect("myOrders.jsp"); return;
            }

            boolean alreadyPending = false;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT 1 FROM order_requests " +
                    "WHERE order_id=? AND request_type='CANCEL' AND status='PENDING'")) {
                ps.setInt(1, billId);
                try (ResultSet rs = ps.executeQuery()) {
                    alreadyPending = rs.next();
                }
            }
            if (alreadyPending) {
                flashError(session, "A cancellation request is already pending review.");
                resp.sendRedirect("myOrders.jsp"); return;
            }

            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE bills SET order_status='CANCEL_REQUESTED' WHERE bill_id=?")) {
                ps.setInt(1, billId); ps.executeUpdate();
            }

            updateDeliveryAssignment(conn, billId, "CANCEL_REQUESTED",
                "Customer requested cancellation — awaiting staff approval");

            insertOrderRequest(conn, billId, customerId, "CANCEL", reason, "PENDING", refundDest);

            String payLabel = "COD".equalsIgnoreCase(paymentMethod)
                           || "Cash".equalsIgnoreCase(paymentMethod)
                           || "Cash on Delivery".equalsIgnoreCase(paymentMethod)
                ? "No payment was made — your order will be cancelled once approved."
                : "If approved, your refund will be processed to your chosen method.";

            flashSuccess(session, "Cancellation request submitted! Our team will review it shortly. " + payLabel);

            // ── Notify customer ──────────────────────────────────────────
            com.sibs.dao.CustomerNotificationHelper.send(customerId,
                "Cancellation Requested — Order #" + billId,
                "Your cancellation request for order #" + billId +
                " has been submitted. Our team will review it shortly.",
                "CANCEL_REQUESTED");

        } catch (Exception e) {
            e.printStackTrace();
            flashError(session, "Unexpected error: " + e.getMessage());
        }
        resp.sendRedirect("myOrders.jsp");
    }

    // =========================================================================
    // STAFF: Assign replacement delivery staff
    // =========================================================================
    private void handleAssignReplacementStaff(HttpServletRequest req,
            HttpServletResponse resp, HttpSession session) throws IOException {
        if (!isStaff(session)) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
        }
        int billId          = Integer.parseInt(req.getParameter("billId"));
        int deliveryStaffId = Integer.parseInt(req.getParameter("deliveryStaffId"));

        try (Connection conn = DBConnection.getConnection()) {
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE delivery_assignments " +
                    "SET delivery_staff_id=?, delivery_status='ASSIGNED', assigned_at=NOW() " +
                    "WHERE order_id=? AND delivery_status='PENDING_ASSIGNMENT'")) {
                ps.setInt(1, deliveryStaffId);
                ps.setInt(2, billId);
                ps.executeUpdate();
            }
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE bills SET order_status='REPLACEMENT_DISPATCHED' WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ps.executeUpdate();
            }

            // ── Notify customer ──────────────────────────────────────────
            com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                "Replacement Dispatched — Order #" + billId,
                "Your replacement for order #" + billId +
                " has been dispatched. A delivery partner will reach you shortly.",
                "REPLACEMENT_DISPATCHED");

            flashSuccess(session, "Replacement delivery assigned ✅");
        } catch (Exception e) {
            e.printStackTrace();
            flashError(session, "Failed to assign: " + e.getMessage());
        }
        resp.sendRedirect(ORDER_REQUESTS_PAGE);
    }

    // =========================================================================
    // CUSTOMER: Submit REFUND or REPLACEMENT request
    // =========================================================================
    private void handleSubmitRequest(HttpServletRequest req, HttpServletResponse resp,
                                      HttpSession session) throws IOException {
        Integer customerId = (Integer) session.getAttribute("customerId");
        if (customerId == null) { resp.sendRedirect("login.jsp"); return; }

        int    billId      = Integer.parseInt(req.getParameter("orderId"));
        String requestType = req.getParameter("requestType");
        String reason      = req.getParameter("reason");
        String refundDest  = req.getParameter("refundDestination");
        if (refundDest == null || refundDest.isBlank()) refundDest = "bank";

        try (Connection conn = DBConnection.getConnection()) {
            String orderStatus;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT order_status FROM bills WHERE bill_id=? AND customer_id=?")) {
                ps.setInt(1, billId); ps.setInt(2, customerId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        flashError(session, "Order not found.");
                        resp.sendRedirect("myOrders.jsp"); return;
                    }
                    orderStatus = rs.getString("order_status");
                }
            }

            if (!"DELIVERED".equalsIgnoreCase(orderStatus)) {
                flashError(session, "Refund/Replacement can only be requested for delivered orders.");
                resp.sendRedirect("myOrders.jsp"); return;
            }

            String newStatus = "REFUND".equalsIgnoreCase(requestType)
                               ? "REFUND_REQUESTED" : "REPLACEMENT_REQUESTED";
            updateBillOrderStatus(conn, billId, newStatus);

            String dbType = "REPLACEMENT".equalsIgnoreCase(requestType) ? "REPLACE" : requestType;
            insertOrderRequest(conn, billId, customerId, dbType, reason, "PENDING", refundDest);

            String label = "REFUND".equalsIgnoreCase(requestType) ? "Refund" : "Replacement";
            flashSuccess(session, label + " request submitted successfully! " +
                "Our team will review within 24 hours.");

            // ── Notify customer ──────────────────────────────────────────
            com.sibs.dao.CustomerNotificationHelper.send(customerId,
                label + " Requested — Order #" + billId,
                "Your " + label.toLowerCase() + " request for order #" + billId +
                " has been submitted. Our team will review within 24 hours.",
                requestType.toUpperCase() + "_REQUESTED");

        } catch (Exception e) {
            e.printStackTrace();
            flashError(session, "Error submitting request: " + e.getMessage());
        }
        resp.sendRedirect("myOrders.jsp");
    }

    // =========================================================================
    // STAFF: Resolve a request (approve/reject)
    // =========================================================================
    private void handleResolve(HttpServletRequest req, HttpServletResponse resp,
            HttpSession session) throws IOException {
        if (!isStaff(session)) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN); return;
        }

        String reqIdStr        = req.getParameter("requestId");
        String resolution      = req.getParameter("resolution");
        String remarks         = req.getParameter("adminRemarks");
        String staffRefundDest = req.getParameter("staffRefundDest");

        System.out.println("=== handleResolve === requestId=" + reqIdStr
            + " resolution=" + resolution
            + " staffRefundDest=" + staffRefundDest);

        if (reqIdStr == null || reqIdStr.isBlank()) {
            flashError(session, "ERROR: requestId is null or blank");
            resp.sendRedirect(ORDER_REQUESTS_PAGE); return;
        }

        int requestId;
        try {
            requestId = Integer.parseInt(reqIdStr.trim());
        } catch (NumberFormatException e) {
            flashError(session, "ERROR: requestId not a number: " + reqIdStr);
            resp.sendRedirect(ORDER_REQUESTS_PAGE); return;
        }

        try (Connection conn = DBConnection.getConnection()) {

            int    billId  = 0;
            String reqType = null;

            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT order_id, request_type FROM order_requests WHERE request_id=?")) {
                ps.setInt(1, requestId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        billId  = rs.getInt("order_id");
                        reqType = rs.getString("request_type");
                    } else {
                        flashError(session, "No request found for request_id=" + requestId);
                        resp.sendRedirect(ORDER_REQUESTS_PAGE); return;
                    }
                }
            }

            if (billId == 0) {
                flashError(session, "ERROR: billId is 0 for request_id=" + requestId);
                resp.sendRedirect(ORDER_REQUESTS_PAGE); return;
            }

            if (staffRefundDest != null && !staffRefundDest.isBlank()
                    && "CANCEL".equals(reqType) && "APPROVED".equals(resolution)) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE order_requests SET refund_destination=? WHERE request_id=?")) {
                    ps.setString(1, staffRefundDest);
                    ps.setInt(2, requestId);
                    ps.executeUpdate();
                }
            }

            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE order_requests SET status=?, admin_remarks=?, resolved_at=NOW() " +
                    "WHERE request_id=?")) {
                ps.setString(1, resolution);
                ps.setString(2, remarks);
                ps.setInt(3, requestId);
                ps.executeUpdate();
            }

            if ("APPROVED".equals(resolution) && "CANCEL".equals(reqType)) {
                try {
                    handleCancelApproval(conn, session, billId, requestId, remarks);
                } catch (Exception e) {
                    e.printStackTrace();
                    flashError(session, "Cancel approval error: " + e.getMessage());
                }

            } else if ("REJECTED".equals(resolution) && "CANCEL".equals(reqType)) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE bills b SET b.order_status = " +
                        "  CASE WHEN EXISTS (" +
                        "    SELECT 1 FROM delivery_assignments da " +
                        "    WHERE da.order_id=b.bill_id " +
                        "    AND da.delivery_status NOT IN ('CANCELLED','DELIVERED','FAILED_ATTEMPT')" +
                        "  ) THEN 'OUT_FOR_DELIVERY' ELSE 'CONFIRMED' END " +
                        "WHERE b.bill_id=? AND b.order_status='CANCEL_REQUESTED'")) {
                    ps.setInt(1, billId); ps.executeUpdate();
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE delivery_assignments " +
                        "SET delivery_status='OUT_FOR_DELIVERY', " +
                        "    delivery_notes=CONCAT(COALESCE(delivery_notes,''),' | Cancellation rejected — continue delivery') " +
                        "WHERE order_id=? AND delivery_status='CANCEL_REQUESTED'")) {
                    ps.setInt(1, billId); ps.executeUpdate();
                }

                // ── Notify customer — cancellation rejected ──────────────
                com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                    "Cancellation Request Rejected — Order #" + billId,
                    "Your cancellation request for order #" + billId +
                    " was not approved. Your order will continue to be delivered." +
                    (remarks != null && !remarks.isBlank() ? " Note: " + remarks : ""),
                    "CANCEL_REJECTED");

                flashSuccess(session, "Cancellation rejected — order restored to active status.");

            } else if ("APPROVED".equals(resolution) && "REPLACE".equals(reqType)) {
                updateBillOrderStatus(conn, billId, "REPLACEMENT_REQUESTED");

                // ── Notify customer — replacement approved ───────────────
                com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                    "Replacement Approved — Order #" + billId,
                    "Your replacement request for order #" + billId +
                    " has been approved. A replacement will be dispatched shortly.",
                    "REPLACEMENT_APPROVED");

                flashSuccess(session, "Replacement approved — assign delivery staff to dispatch.");

            } else if ("APPROVED".equals(resolution) && "REFUND".equals(reqType)) {
                try {
                    handleRefundApproval(conn, session, billId, requestId, remarks);
                } catch (Exception e) {
                    e.printStackTrace();
                    flashError(session, "Refund approval error: " + e.getMessage());
                }

            } else {
                // ── Notify for any other resolution ──────────────────────
                com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                    "Request #" + requestId + " " + resolution,
                    "Your request #" + requestId + " for order #" + billId +
                    " has been marked as " + resolution.toLowerCase() + "." +
                    (remarks != null && !remarks.isBlank() ? " Note: " + remarks : ""),
                    resolution);

                flashSuccess(session, "Request #" + requestId + " marked as " + resolution + ".");
            }

        } catch (Exception e) {
            e.printStackTrace();
            flashError(session, "DB error: " + e.getClass().getSimpleName() + ": " + e.getMessage());
        }

        String xhr = req.getHeader("X-Requested-With");
        if ("XMLHttpRequest".equals(xhr)) {
            resp.setContentType("application/json;charset=UTF-8");
            String msg = (String) session.getAttribute("requestSuccess");
            String err = (String) session.getAttribute("requestError");
            if (err != null) {
                resp.getWriter().print("{\"success\":false,\"error\":" + jsonEscape(err) + "}");
            } else {
                resp.getWriter().print("{\"success\":true,\"message\":" + jsonEscape(msg != null ? msg : "Done") + "}");
            }
        } else {
            resp.sendRedirect(ORDER_REQUESTS_PAGE);
        }
    }

    // =========================================================================
    // STAFF: Cancel approval helper
    // =========================================================================
    private void handleCancelApproval(Connection conn, HttpSession session,
            int billId, int requestId, String remarks) throws Exception {

        System.out.println("[handleCancelApproval] billId=" + billId + " requestId=" + requestId);

        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT payment_status, payment_method, razorpay_payment_id, " +
                "total_amount, delivery_charge, customer_id FROM bills WHERE bill_id=?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    flashError(session, "Bill #" + billId + " not found.");
                    return;
                }
                String payStatus  = rs.getString("payment_status");
                String payMethod  = rs.getString("payment_method");
                String rzpId      = rs.getString("razorpay_payment_id");
                double grandTotal = rs.getDouble("total_amount") + rs.getDouble("delivery_charge");
                int    custId     = rs.getInt("customer_id");

                String refDest = getRefundDestination(conn, requestId);

                restoreStock(conn, billId);
                updateDeliveryAssignment(conn, billId, "CANCELLED",
                    "Cancellation approved by staff" +
                    (remarks != null && !remarks.isBlank() ? ": " + remarks : ""));
                freeDeliveryStaff(conn, billId);

                if (isCODMethod(payMethod)) {
                    updateBillStatus(conn, billId, "CANCELLED", payStatus);

                    // ── Notify customer — COD cancel ─────────────────────
                    com.sibs.dao.CustomerNotificationHelper.send(custId,
                        "Order #" + billId + " Cancelled",
                        "Your order #" + billId + " has been cancelled. " +
                        "No payment was made so no refund is needed.",
                        "ORDER_CANCELLED");

                    flashSuccess(session, "Cancellation approved — COD order cancelled, no payment to refund.");

                } else if (rzpId != null && !rzpId.isBlank() && !rzpId.startsWith("COD_")) {
                    if ("wallet".equalsIgnoreCase(refDest)) {
                        creditWallet(conn, billId, grandTotal,
                            "Cancellation refund for order #" + billId, "CANCELLED");
                        sendRefundEmail(conn, custId, billId, grandTotal, "wallet");

                        // ── Notify customer — wallet refund ──────────────
                        com.sibs.dao.CustomerNotificationHelper.send(custId,
                            "Order #" + billId + " Cancelled — Refund Credited 💳",
                            "Your order #" + billId + " has been cancelled. " +
                            "₹" + String.format("%.2f", grandTotal) +
                            " has been credited to your store wallet instantly.",
                            "REFUND_CREDITED");

                        flashSuccess(session, "Approved — ₹" +
                            String.format("%.2f", grandTotal) + " credited to customer wallet.");
                    } else {
                        String refErr = tryRazorpayRefund(rzpId, grandTotal,
                            "Staff approved cancel #" + billId);
                        if (refErr == null) {
                            updateBillStatus(conn, billId, "CANCELLED", "REFUNDED");
                            sendRefundEmail(conn, custId, billId, grandTotal, "bank");

                            // ── Notify customer — bank refund ────────────
                            com.sibs.dao.CustomerNotificationHelper.send(custId,
                                "Order #" + billId + " Cancelled — Refund Initiated 🏦",
                                "Your order #" + billId + " has been cancelled. " +
                                "A bank refund of ₹" + String.format("%.2f", grandTotal) +
                                " has been initiated and will reflect in 3–7 business days.",
                                "REFUND_INITIATED");

                            flashSuccess(session, "Approved — bank refund of ₹" +
                                String.format("%.2f", grandTotal) + " initiated (3–7 business days).");
                        } else {
                            updateBillStatus(conn, billId, "CANCELLED", "REFUND_PENDING");
                            storeRefundPending(conn, billId, grandTotal, "bank", rzpId);

                            // ── Notify customer — refund pending ─────────
                            com.sibs.dao.CustomerNotificationHelper.send(custId,
                                "Order #" + billId + " Cancelled — Refund Pending ⏳",
                                "Your order #" + billId + " has been cancelled. " +
                                "Your refund of ₹" + String.format("%.2f", grandTotal) +
                                " is being processed and will reflect within 5–7 business days.",
                                "REFUND_PENDING");

                            flashSuccess(session, "Approved — refund of ₹" +
                                String.format("%.2f", grandTotal) +
                                " stored as pending (process manually). Razorpay: " + refErr);
                        }
                    }
                } else {
                    updateBillStatus(conn, billId, "CANCELLED", payStatus);

                    // ── Notify customer — unpaid cancel ──────────────────
                    com.sibs.dao.CustomerNotificationHelper.send(custId,
                        "Order #" + billId + " Cancelled",
                        "Your order #" + billId + " has been cancelled successfully.",
                        "ORDER_CANCELLED");

                    flashSuccess(session, "Cancellation approved.");
                }
            }
        }
    }

    private boolean isCODMethod(String payMethod) {
        if (payMethod == null) return false;
        String pm = payMethod.trim().toLowerCase();
        return pm.equals("cod") || pm.equals("cash") ||
               pm.equals("cash on delivery") || pm.equals("online_cod");
    }

    private void freeDeliveryStaff(Connection conn, int billId) {
        try {
            int staffId = 0;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT delivery_staff_id FROM delivery_assignments " +
                    "WHERE order_id=? " +
                    "AND delivery_status NOT IN ('DELIVERED','FAILED_ATTEMPT') LIMIT 1")) {
                ps.setInt(1, billId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) staffId = rs.getInt(1);
                }
            }
            if (staffId == 0) return;

            int otherActive = 0;
            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT COUNT(*) FROM delivery_assignments " +
                    "WHERE delivery_staff_id=? AND order_id!=? " +
                    "AND delivery_status NOT IN ('DELIVERED','CANCELLED','FAILED_ATTEMPT')")) {
                ps.setInt(1, staffId); ps.setInt(2, billId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) otherActive = rs.getInt(1);
                }
            }

            if (otherActive == 0) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE users SET status='ONLINE', is_online=1 " +
                        "WHERE id=? AND status NOT IN ('OFFLINE','BREAK','INACTIVE','PENDING')")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }
            }
        } catch (Exception e) {
            System.err.println("[freeDeliveryStaff] " + e.getMessage());
        }
    }

    // =========================================================================
    // STAFF: Refund approval helper
    // =========================================================================
    private void handleRefundApproval(Connection conn, HttpSession session,
                                       int billId, int requestId, String remarks) throws Exception {
        String[] info = getRefundInfo(conn, billId);
        String rzpId     = info[0];
        double amount    = Double.parseDouble(info[1]);
        String payMethod = info[2];
        int    custId    = Integer.parseInt(info[3]);
        String refDest   = getRefundDestination(conn, requestId);

        if ("wallet".equalsIgnoreCase(refDest) || !isRealOnlinePayment("PAID", payMethod, rzpId)) {
            creditWallet(conn, billId, amount,
                remarks != null ? remarks : "Staff approved refund", "REFUNDED");
            sendRefundEmail(conn, custId, billId, amount, "wallet");

            // ── Notify customer — wallet refund ──────────────────────────
            com.sibs.dao.CustomerNotificationHelper.send(custId,
                "Refund Approved — Order #" + billId + " 💳",
                "Your refund of ₹" + String.format("%.2f", amount) +
                " for order #" + billId + " has been credited to your store wallet.",
                "REFUND_CREDITED");

            flashSuccess(session, "Refund of ₹" + String.format("%.2f", amount) +
                " credited to customer wallet.");
        } else {
            String refErr = tryRazorpayRefund(rzpId, amount,
                "Staff refund for order #" + billId +
                (remarks != null ? ": " + remarks : ""));
            if (refErr == null) {
                updateBillStatus(conn, billId, "REFUNDED", "REFUNDED");
                sendRefundEmail(conn, custId, billId, amount, "bank");

                // ── Notify customer — bank refund ────────────────────────
                com.sibs.dao.CustomerNotificationHelper.send(custId,
                    "Refund Initiated — Order #" + billId + " 🏦",
                    "Your refund of ₹" + String.format("%.2f", amount) +
                    " for order #" + billId +
                    " has been initiated to your bank (3–7 business days).",
                    "REFUND_INITIATED");

                flashSuccess(session, "Refund of ₹" + String.format("%.2f", amount) + " initiated via Razorpay.");
            } else {
                updateBillStatus(conn, billId, "REFUND_PENDING", "REFUND_PENDING");
                storeRefundPending(conn, billId, amount, "bank", rzpId);

                // ── Notify customer — refund pending ─────────────────────
                com.sibs.dao.CustomerNotificationHelper.send(custId,
                    "Refund Pending — Order #" + billId + " ⏳",
                    "Your refund of ₹" + String.format("%.2f", amount) +
                    " for order #" + billId +
                    " is being processed and will reflect within 5–7 business days.",
                    "REFUND_PENDING");

                System.err.println("[StaffRefund] Razorpay failed (stored pending): " + refErr);
                flashSuccess(session, "Refund of ₹" + String.format("%.2f", amount) +
                    " recorded as pending — will be processed within 5–7 business days.");
            }
        }
    }

    // =========================================================================
    // STAFF: Initiate refund via AJAX
    // =========================================================================
    private void safeHandleInitiateRefund(HttpServletRequest req, HttpServletResponse resp,
                                           HttpSession session) {
        PrintWriter out = null;
        try { out = resp.getWriter(); } catch (IOException e) { return; }
        try { handleInitiateRefund(req, out, session); }
        catch (Throwable t) {
            t.printStackTrace();
            try { out.print("{\"success\":false,\"error\":\"Internal server error: "
                + jsonEscape(t.getMessage()) + "\"}"); } catch (Exception ignored) {}
        } finally {
            try { out.flush(); } catch (Exception ignored) {}
        }
    }

    // =========================================================================
    // STAFF: Core refund AJAX logic
    // =========================================================================
    private void handleInitiateRefund(HttpServletRequest req, PrintWriter out,
            HttpSession session) throws Exception {

        if (!isStaff(session)) {
            out.print("{\"success\":false,\"error\":\"Access denied. Staff login required.\"}");
            return;
        }

        String reqIdStr  = req.getParameter("requestId");
        String billIdStr = req.getParameter("billId");
        String mode      = req.getParameter("refundMode");
        String rzpPayId  = req.getParameter("rzpPayId");
        String remarks   = req.getParameter("remarks");
        String amtStr    = req.getParameter("amount");

        if (reqIdStr == null || billIdStr == null || mode == null
                || reqIdStr.isBlank() || billIdStr.isBlank() || mode.isBlank()) {
            out.print("{\"success\":false,\"error\":\"Missing required parameters.\"}");
            return;
        }

        int requestId, billId;
        double amount;
        try {
            requestId = Integer.parseInt(reqIdStr.trim());
            billId    = Integer.parseInt(billIdStr.trim());
            amount    = (amtStr != null && !amtStr.isBlank()) ? Double.parseDouble(amtStr.trim()) : 0.0;
        } catch (NumberFormatException e) {
            out.print("{\"success\":false,\"error\":\"Invalid numeric parameter.\"}");
            return;
        }

        if (rzpPayId == null) rzpPayId = "";
        if (remarks  == null) remarks  = "";

        try (Connection conn = DBConnection.getConnection()) {

            try (PreparedStatement ps = conn.prepareStatement(
                    "SELECT status FROM order_requests WHERE request_id=?")) {
                ps.setInt(1, requestId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        out.print("{\"success\":false,\"error\":\"Request #" + requestId + " not found.\"}");
                        return;
                    }
                    String currentStatus = rs.getString("status");
                    if (!"PENDING".equalsIgnoreCase(currentStatus)) {
                        out.print("{\"success\":false,\"error\":\"Request is already "
                            + jsonEscape(currentStatus) + ".\"}");
                        return;
                    }
                }
            }

            if (amount <= 0) {
                String[] info = getRefundInfo(conn, billId);
                try { amount = Double.parseDouble(info[1]); } catch (Exception ignored) {}
            }
            if (amount <= 0) {
                out.print("{\"success\":false,\"error\":\"Could not determine refund amount.\"}");
                return;
            }

            final double refundAmount = amount;
            String[] info    = getRefundInfo(conn, billId);
            int      custId  = Integer.parseInt(info[3]);
            String custEmail = getCustomerEmail(conn, custId);
            String custName  = getCustomerName(conn, custId);
            String warningMsg = null;

            if ("wallet".equalsIgnoreCase(mode)) {
                creditWallet(conn, billId, refundAmount,
                    remarks.isBlank() ? "Wallet refund by staff" : remarks, "REFUNDED");
                finaliseRequest(conn, requestId, billId, "Wallet credit. " + remarks, "REFUNDED");
                if (custEmail != null)
                    tryEmail(() -> EmailService.sendRefundNotice(custEmail, custName, billId, refundAmount, "wallet"));

                // ── Notify customer — wallet refund ──────────────────────
                com.sibs.dao.CustomerNotificationHelper.send(custId,
                    "Refund Credited — Order #" + billId + " 💳",
                    "₹" + String.format("%.2f", refundAmount) +
                    " has been credited to your store wallet for order #" + billId + ".",
                    "REFUND_CREDITED");

            } else {
                boolean canRefundOnline = !rzpPayId.isBlank() && !rzpPayId.startsWith("COD_");
                if (canRefundOnline) {
                    String refErr = tryRazorpayRefund(rzpPayId, refundAmount,
                        "Staff refund for order #" + billId +
                        (remarks.isBlank() ? "" : ": " + remarks));
                    if (refErr == null) {
                        finaliseRequest(conn, requestId, billId,
                            "Bank refund via Razorpay. " + remarks, "REFUNDED");
                        if (custEmail != null)
                            tryEmail(() -> EmailService.sendRefundNotice(custEmail, custName, billId, refundAmount, "bank"));

                        // ── Notify customer — bank refund ────────────────
                        com.sibs.dao.CustomerNotificationHelper.send(custId,
                            "Refund Initiated — Order #" + billId + " 🏦",
                            "Your refund of ₹" + String.format("%.2f", refundAmount) +
                            " for order #" + billId +
                            " has been initiated to your bank (3–7 business days).",
                            "REFUND_INITIATED");

                    } else {
                        storeRefundPending(conn, billId, refundAmount, "bank", rzpPayId);
                        finaliseRequest(conn, requestId, billId,
                            "Bank refund pending (Razorpay error: " + refErr + "). " + remarks, "REFUND_PENDING");

                        // ── Notify customer — refund pending ─────────────
                        com.sibs.dao.CustomerNotificationHelper.send(custId,
                            "Refund Pending — Order #" + billId + " ⏳",
                            "Your refund of ₹" + String.format("%.2f", refundAmount) +
                            " for order #" + billId +
                            " is being processed and will reflect within 5–7 business days.",
                            "REFUND_PENDING");

                        warningMsg = "Razorpay could not be reached — refund of ₹" +
                            String.format("%.2f", refundAmount) +
                            " stored as pending and will be processed within 5–7 business days.";
                    }
                } else {
                    creditWallet(conn, billId, refundAmount,
                        "Wallet credit for COD order. " + remarks, "REFUNDED");
                    finaliseRequest(conn, requestId, billId,
                        "Wallet credit (COD). " + remarks, "REFUNDED");
                    if (custEmail != null)
                        tryEmail(() -> EmailService.sendRefundNotice(custEmail, custName, billId, refundAmount, "wallet"));

                    // ── Notify customer — COD wallet credit ──────────────
                    com.sibs.dao.CustomerNotificationHelper.send(custId,
                        "Refund Credited — Order #" + billId + " 💳",
                        "₹" + String.format("%.2f", refundAmount) +
                        " has been credited to your store wallet for order #" + billId + ".",
                        "REFUND_CREDITED");

                    warningMsg = "COD order — amount credited to customer wallet instead.";
                }
            }

            StringBuilder json = new StringBuilder();
            json.append("{\"success\":true");
            json.append(",\"amount\":\"").append(String.format("%.2f", refundAmount)).append("\"");
            json.append(",\"mode\":\"").append(jsonEscape(mode)).append("\"");
            if (warningMsg != null)
                json.append(",\"warning\":\"").append(jsonEscape(warningMsg)).append("\"");
            json.append("}");
            out.print(json.toString());
        }
    }

    // =========================================================================
    // STAFF: Dispatch replacement
    // =========================================================================
    private void handleDispatchReplacement(HttpServletRequest req, HttpServletResponse resp,
                                            HttpSession session) throws IOException {
        if (!isStaff(session)) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN, "Staff access required.");
            return;
        }

        int    billId          = Integer.parseInt(req.getParameter("billId"));
        int    requestId       = Integer.parseInt(req.getParameter("requestId"));
        int    deliveryStaffId = Integer.parseInt(req.getParameter("deliveryStaffId"));
        String adminRemarks    = req.getParameter("adminRemarks");

        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                updateBillOrderStatus(conn, billId, "REPLACEMENT_DISPATCHED");

                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT product_id, quantity FROM bill_items WHERE bill_id=?")) {
                    ps.setInt(1, billId);
                    try (ResultSet rs = ps.executeQuery()) {
                        try (PreparedStatement decrPs = conn.prepareStatement(
                                "UPDATE products SET quantity = GREATEST(0, quantity - ?) WHERE id=?")) {
                            while (rs.next()) {
                                decrPs.setDouble(1, rs.getDouble("quantity"));
                                decrPs.setInt(2, rs.getInt("product_id"));
                                decrPs.executeUpdate();
                            }
                        }
                    }
                }

                String assignSql =
                    "INSERT INTO delivery_assignments " +
                    "(order_id, delivery_staff_id, assigned_by, delivery_status, delivery_notes, assigned_at) " +
                    "VALUES (?, ?, ?, 'ASSIGNED', ?, NOW())";
                try (PreparedStatement ps = conn.prepareStatement(assignSql)) {
                    ps.setInt(1, billId);
                    ps.setInt(2, deliveryStaffId);
                    Integer staffId = getStaffId(session);
                    ps.setInt(3, staffId != null ? staffId : 0);
                    ps.setString(4, "REPLACEMENT SHIPMENT: " +
                        (adminRemarks != null && !adminRemarks.isBlank() ? adminRemarks : "No notes"));
                    ps.executeUpdate();
                }

                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE order_requests " +
                        "SET status='APPROVED', admin_remarks=?, resolved_at=NOW() " +
                        "WHERE request_id=?")) {
                    ps.setString(1, "Replacement dispatched. " + (adminRemarks != null ? adminRemarks : ""));
                    ps.setInt(2, requestId);
                    ps.executeUpdate();
                }

                // ── Notify customer — replacement dispatched ─────────────
                com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                    "Replacement Dispatched — Order #" + billId + " 🚚",
                    "Your replacement for order #" + billId +
                    " has been dispatched. A delivery partner will reach you shortly.",
                    "REPLACEMENT_DISPATCHED");

                conn.commit();
                flashSuccess(session, "Replacement dispatched for Order #" + billId +
                    " — delivery partner assigned ✅");

            } catch (Exception e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        } catch (Exception e) {
            e.printStackTrace();
            flashError(session, "Failed to dispatch replacement: " + e.getMessage());
        }
        resp.sendRedirect(ORDER_REQUESTS_PAGE);
    }

    // =========================================================================
    // Razorpay refund
    // =========================================================================
    private String tryRazorpayRefund(String rzpPaymentId, double amount, String notes) {
        if (rzpPaymentId == null || rzpPaymentId.isBlank()) return "No payment ID";

        if (RZP_KEY_ID.startsWith("rzp_test_")) {
            System.out.println("[Refund] TEST MODE — simulated success for " + rzpPaymentId);
            return null;
        }

        try {
            long amountPaise = Math.round(amount * 100);
            URL url = new URL("https://api.razorpay.com/v1/payments/" + rzpPaymentId + "/refund");
            HttpURLConnection con = (HttpURLConnection) url.openConnection();
            con.setRequestMethod("POST");
            con.setDoOutput(true);
            con.setConnectTimeout(10_000);
            con.setReadTimeout(15_000);

            String auth = Base64.getEncoder().encodeToString(
                (RZP_KEY_ID + ":" + RZP_KEY_SECRET).getBytes(StandardCharsets.UTF_8));
            con.setRequestProperty("Authorization", "Basic " + auth);
            con.setRequestProperty("Content-Type", "application/json");

            String payload = "{\"amount\":" + amountPaise + "}";
            try (OutputStream os = con.getOutputStream()) {
                os.write(payload.getBytes(StandardCharsets.UTF_8));
            }

            int code = con.getResponseCode();
            InputStream is = (code < 400) ? con.getInputStream() : con.getErrorStream();
            String body = is != null ? new String(is.readAllBytes(), StandardCharsets.UTF_8) : "";

            if (code == 200) return null;
            if (body.contains("\"description\"")) {
                try {
                    int descIdx = body.indexOf("\"description\"");
                    int colon   = body.indexOf(":", descIdx) + 1;
                    String after = body.substring(colon).trim();
                    if (after.startsWith("\"")) {
                        String desc = after.substring(1);
                        int end = desc.indexOf("\"");
                        if (end > 0) return desc.substring(0, end);
                    }
                } catch (Exception ignored) {}
            }
            return "HTTP " + code;
        } catch (Exception e) {
            System.err.println("[Refund] Network error: " + e.getMessage());
            return "Network error: " + e.getMessage();
        }
    }

    private void storeRefundPending(Connection conn, int billId, double amount,
                                     String mode, String rzpPayId) {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO order_requests " +
                "(order_id, customer_id, request_type, reason, status, refund_destination, requested_at) " +
                "SELECT bill_id, customer_id, 'REFUND', " +
                "       CONCAT('AUTO_PENDING: ₹', ?, ' via ', ?, ' — rzp:', ?), " +
                "       'PENDING', ?, NOW() " +
                "FROM bills WHERE bill_id=? " +
                "AND NOT EXISTS (SELECT 1 FROM order_requests WHERE order_id=? AND status='PENDING' AND request_type='REFUND')")) {
            ps.setDouble(1, amount);
            ps.setString(2, mode);
            ps.setString(3, rzpPayId != null ? rzpPayId : "N/A");
            ps.setString(4, mode);
            ps.setInt(5, billId);
            ps.setInt(6, billId);
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[storeRefundPending] " + e.getMessage());
        }
    }

    private void creditWallet(Connection conn, int billId, double amount,
            String notes, String orderStatus) throws SQLException {

        int customerId;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT customer_id FROM bills WHERE bill_id = ?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new SQLException("Bill #" + billId + " not found.");
                customerId = rs.getInt("customer_id");
            }
        }

        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO wallet_transactions (customer_id, amount, type, remark, created_at) " +
                "VALUES (?, ?, 'CREDIT', ?, NOW())")) {
            ps.setInt(1, customerId);
            ps.setDouble(2, amount);
            ps.setString(3, notes != null && !notes.isBlank() ? notes : "Refund credit");
            ps.executeUpdate();
        }

        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO customer_wallet (customer_id, balance) VALUES (?, ?) " +
                "ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance)")) {
            ps.setInt(1, customerId);
            ps.setDouble(2, amount);
            ps.executeUpdate();
        }

        String finalStatus = (orderStatus != null && !orderStatus.isBlank()) ? orderStatus : "REFUNDED";
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status=?, payment_status='REFUNDED' WHERE bill_id=?")) {
            ps.setString(1, finalStatus);
            ps.setInt(2, billId);
            ps.executeUpdate();
        }
    }

    private void finaliseRequest(Connection conn, int requestId, int billId,
                                  String remarks, String billOrderStatus) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE order_requests " +
                "SET status='APPROVED', admin_remarks=?, resolved_at=NOW() " +
                "WHERE request_id=?")) {
            ps.setString(1, remarks);
            ps.setInt(2, requestId);
            ps.executeUpdate();
        }
        updateBillStatus(conn, billId, billOrderStatus, "REFUNDED");
    }

    private boolean isRealOnlinePayment(String payStatus, String payMethod, String rzpPayId) {
        if (rzpPayId == null || rzpPayId.isBlank() || rzpPayId.startsWith("COD_")) return false;
        if (payMethod == null) return false;
        String pm = payMethod.trim().toLowerCase();
        return !pm.equals("cod") && !pm.equals("cash") &&
               !pm.equals("cash on delivery") && !pm.equals("online_cod");
    }

    private void insertOrderRequest(Connection conn, int billId, int customerId,
            String type, String reason, String status, String refundDest) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO order_requests " +
                "(order_id, customer_id, request_type, reason, status, refund_destination, requested_at) " +
                "VALUES (?,?,?,?,?,?,NOW())")) {
            ps.setInt(1, billId);  ps.setInt(2, customerId);
            ps.setString(3, type); ps.setString(4, reason);
            ps.setString(5, status); ps.setString(6, refundDest);
            ps.executeUpdate();
        }
    }

    private void restoreStock(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE products p JOIN bill_items bi ON p.id = bi.product_id " +
                "SET p.quantity = p.quantity + bi.quantity WHERE bi.bill_id = ?")) {
            ps.setInt(1, billId); ps.executeUpdate();
        }
    }

    private void updateBillStatus(Connection conn, int billId,
                                   String orderStatus, String paymentStatus) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status=?, payment_status=? WHERE bill_id=?")) {
            ps.setString(1, orderStatus); ps.setString(2, paymentStatus); ps.setInt(3, billId);
            ps.executeUpdate();
        }
    }

    private void updateBillOrderStatus(Connection conn, int billId, String orderStatus) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status=? WHERE bill_id=?")) {
            ps.setString(1, orderStatus); ps.setInt(2, billId); ps.executeUpdate();
        }
    }

    private void updateDeliveryAssignment(Connection conn, int billId,
                                           String status, String notes) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE delivery_assignments " +
                "SET delivery_status=?, " +
                "    delivery_notes=CONCAT(COALESCE(delivery_notes,''),' | ',?) " +
                "WHERE order_id=? AND delivery_status NOT IN ('DELIVERED','FAILED_ATTEMPT')")) {
            ps.setString(1, status); ps.setString(2, notes); ps.setInt(3, billId);
            ps.executeUpdate();
        }
    }

    private String[] getRefundInfo(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT razorpay_payment_id, " +
                "       (total_amount + COALESCE(delivery_charge,0)) AS grand_total, " +
                "       payment_method, customer_id FROM bills WHERE bill_id=?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return new String[]{
                        rs.getString("razorpay_payment_id") != null ? rs.getString("razorpay_payment_id") : "",
                        String.valueOf(rs.getDouble("grand_total")),
                        rs.getString("payment_method") != null ? rs.getString("payment_method") : "",
                        String.valueOf(rs.getInt("customer_id"))
                    };
                }
            }
        }
        return new String[]{"","0","","0"};
    }

    private String getRefundDestination(Connection conn, int requestId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT refund_destination FROM order_requests WHERE request_id=?")) {
            ps.setInt(1, requestId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    String dest = rs.getString("refund_destination");
                    return (dest != null && !dest.isBlank()) ? dest : "bank";
                }
            }
        }
        return "bank";
    }

    private String getCustomerEmail(Connection conn, int customerId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT email FROM customers WHERE id=?")) {
            ps.setInt(1, customerId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString("email") : null;
            }
        }
    }

    private String getCustomerName(Connection conn, int customerId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT CONCAT(first_name,' ',last_name) AS full_name FROM customers WHERE id=?")) {
            ps.setInt(1, customerId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString("full_name") : "Customer";
            }
        }
    }

    private void sendRefundEmail(Connection conn, int custId, int billId,
            double amount, String method) {
        try {
            String email = getCustomerEmail(conn, custId);
            String name  = getCustomerName(conn, custId);
            if (email == null || email.isBlank()) return;
            EmailService.sendRefundNotice(email, name, billId, amount, method);
        } catch (Exception e) {
            System.err.println("[Email] sendRefundEmail failed for custId=" + custId + ": " + e.getMessage());
        }
    }

    @FunctionalInterface interface EmailTask { void run() throws Exception; }
    private void tryEmail(EmailTask task) {
        try { task.run(); } catch (Exception e) { System.err.println("[Email] " + e.getMessage()); }
    }

    private Integer getStaffId(HttpSession session) {
        Object uid = session.getAttribute("userId");
        if (uid == null) return null;
        try { return Integer.parseInt(uid.toString()); } catch (Exception e) { return null; }
    }

    private boolean isStaff(HttpSession session) {
        if (session == null) return false;
        String role = (String) session.getAttribute("role");
        return "staff".equalsIgnoreCase(role) || "admin".equalsIgnoreCase(role);
    }

    private void flashSuccess(HttpSession s, String msg) { s.setAttribute("requestSuccess", msg); }
    private void flashError  (HttpSession s, String msg) { s.setAttribute("requestError",   msg); }

    private String jsonEscape(String s) {
        if (s == null) return "\"\"";
        return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"")
                .replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t") + "\"";
    }
}