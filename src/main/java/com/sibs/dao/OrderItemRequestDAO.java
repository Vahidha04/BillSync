package com.sibs.dao;
 
import java.sql.*;
import java.util.*;
 
public class OrderItemRequestDAO {
 
    public static class ApproveResult {
        public boolean success                 = false;
        public String  error                   = null;
        public boolean walletCredited          = false;
        public double  walletAmount            = 0;
        public boolean needsRazorpayRefund     = false;
        public String  razorpayPaymentId       = null;
        public long    refundAmountPaise       = 0;
        public boolean wholeOrderCancelled     = false;
        public boolean partialCancel           = false;
        public boolean reassignedDelivery      = false;
        public boolean replacementStockWarning = false;
        public int     remainingItemCount      = 0;
        public String  cancelledItemName       = "";
    }
 
    public ApproveResult approveRequest(int requestId, int staffId, String staffRefundDestOverride) {
        ApproveResult res = new ApproveResult();
        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            try {
                Object[] req = loadRequest(conn, requestId);
                if (req == null) { res.error = "Request #" + requestId + " not found."; return res; }
 
                int    billId       = (int)    req[0];
                int    billItemId   = (int)    req[1];
                String reqType      = (String) req[2];
                String refundDest   = staffRefundDestOverride != null ? staffRefundDestOverride : (String) req[3];
                double refundAmt    = (double) req[4];
                int    requestedQty = (int)    req[5];
 
                Object[] bill = loadBill(conn, billId);
                if (bill == null) { res.error = "Bill #" + billId + " not found."; return res; }
 
                String rzpPayId    = (String) bill[0];
                String payMethod   = (String) bill[1];
                String payStatus   = (String) bill[2];
                String orderStatus = (String) bill[3];
                int    custId      = (int)    bill[4];
                double walletUsed  = (double) bill[5];
 
                boolean isCOD = payMethod != null && (payMethod.equalsIgnoreCase("COD") || payMethod.equalsIgnoreCase("Cash"));
                boolean isPaidOnline = !isCOD && rzpPayId != null && !rzpPayId.isBlank()
                                       && !rzpPayId.startsWith("COD_") && "PAID".equalsIgnoreCase(payStatus);
                boolean isPaidViaWallet = walletUsed > 0;
 
                boolean isOutForDelivery = "OUT_FOR_DELIVERY".equalsIgnoreCase(orderStatus) ||
                                           "SHIPPED".equalsIgnoreCase(orderStatus) ||
                                           "PARTIAL_CANCEL".equalsIgnoreCase(orderStatus);
 
                // 1. Mark the request as approved in the DB
                markApproved(conn, requestId, staffId);
 
                // 2. Route to specific handlers
                if ("CANCEL".equalsIgnoreCase(reqType)) {
                    handleItemCancel(conn, res, billId, billItemId, requestedQty, custId,
                            rzpPayId, refundAmt, refundDest, isCOD,
                            isPaidOnline, isPaidViaWallet, isOutForDelivery);
                } else if ("REFUND".equalsIgnoreCase(reqType)) {
                    handleItemRefund(conn, res, billId, custId, rzpPayId,
                            refundAmt, refundDest, isCOD, isPaidOnline, isPaidViaWallet);
                } else if ("REPLACEMENT".equalsIgnoreCase(reqType)) {
                    handleItemReplacement(conn, res, billId, billItemId, requestedQty);
                }
 
                // 3. Email Notification (Only for Refund/Cancel types)
                if (!"REPLACEMENT".equalsIgnoreCase(reqType)) {
                    try {
                        String custEmail = getCustomerEmail(conn, billId);
                        String custName  = getCustomerName(conn, billId);
                        if (custEmail != null) {
                            String mode = "wallet".equalsIgnoreCase(refundDest) ? "wallet" : "bank";
                            EmailService.sendRefundNotice(custEmail, custName, billId, refundAmt, mode);
                        }
                    } catch (Exception emailEx) {
                        System.err.println("[approveRequest] Email failed: " + emailEx.getMessage());
                    }
                }
 
                conn.commit();
                res.success = true;
            } catch (Exception e) {
                conn.rollback();
                e.printStackTrace();
                res.error = "DB error: " + e.getMessage();
            } finally {
                conn.setAutoCommit(true);
            }
        } catch (Exception e) {
            e.printStackTrace();
            res.error = "Connection error: " + e.getMessage();
        }
        return res;
    }
 
    private String getCustomerEmail(Connection conn, int billId) throws SQLException {
        String sql = "SELECT c.email FROM customers c JOIN bills b ON b.customer_id=c.id WHERE b.bill_id=?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString("email") : null;
            }
        }
    }
 
    private String getCustomerName(Connection conn, int billId) throws SQLException {
        String sql = "SELECT customer_name FROM bills WHERE bill_id=?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getString("customer_name") : "Customer";
        }
    }
 
    // ── CANCEL ───────────────────────────────────────────────────────────────
    private void handleItemCancel(Connection conn, ApproveResult res,
            int billId, int billItemId, int requestedQty, int custId,
            String rzpPayId, double refundAmt, String refundDest,
            boolean isCOD, boolean isPaidOnline, boolean isPaidViaWallet,
            boolean isOutForDelivery) throws SQLException {
 
        String prodName  = "";
        int    productId = 0, currentQty = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT product_name, product_id, quantity FROM bill_items WHERE id=?")) {
            ps.setInt(1, billItemId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    prodName   = rs.getString("product_name");
                    productId  = rs.getInt("product_id");
                    currentQty = rs.getInt("quantity");
                }
            }
        }
        int cancelQty = Math.min(requestedQty, currentQty);
        res.cancelledItemName = prodName != null ? prodName : "Item";
 
        // Mark item cancelled
        if (cancelQty >= currentQty) {
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE bill_items SET item_status='CANCELLED',cancelled_qty=quantity WHERE id=?")) {
                ps.setInt(1, billItemId); ps.executeUpdate();
            }
        } else {
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE bill_items SET quantity=quantity-?," +
                    "cancelled_qty=COALESCE(cancelled_qty,0)+? WHERE id=?")) {
                ps.setInt(1, cancelQty); ps.setInt(2, cancelQty); ps.setInt(3, billItemId);
                ps.executeUpdate();
            }
        }
 
        // Restore stock
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE products SET quantity=quantity+? WHERE id=?")) {
            ps.setInt(1, cancelQty); ps.setInt(2, productId); ps.executeUpdate();
        }
 
        recalcBillTotal(conn, billId);
 
        int remaining = countActiveItems(conn, billId);
        res.remainingItemCount = remaining;
 
        if (remaining == 0) {
            res.wholeOrderCancelled = true;
            String newPay = (isPaidOnline || isPaidViaWallet) ? "REFUNDED" : "CANCELLED";
            updateBillStatus(conn, billId, "CANCELLED", newPay);
            updateDeliveryNote(conn, billId, "CANCELLED",
                    "All items cancelled — approved by staff");
            freeDeliveryStaff(conn, billId);
        } else {
            res.partialCancel = true;
            if (isOutForDelivery) {
                String note = "ITEM REMOVED: " + safeStr(prodName) + " x" + cancelQty
                        + " — deliver remaining " + remaining + " item(s) only";
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE delivery_assignments " +
                        "SET delivery_notes=CONCAT(COALESCE(delivery_notes,''),' | ',?) " +
                        "WHERE order_id=? " +
                        "AND delivery_status NOT IN ('DELIVERED','CANCELLED','FAILED_ATTEMPT')")) {
                    ps.setString(1, note); ps.setInt(2, billId); ps.executeUpdate();
                }
                updateBillOrderStatus(conn, billId, "PARTIAL_CANCEL");
                res.reassignedDelivery = true;
            } else {
                updateBillOrderStatus(conn, billId, "PARTIAL_CANCEL");
            }
        }
 
        // Refund for the cancelled item
        if (refundAmt > 0) {
            boolean toWallet = isPaidViaWallet || isCOD || "wallet".equalsIgnoreCase(refundDest);
            if (toWallet) {
                creditWallet(conn, custId, refundAmt,
                        "Refund: '" + prodName + "' cancelled from order #" + billId);
                res.walletCredited = true;
                res.walletAmount   = refundAmt;
            } else if (isPaidOnline) {
                res.needsRazorpayRefund = true;
                res.razorpayPaymentId   = rzpPayId;
                res.refundAmountPaise   = Math.round(refundAmt * 100);
            }
        }
    }
 
    private void freeDeliveryStaff(Connection conn, int billId) throws SQLException {
        int staffId = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT delivery_staff_id FROM delivery_assignments " +
                "WHERE order_id = ? AND delivery_status = 'CANCELLED' LIMIT 1")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) staffId = rs.getInt(1);
            }
        }
        if (staffId == 0) return;
 
        int otherActive = 0;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COUNT(*) FROM delivery_assignments " +
                "WHERE delivery_staff_id = ? AND order_id != ? " +
                "AND delivery_status NOT IN ('DELIVERED','CANCELLED','FAILED_ATTEMPT')")) {
            ps.setInt(1, staffId); ps.setInt(2, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) otherActive = rs.getInt(1);
            }
        }
 
        if (otherActive == 0) {
            try (PreparedStatement ps = conn.prepareStatement(
                    "UPDATE users SET status = 'ONLINE' WHERE id = ? " +
                    "AND status NOT IN ('OFFLINE', 'BREAK')")) {
                ps.setInt(1, staffId); ps.executeUpdate();
            }
        }
 
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO staff_notifications (staff_id, message, is_read, created_at) " +
                "VALUES (?, ?, 0, NOW())")) {
            ps.setInt(1, staffId);
            ps.setString(2, "⚠️ Order #" + billId + " was cancelled by the customer. You are now available for new deliveries.");
            ps.executeUpdate();
        } catch (Exception e) {
            System.err.println("[freeDeliveryStaff] Notification insert failed: " + e.getMessage());
        }
    }
 
    // ── REFUND (post-delivery, per item) ─────────────────────────────────────
    private void handleItemRefund(Connection conn, ApproveResult res,
            int billId, int custId, String rzpPayId,
            double refundAmt, String refundDest,
            boolean isCOD, boolean isPaidOnline,
            boolean isPaidViaWallet) throws SQLException {
 
        int total    = countTotalDeliveredItems(conn, billId);
        int refunded = countRefundedItems(conn, billId);
        if (refunded + 1 >= total && total > 0) {
            updateBillStatus(conn, billId, "REFUNDED", "REFUNDED");
        }
 
        if (refundAmt > 0) {
            boolean toWallet = isPaidViaWallet || isCOD || "wallet".equalsIgnoreCase(refundDest);
            if (toWallet) {
                creditWallet(conn, custId, refundAmt, "Item refund for order #" + billId);
                res.walletCredited = true;
                res.walletAmount   = refundAmt;
            } else if (isPaidOnline) {
                res.needsRazorpayRefund = true;
                res.razorpayPaymentId   = rzpPayId;
                res.refundAmountPaise   = Math.round(refundAmt * 100);
            }
        }
    }
 
    // ── REPLACEMENT (post-delivery, per item) ────────────────────────────────
    private void handleItemReplacement(Connection conn, ApproveResult res,
            int billId, int billItemId, int requestedQty) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bill_items SET item_status='REPLACEMENT_REQUESTED' WHERE id=?")) {
            ps.setInt(1, billItemId); ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT bi.product_id, p.quantity AS stock " +
                "FROM bill_items bi JOIN products p ON p.id=bi.product_id WHERE bi.id=?")) {
            ps.setInt(1, billItemId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next() && rs.getInt("stock") < requestedQty)
                    res.replacementStockWarning = true;
            }
        }
    }
 
    // ── REJECT ───────────────────────────────────────────────────────────────
    public void rejectRequest(int requestId, String remarks) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                "UPDATE order_item_requests " +
                "SET status='REJECTED',admin_remarks=?,resolved_at=NOW() WHERE id=?")) {
            ps.setString(1, remarks); ps.setInt(2, requestId); ps.executeUpdate();
        } catch (Exception e) { e.printStackTrace(); }
    }
 
    // ── SUBMIT ───────────────────────────────────────────────────────────────
    public boolean submitRequests(int billId, List<Integer> itemIds,
            String requestType, String refundDest,
            String reason, Map<Integer, Integer> itemQtys) {
 
        if (itemIds == null || itemIds.isEmpty()) return false;
 
        // ── FIX: fetch delivery_charge FIRST, before any inserts ─────────────
        double deliveryCharge = 0;
        int    totalActiveBeforeRequest = 0;
        try (Connection preConn = DBConnection.getConnection()) {
            // Get delivery charge from bills table
            try (PreparedStatement ps = preConn.prepareStatement(
                    "SELECT COALESCE(delivery_charge, 0) FROM bills WHERE bill_id=?")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) deliveryCharge = rs.getDouble(1);
            }
            // Count ACTIVE items (not cancelled, not already having a pending request)
            // This is the count BEFORE we insert new requests
            try (PreparedStatement ps = preConn.prepareStatement(
                    "SELECT COUNT(*) FROM bill_items " +
                    "WHERE bill_id=? " +
                    "AND (item_status IS NULL OR item_status NOT IN ('CANCELLED'))")) {
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) totalActiveBeforeRequest = rs.getInt(1);
            }
        } catch (Exception e) {
            System.err.println("[submitRequests] Pre-fetch failed: " + e.getMessage());
            return false;
        }
 
        // Should delivery charge be included?
        // YES when: customer selected ALL active items AND it's a REFUND or CANCEL
        boolean includeDeliveryCharge =
            (itemIds.size() >= totalActiveBeforeRequest)
            && totalActiveBeforeRequest > 0
            && deliveryCharge > 0
            && ("REFUND".equalsIgnoreCase(requestType) || "CANCEL".equalsIgnoreCase(requestType));
 
        double delivChargePerItem = includeDeliveryCharge
            ? deliveryCharge / itemIds.size()
            : 0.0;
 
        System.out.println("[submitRequests] billId=" + billId
            + " itemIds.size=" + itemIds.size()
            + " totalActive=" + totalActiveBeforeRequest
            + " deliveryCharge=" + deliveryCharge
            + " includeDeliveryCharge=" + includeDeliveryCharge
            + " delivChargePerItem=" + delivChargePerItem);
 
        // ── INSERT each item request WITH delivery charge already baked in ───
        //    Avoids the two-step INSERT-then-UPDATE race and NULL column issues.
        String sql =
            "INSERT INTO order_item_requests " +
            "(bill_id, bill_item_id, product_name, quantity, request_type," +
            " refund_dest, reason, status, refund_amount, created_at) " +
            "SELECT ?, bi.id, bi.product_name, ?, ?, ?, ?, 'PENDING'," +
            "  ROUND(" +
            "    (bi.unit_price * ?) * (1 - COALESCE(bi.discount_pct,0)/100)" +
            "                        * (1 + COALESCE(bi.gst_pct,0)/100)" +
            "    + ?" +          // <── delivery charge per item baked in here
            "  , 2), NOW() " +
            "FROM bill_items bi WHERE bi.id=? AND bi.bill_id=? " +
            "AND (bi.item_status IS NULL " +
            "     OR bi.item_status NOT IN ('CANCELLED','REPLACEMENT_REQUESTED')) " +
            "AND NOT EXISTS(" +
            "  SELECT 1 FROM order_item_requests r2 " +
            "  WHERE r2.bill_item_id=bi.id AND r2.status='PENDING')";
 
        try (Connection conn = DBConnection.getConnection()) {
            conn.setAutoCommit(false);
            int inserted = 0;
            try (PreparedStatement ps = conn.prepareStatement(sql)) {
                for (int itemId : itemIds) {
                    int qty = itemQtys.getOrDefault(itemId, 1);
                    ps.setInt   (1, billId);
                    ps.setInt   (2, qty);
                    ps.setString(3, requestType);
                    ps.setString(4, refundDest);
                    ps.setString(5, reason);
                    ps.setInt   (6, qty);                    // for unit_price * qty
                    ps.setDouble(7, delivChargePerItem);     // delivery charge slice
                    ps.setInt   (8, itemId);
                    ps.setInt   (9, billId);
                    ps.addBatch();
                }
                for (int r : ps.executeBatch()) inserted += r;
            }
 
            if (inserted > 0) {
                String ns =
                    "CANCEL".equalsIgnoreCase(requestType)      ? "CANCEL_REQUESTED"      :
                    "REFUND".equalsIgnoreCase(requestType)      ? "REFUND_REQUESTED"       :
                    "REPLACEMENT".equalsIgnoreCase(requestType) ? "REPLACEMENT_REQUESTED"  : null;
                if (ns != null) {
                    try (PreparedStatement ps = conn.prepareStatement(
                            "UPDATE bills SET order_status=? WHERE bill_id=? " +
                            "AND order_status NOT IN ('PARTIAL_CANCEL')")) {
                        ps.setString(1, ns); ps.setInt(2, billId); ps.executeUpdate();
                    }
                }
            }
 
            conn.commit();
            return inserted > 0;
        } catch (Exception e) { e.printStackTrace(); return false; }
    }
 
    // ── Helpers ──────────────────────────────────────────────────────────────
 
    private Object[] loadRequest(Connection conn, int id) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT bill_id, bill_item_id, request_type," +
                "COALESCE(refund_dest,'bank'), COALESCE(refund_amount,0), quantity " +
                "FROM order_item_requests WHERE id=?")) {
            ps.setInt(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) return new Object[]{
                    rs.getInt(1), rs.getInt(2), rs.getString(3),
                    rs.getString(4), rs.getDouble(5), rs.getInt(6)};
            }
        }
        return null;
    }
 
    private Object[] loadBill(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT razorpay_payment_id, payment_method, payment_status," +
                "order_status, customer_id, COALESCE(wallet_amount_used,0) " +
                "FROM bills WHERE bill_id=?")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) return new Object[]{
                    rs.getString(1), rs.getString(2), rs.getString(3),
                    rs.getString(4), rs.getInt(5), rs.getDouble(6)};
            }
        }
        return null;
    }
 
    private void markApproved(Connection conn, int id, int staffId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE order_item_requests " +
                "SET status='APPROVED', resolved_by=?, resolved_at=NOW() WHERE id=?")) {
            ps.setInt(1, staffId); ps.setInt(2, id); ps.executeUpdate();
        }
    }
 
    private int countActiveItems(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COUNT(*) FROM bill_items " +
                "WHERE bill_id=? AND (item_status IS NULL OR item_status NOT IN ('CANCELLED'))")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getInt(1) : 0; }
        }
    }
 
    private int countTotalDeliveredItems(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COUNT(*) FROM bill_items " +
                "WHERE bill_id=? AND (item_status IS NULL OR item_status='REPLACEMENT_REQUESTED')")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getInt(1) : 0; }
        }
    }
 
    private int countRefundedItems(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COUNT(DISTINCT bill_item_id) FROM order_item_requests " +
                "WHERE bill_id=? AND request_type='REFUND' AND status='APPROVED'")) {
            ps.setInt(1, billId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getInt(1) : 0; }
        }
    }
 
    private void recalcBillTotal(Connection conn, int billId) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills b SET b.total_amount=(" +
                "  SELECT COALESCE(SUM(bi.line_total),0) FROM bill_items bi " +
                "  WHERE bi.bill_id=b.bill_id " +
                "  AND (bi.item_status IS NULL OR bi.item_status<>'CANCELLED')" +
                ") WHERE b.bill_id=?")) {
            ps.setInt(1, billId); ps.executeUpdate();
        }
    }
 
    private void updateBillOrderStatus(Connection conn, int billId, String s) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status=? WHERE bill_id=?")) {
            ps.setString(1, s); ps.setInt(2, billId); ps.executeUpdate();
        }
    }
 
    private void updateBillStatus(Connection conn, int billId,
            String os, String ps2) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE bills SET order_status=?, payment_status=? WHERE bill_id=?")) {
            ps.setString(1, os); ps.setString(2, ps2); ps.setInt(3, billId);
            ps.executeUpdate();
        }
    }
 
    private void updateDeliveryNote(Connection conn, int billId,
            String status, String note) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "UPDATE delivery_assignments " +
                "SET delivery_status=?," +
                "delivery_notes=CONCAT(COALESCE(delivery_notes,''),' | ',?) " +
                "WHERE order_id=? " +
                "AND delivery_status NOT IN ('DELIVERED','CANCELLED','FAILED_ATTEMPT')")) {
            ps.setString(1, status); ps.setString(2, note); ps.setInt(3, billId);
            ps.executeUpdate();
        }
    }
 
    private void creditWallet(Connection conn, int custId,
            double amount, String note) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO wallet_transactions(customer_id,amount,type,remark,created_at)" +
                " VALUES(?,?,'CREDIT',?,NOW())")) {
            ps.setInt(1, custId); ps.setDouble(2, amount); ps.setString(3, note);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO customer_wallet(customer_id,balance) VALUES(?,?) " +
                "ON DUPLICATE KEY UPDATE balance=balance+VALUES(balance)")) {
            ps.setInt(1, custId); ps.setDouble(2, amount); ps.executeUpdate();
        }
    }
 
    private String safeStr(String s) { return s == null ? "" : s.replace("'", "\\'"); }
}
 