package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import com.sibs.dao.OrderItemRequestDAO;
import com.sibs.dao.OrderItemRequestDAO.ApproveResult;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;
import java.io.*;
import java.sql.*;
import java.util.*;

public class OrderItemRequestServlet extends HttpServlet {

    private static final String RZP_KEY_ID     = "rzp_test_SfesgPlqWQ3fr2";
    private static final String RZP_KEY_SECRET = "9OhUePVDI1GQGkfuR3jgWagP";

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {

        String action = req.getParameter("action");
        HttpSession session = req.getSession(false);

        System.out.println("[OrderItemRequestServlet] doPost action=" + action
            + " session=" + (session != null ? "ok" : "NULL")
            + " role=" + (session != null ? session.getAttribute("role") : "none")
            + " userId=" + (session != null ? session.getAttribute("userId") : "none"));

        if ("approve".equals(action)) {
            resp.setContentType("application/json;charset=UTF-8");
            resp.setCharacterEncoding("UTF-8");
            try {
                if (session == null) {
                    writeJson(resp, false, null, "Session expired. Please log in again.");
                    return;
                }
                if (!isStaffOrAdmin(session)) {
                    writeJson(resp, false, null, "Access denied. Staff login required.");
                    return;
                }
                handleApprove(req, resp, session);
            } catch (Throwable t) {
                System.out.println("[approve] UNCAUGHT: " + t.getMessage());
                t.printStackTrace();
                if (!resp.isCommitted()) {
                    writeJson(resp, false, null, "Server error: " + t.getMessage());
                }
            }
            return;
        }

        if (session == null) {
            resp.sendRedirect("login.jsp");
            return;
        }

        if (action == null) action = "";
        switch (action) {
            case "submitItems" -> handleSubmitItems(req, resp, session);
            case "approveReplacement" -> {
                if (!isStaffOrAdmin(session)) { resp.sendError(403); return; }
                handleApproveReplacement(req, resp, session);
            }
            case "reject" -> {
                if (!isStaffOrAdmin(session)) { resp.sendError(403); return; }
                handleReject(req, resp, session);
            }
            default -> resp.sendRedirect("orderRequest.jsp");
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // STAFF: Approve — always returns JSON
    // ─────────────────────────────────────────────────────────────────────────
    private void handleApprove(HttpServletRequest req,
            HttpServletResponse resp,
            HttpSession session) throws IOException {

        System.out.println("[handleApprove] ENTERED");
        resp.setContentType("application/json;charset=UTF-8");
        resp.setCharacterEncoding("UTF-8");

        int    staffId         = getStaffId(session);
        String staffRefundDest = req.getParameter("staffRefundDest");
        String ridStr          = req.getParameter("requestId");

        if (ridStr == null || ridStr.isBlank()) {
            writeJson(resp, false, null, "Missing requestId parameter.");
            return;
        }

        int requestId;
        try {
            requestId = Integer.parseInt(ridStr.trim());
        } catch (NumberFormatException e) {
            writeJson(resp, false, null, "Invalid requestId: " + ridStr);
            return;
        }

        ApproveResult result;
        try {
            result = new OrderItemRequestDAO()
                .approveRequest(requestId, staffId, staffRefundDest);
        } catch (Throwable e) {
            System.out.println("[handleApprove] EXCEPTION: " + e.getMessage());
            e.printStackTrace();
            writeJson(resp, false, null, "Server exception: " + e.getMessage());
            return;
        }

        if (!result.success) {
            writeJson(resp, false, null,
                result.error != null ? result.error : "Approval failed — check server logs.");
            return;
        }

        StringBuilder msg = new StringBuilder();

        if (result.needsRazorpayRefund) {
            String rzpId = null;
            try {
                rzpId = triggerRazorpayRefund(
                    result.razorpayPaymentId,
                    result.refundAmountPaise,
                    requestId);
            } catch (Exception e) {
                System.out.println("[handleApprove] Razorpay threw: " + e.getMessage());
            }

            if (rzpId != null) {
                storeRazorpayRefundId(requestId, rzpId);
                msg.append("Approved — bank refund of ₹")
                    .append(String.format("%.2f", result.refundAmountPaise / 100.0))
                    .append(" initiated (ID: ").append(rzpId).append(").");
            } else {
                msg.append("Approved. ⚠ Razorpay API failed — refund manually from dashboard.");
            }

        } else if (result.walletCredited) {
            msg.append("Approved — ₹")
                .append(String.format("%.2f", result.walletAmount))
                .append(" credited to customer wallet.");
        } else {
            msg.append("Request #").append(requestId).append(" approved.");
        }

        if (result.wholeOrderCancelled) {
            msg.append(" Order fully cancelled — stock restored.");
        } else if (result.partialCancel) {
            msg.append(" Partial cancellation — remaining items will be delivered.");
            if (result.reassignedDelivery) {
                msg.append(" ⚠ Order was out for delivery — delivery partner notified.");
            }
        }
        if (result.replacementStockWarning) {
            msg.append(" ⚠ Stock low — check inventory before dispatching replacement.");
        }

        // ── Notify customer about item request approval ──────────────────
        try {
            int custId = getCustomerIdByRequest(requestId);
            int billId = getBillIdByRequest(requestId);
            if (custId > 0 && billId > 0) {
                String notifTitle;
                String notifMsg;
                if (result.walletCredited) {
                    notifTitle = "Item Request Approved — Order #" + billId + " 💳";
                    notifMsg   = "Your item request for order #" + billId +
                                 " has been approved. ₹" +
                                 String.format("%.2f", result.walletAmount) +
                                 " credited to your wallet.";
                } else if (result.needsRazorpayRefund) {
                    notifTitle = "Item Refund Initiated — Order #" + billId + " 🏦";
                    notifMsg   = "Your item refund for order #" + billId +
                                 " has been initiated to your bank (3–7 business days).";
                } else if (result.wholeOrderCancelled) {
                    notifTitle = "Order #" + billId + " Cancelled ✖";
                    notifMsg   = "All items in your order #" + billId +
                                 " have been cancelled and stock restored.";
                } else if (result.partialCancel) {
                    notifTitle = "Partial Cancellation — Order #" + billId + " ⚠️";
                    notifMsg   = "Some items in order #" + billId +
                                 " have been cancelled. Remaining items will be delivered.";
                } else {
                    notifTitle = "Item Request Approved — Order #" + billId + " ✅";
                    notifMsg   = "Your item request #" + requestId +
                                 " for order #" + billId + " has been approved.";
                }
                com.sibs.dao.CustomerNotificationHelper.send(custId,
                    notifTitle, notifMsg, "REQUEST_APPROVED");
            }
        } catch (Exception ignored) {}

        System.out.println("[handleApprove] SUCCESS: " + msg);
        session.setAttribute("requestSuccess", msg.toString());
        writeJson(resp, true, msg.toString(), null);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // STAFF: Approve Replacement + assign delivery staff
    // ─────────────────────────────────────────────────────────────────────────
    private void handleApproveReplacement(HttpServletRequest req,
                                           HttpServletResponse resp,
                                           HttpSession session) throws IOException {
        int staffId      = getStaffId(session);
        int requestId    = parseInt(req.getParameter("requestId"),      0);
        int billId       = parseInt(req.getParameter("billId"),         0);
        int delivStaffId = parseInt(req.getParameter("deliveryStaffId"),0);
        String remarks   = req.getParameter("adminRemarks");

        if (requestId == 0 || billId == 0 || delivStaffId == 0) {
            session.setAttribute("requestError",
                "Missing required fields — requestId, billId, or deliveryStaffId.");
            resp.sendRedirect("orderRequest.jsp");
            return;
        }

        ApproveResult result = new OrderItemRequestDAO()
            .approveRequest(requestId, staffId, null);

        if (!result.success) {
            session.setAttribute("requestError",
                "Approval failed: " + (result.error != null ? result.error : "unknown"));
            resp.sendRedirect("orderRequest.jsp");
            return;
        }

        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                String otp      = String.format("%06d", new Random().nextInt(999999));
                String noteText = (remarks != null && !remarks.isBlank())
                    ? "REPLACEMENT: " + remarks : "REPLACEMENT SHIPMENT";

                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO delivery_assignments " +
                        "(order_id, delivery_staff_id, assigned_by, delivery_status, " +
                        " delivery_notes, otp_code, assigned_at) " +
                        "VALUES (?, ?, ?, 'ASSIGNED', ?, ?, NOW())")) {
                    ps.setInt(1, billId);
                    ps.setInt(2, delivStaffId);
                    ps.setInt(3, staffId);
                    ps.setString(4, noteText);
                    ps.setString(5, otp);
                    ps.executeUpdate();
                }

                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE bills SET delivery_otp=?, " +
                        "order_status='REPLACEMENT_DISPATCHED' WHERE bill_id=?")) {
                    ps.setString(1, otp);
                    ps.setInt(2, billId);
                    ps.executeUpdate();
                }

                // ── Notify customer — replacement dispatched ─────────────
                com.sibs.dao.CustomerNotificationHelper.sendByBillId(conn, billId,
                    "Replacement Dispatched — Order #" + billId + " 🚚",
                    "Your replacement items for order #" + billId +
                    " have been dispatched. A delivery partner will reach you shortly.",
                    "REPLACEMENT_DISPATCHED");

                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            } finally {
                conn.setAutoCommit(true);
            }
        } catch (Exception e) {
            e.printStackTrace();
            session.setAttribute("requestError",
                "Approved but delivery assignment failed: " + e.getMessage());
            resp.sendRedirect("orderRequest.jsp");
            return;
        }

        session.setAttribute("requestSuccess",
            "Replacement approved and delivery staff assigned ✅");
        resp.sendRedirect("orderRequest.jsp");
    }

    // ─────────────────────────────────────────────────────────────────────────
    // STAFF: Reject
    // ─────────────────────────────────────────────────────────────────────────
    private void handleReject(HttpServletRequest req,
                               HttpServletResponse resp,
                               HttpSession session) throws IOException {
        int    requestId = parseInt(req.getParameter("requestId"), 0);
        String remarks   = req.getParameter("adminRemarks");

        // ── Get customer and bill before rejecting ───────────────────────
        int custId = 0;
        int billId = 0;
        try {
            custId = getCustomerIdByRequest(requestId);
            billId = getBillIdByRequest(requestId);
        } catch (Exception ignored) {}

        new OrderItemRequestDAO().rejectRequest(requestId, remarks);

        // ── Notify customer — item request rejected ──────────────────────
        if (custId > 0) {
            com.sibs.dao.CustomerNotificationHelper.send(custId,
                "Item Request Rejected — Order #" + billId + " ❌",
                "Your item request #" + requestId +
                " for order #" + billId + " could not be approved." +
                (remarks != null && !remarks.isBlank() ? " Reason: " + remarks : ""),
                "REQUEST_REJECTED");
        }

        session.setAttribute("requestSuccess",
            "Request #" + requestId + " rejected."
            + (remarks != null && !remarks.isBlank() ? " Reason: " + remarks : ""));
        resp.sendRedirect("orderRequest.jsp");
    }

    // ─────────────────────────────────────────────────────────────────────────
    // CUSTOMER: Submit item-level request
    // ─────────────────────────────────────────────────────────────────────────
    private void handleSubmitItems(HttpServletRequest req,
                                    HttpServletResponse resp,
                                    HttpSession session) throws IOException {

        int      billId      = parseInt(req.getParameter("billId"), 0);
        String[] itemIdStrs  = req.getParameterValues("itemIds");
        String   requestType = req.getParameter("requestType");
        String   refundDest  = req.getParameter("refundDest");
        String   reason      = req.getParameter("reason");

        if (refundDest == null || refundDest.isBlank()) refundDest = "bank";

        if (itemIdStrs == null || itemIdStrs.length == 0) {
            session.setAttribute("requestError", "Please select at least one item.");
            resp.sendRedirect("myOrders.jsp");
            return;
        }

        List<Integer>        itemIds  = new ArrayList<>();
        Map<Integer,Integer> itemQtys = new HashMap<>();

        for (String s : itemIdStrs) {
            try {
                int id = Integer.parseInt(s.trim());
                itemIds.add(id);
                String qtyStr = req.getParameter("itemQty_" + id);
                if (qtyStr != null && !qtyStr.isBlank()) {
                    try { itemQtys.put(id, Integer.parseInt(qtyStr.trim())); }
                    catch (NumberFormatException ignored) {}
                }
            } catch (NumberFormatException ignored) {}
        }

        boolean ok = new OrderItemRequestDAO()
            .submitRequests(billId, itemIds, requestType, refundDest, reason, itemQtys);

        if (!ok) {
            session.setAttribute("requestError",
                "Failed to submit. Items may already have a pending request.");
            resp.sendRedirect("myOrders.jsp");
            return;
        }

        String typeLabel = switch (requestType != null ? requestType : "") {
            case "CANCEL"      -> "cancellation";
            case "REFUND"      -> "refund";
            case "REPLACEMENT" -> "replacement";
            default            -> "request";
        };

        // ── Notify customer — item request submitted ─────────────────────
        try {
            Integer customerId = (Integer) session.getAttribute("customerId");
            if (customerId != null && billId > 0) {
                String notifTitle = switch (requestType != null ? requestType : "") {
                    case "CANCEL"      -> "Item Cancellation Requested — Order #" + billId;
                    case "REFUND"      -> "Item Refund Requested — Order #" + billId + " 💰";
                    case "REPLACEMENT" -> "Item Replacement Requested — Order #" + billId + " 🔄";
                    default            -> "Item Request Submitted — Order #" + billId;
                };
                com.sibs.dao.CustomerNotificationHelper.send(customerId,
                    notifTitle,
                    "Your " + typeLabel + " request for " + itemIds.size() +
                    " item(s) in order #" + billId +
                    " has been submitted. Staff will review shortly.",
                    (requestType != null ? requestType : "REQUEST") + "_REQUESTED");
            }
        } catch (Exception ignored) {}

        session.setAttribute("requestSuccess",
            "Your " + typeLabel + " request for " + itemIds.size()
            + " item(s) has been submitted. Staff will review shortly.");
        resp.sendRedirect("myOrders.jsp");
    }

    // ─────────────────────────────────────────────────────────────────────────
    // DB lookup helpers for notifications
    // ─────────────────────────────────────────────────────────────────────────
    private int getCustomerIdByRequest(int requestId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT b.customer_id FROM order_item_requests oir " +
                 "JOIN bill_items bi ON bi.id = oir.bill_item_id " +
                 "JOIN bills b ON b.bill_id = bi.bill_id " +
                 "WHERE oir.id=?")) {
            ps.setInt(1, requestId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        } catch (Exception e) { return 0; }
    }

    private int getBillIdByRequest(int requestId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT bi.bill_id FROM order_item_requests oir " +
                 "JOIN bill_items bi ON bi.id = oir.bill_item_id " +
                 "WHERE oir.id=?")) {
            ps.setInt(1, requestId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        } catch (Exception e) { return 0; }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Razorpay
    // ─────────────────────────────────────────────────────────────────────────
    private String triggerRazorpayRefund(String paymentId, long amountPaise, int requestId) {
        if (paymentId == null || paymentId.isBlank()) return null;
        if (RZP_KEY_ID.startsWith("rzp_test_")) {
            System.out.println("[ItemRefund] TEST MODE — simulated for request #" + requestId);
            return "rfnd_TEST_" + requestId + "_" + System.currentTimeMillis();
        }
        try {
            String auth = java.util.Base64.getEncoder()
                .encodeToString((RZP_KEY_ID + ":" + RZP_KEY_SECRET)
                    .getBytes(java.nio.charset.StandardCharsets.UTF_8));
            java.net.HttpURLConnection con = (java.net.HttpURLConnection)
                new java.net.URL("https://api.razorpay.com/v1/payments/"
                    + paymentId + "/refund").openConnection();
            con.setRequestMethod("POST");
            con.setDoOutput(true);
            con.setConnectTimeout(10_000);
            con.setReadTimeout(15_000);
            con.setRequestProperty("Authorization", "Basic " + auth);
            con.setRequestProperty("Content-Type", "application/json");
            String body = "{\"amount\":" + amountPaise + "}";
            try (java.io.OutputStream os = con.getOutputStream()) {
                os.write(body.getBytes(java.nio.charset.StandardCharsets.UTF_8));
            }
            int code = con.getResponseCode();
            java.io.InputStream is = code < 400 ? con.getInputStream() : con.getErrorStream();
            String resp = new String(is.readAllBytes(),
                java.nio.charset.StandardCharsets.UTF_8);
            if (code == 200) {
                int i = resp.indexOf("\"id\":\"");
                if (i >= 0) {
                    int s = i + 6, e = resp.indexOf("\"", s);
                    if (e > s) return resp.substring(s, e);
                }
                return "rfnd_ok_" + requestId;
            }
            return "HTTP " + code;
        } catch (Exception e) {
            return null;
        }
    }

    private void storeRazorpayRefundId(int requestId, String refundId) {
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(
                 "UPDATE order_item_requests SET razorpay_refund_id=? WHERE id=?")) {
            ps.setString(1, refundId);
            ps.setInt(2, requestId);
            ps.executeUpdate();
        } catch (SQLException e) { e.printStackTrace(); }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────────────────────
    private void writeJson(HttpServletResponse resp, boolean success,
                            String message, String error) throws IOException {
        if (!resp.isCommitted()) {
            resp.setContentType("application/json;charset=UTF-8");
        }
        PrintWriter out = resp.getWriter();
        if (success) {
            out.print("{\"success\":true,\"message\":" + jsonQuote(message) + "}");
        } else {
            out.print("{\"success\":false,\"error\":" + jsonQuote(error) + "}");
        }
        out.flush();
    }

    private boolean isStaffOrAdmin(HttpSession session) {
        if (session == null) return false;
        Object r = session.getAttribute("role");
        if (r == null) return false;
        String role = r.toString().trim();
        return role.equalsIgnoreCase("admin") || role.equalsIgnoreCase("staff");
    }

    private int getStaffId(HttpSession session) {
        if (session == null) return 0;
        for (String key : new String[]{"userId", "staffId", "adminId"}) {
            Object uid = session.getAttribute(key);
            if (uid == null) continue;
            if (uid instanceof Integer i) return i;
            if (uid instanceof Long    l) return l.intValue();
            try {
                int v = Integer.parseInt(uid.toString().trim());
                return v;
            } catch (NumberFormatException ignored) {}
        }
        return 0;
    }

    private int parseInt(String s, int def) {
        if (s == null || s.isBlank()) return def;
        try { return Integer.parseInt(s.trim()); }
        catch (NumberFormatException e) { return def; }
    }

    private String jsonQuote(String s) {
        if (s == null) return "null";
        return "\"" + s.replace("\\","\\\\").replace("\"","\\\"")
                       .replace("\n","\\n").replace("\r","\\r")
                       .replace("\t","\\t") + "\"";
    }
}