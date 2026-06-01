package com.sibs.dao;
 
import com.sibs.model.Bill;
import com.sibs.model.BillItem;
import com.sibs.model.CartItem;
 
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.*;
import java.util.*;
 
public class BillDAO {
 
  
    public int createBillFromCart(int customerId, String customerName,
                                  String customerPhone, String paymentMethod,
                                  List<CartItem> cartItems, String notes) {
 
        if (cartItems == null || cartItems.isEmpty()) return -1;
 
        // ── Pre-compute totals ────────────────────────────────────
        BigDecimal subtotal      = BigDecimal.ZERO;
        BigDecimal totalDiscount = BigDecimal.ZERO;
        BigDecimal totalTax      = BigDecimal.ZERO;
 
        for (CartItem ci : cartItems) {
            BigDecimal base  = BigDecimal.valueOf(ci.getPrice())
                                         .multiply(BigDecimal.valueOf(ci.getQty()));
            BigDecimal disc  = base.multiply(BigDecimal.valueOf(ci.getDiscountPct()))
                                   .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
            BigDecimal after = base.subtract(disc);
            BigDecimal tax   = after.multiply(BigDecimal.valueOf(ci.getGstPercent()))
                                    .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
            subtotal      = subtotal.add(base);
            totalDiscount = totalDiscount.add(disc);
            totalTax      = totalTax.add(tax);
        }
        BigDecimal totalAmount = subtotal.subtract(totalDiscount).add(totalTax);
 
        // ── SQL statements ────────────────────────────────────────
        String billSql = "INSERT INTO bills " +
        	    "(customer_id, customer_name, customer_phone, shipping_address, " +
        	    " subtotal, total_discount, total_tax, total_amount, " +
        	    " payment_method, order_status, payment_status, bill_date) " +
        	    "VALUES (?,?,?,?, ?,?,?,?, ?,?,?, NOW())";
        String itemSql =
            "INSERT INTO bill_items " +
            "  (bill_id, product_id, product_name, quantity, " +
            "   unit_price, discount_pct, gst_pct, " +
            "   discount_amount, tax_amount, line_total) " +
            "VALUES (?,?,?,?,?,?,?,?,?,?)";
 
        String reduceStock =
            "UPDATE products SET quantity = quantity - ? " +
            "WHERE id = ? AND quantity >= ?";
 
        String clearCart =
            "DELETE FROM cart_items WHERE customer_id = ?";
 
        try (Connection con = DBConnection.getConnection()) {
            con.setAutoCommit(false);
 
            try {
                // ── Step 1: Validate stock for every item ─────────
                for (CartItem ci : cartItems) {
                    String checkSql = "SELECT quantity FROM products WHERE id = ?";
                    try (PreparedStatement ps = con.prepareStatement(checkSql)) {
                        ps.setInt(1, ci.getProductId());
                        ResultSet rs = ps.executeQuery();
                        if (rs.next()) {
                            int available = rs.getInt("quantity");
                            if (available < ci.getQty()) {
                                con.rollback();
                                return -2;
                            }
                        }
                    }
                }
 
                // ── Step 2: Insert bill header ─────────────────────
                int billId;
                try (PreparedStatement ps =
                         con.prepareStatement(billSql, Statement.RETURN_GENERATED_KEYS)) {
                    ps.setInt       (1,  customerId);
                    ps.setString    (2,  customerName);
                    ps.setString    (3,  customerPhone);
                    ps.setString    (4,  "");
                    ps.setBigDecimal(5,  subtotal);
                    ps.setBigDecimal(6,  totalDiscount);
                    ps.setBigDecimal(7,  totalTax);
                    ps.setBigDecimal(8,  totalAmount);
                    ps.setString    (9,  paymentMethod != null ? paymentMethod : "Cash");
                    ps.setString(10, "CONFIRMED");  // order_status
                    ps.setString(11, "PENDING");
                    ps.executeUpdate();
                    ResultSet keys = ps.getGeneratedKeys();
                    if (!keys.next()) { con.rollback(); return -1; }
                    billId = keys.getInt(1);
                }
 
                // ── Step 3 & 4: Insert line items + reduce stock ───
                try (PreparedStatement itemPs  = con.prepareStatement(itemSql);
                     PreparedStatement stockPs = con.prepareStatement(reduceStock)) {
 
                    for (CartItem ci : cartItems) {
                        BigDecimal base  = BigDecimal.valueOf(ci.getPrice())
                                                     .multiply(BigDecimal.valueOf(ci.getQty()));
                        BigDecimal disc  = base.multiply(BigDecimal.valueOf(ci.getDiscountPct()))
                                               .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                        BigDecimal after = base.subtract(disc);
                        BigDecimal tax   = after.multiply(BigDecimal.valueOf(ci.getGstPercent()))
                                                .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                        BigDecimal line  = after.add(tax);
 
                        itemPs.setInt       (1,  billId);
                        itemPs.setInt       (2,  ci.getProductId());
                        itemPs.setString    (3,  ci.getProductName());
                        itemPs.setInt       (4,  ci.getQty());
                        itemPs.setBigDecimal(5,  BigDecimal.valueOf(ci.getPrice()));
                        itemPs.setBigDecimal(6,  BigDecimal.valueOf(ci.getDiscountPct()));
                        itemPs.setBigDecimal(7,  BigDecimal.valueOf(ci.getGstPercent()));
                        itemPs.setBigDecimal(8,  disc);
                        itemPs.setBigDecimal(9,  tax);
                        itemPs.setBigDecimal(10, line);
                        itemPs.addBatch();
 
                        stockPs.setInt(1, ci.getQty());
                        stockPs.setInt(2, ci.getProductId());
                        stockPs.setInt(3, ci.getQty());
                        stockPs.addBatch();
                    }
 
                    itemPs.executeBatch();
                    int[] stockResults = stockPs.executeBatch();
 
                    for (int r : stockResults) {
                        if (r == 0) {
                            con.rollback();
                            return -2;
                        }
                    }
                }
 
             // ── Step 5: Clear this customer's cart ─────────────
                try (PreparedStatement ps = con.prepareStatement(clearCart)) {
                    ps.setInt(1, customerId);
                    ps.executeUpdate();
                }

                con.commit();

                // ── Notify customer — order placed ────────────────
                try {
                    com.sibs.dao.CustomerNotificationHelper.send(
                        customerId,
                        "Order Placed Successfully! 🎉 #" + billId,
                        "Your order #" + billId + " has been placed and is being confirmed. " +
                        "We'll keep you updated every step of the way.",
                        "ORDER_PLACED"
                    );
                } catch (Exception _ne) {
                    System.err.println("[BillDAO] Notification failed: " + _ne.getMessage());
                }

                return billId;
 
            } catch (SQLException e) {
                con.rollback();
                e.printStackTrace();
                return -1;
            }
        } catch (SQLException e) {
            e.printStackTrace();
            return -1;
        }
    }
    public Bill getBillById(int billId) throws Exception {
        String sql = "SELECT * FROM bills WHERE bill_id = ?";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return mapBill(rs);
        }
        return null;
    }
    public BigDecimal getDeliveryCharge(int billId) throws Exception {
        String sql = "SELECT delivery_charge FROM bills WHERE bill_id = ?";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getBigDecimal("delivery_charge");
        }
        return BigDecimal.ZERO;
    }

    public List<CartItem> getBillItems(int billId) throws Exception {
    	  String sql = """
    		        SELECT bi.product_id, p.product_name, bi.quantity, bi.unit_price,
    		               COALESCE(p.gst_percent, 0) as gst_percent,
    		               COALESCE(p.image_path, '') as image_path
    		        FROM bill_items bi
    		        JOIN products p ON p.product_id = bi.product_id
    		        WHERE bi.bill_id = ?
    		        AND (bi.item_status IS NULL OR bi.item_status != 'CANCELLED')
    		        """;
        List<CartItem> items = new ArrayList<>();
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                CartItem ci = new CartItem();
                ci.setProductId(rs.getInt("product_id"));
                ci.setProductName(rs.getString("product_name"));
                ci.setQty(rs.getInt("quantity"));
                ci.setPrice(rs.getDouble("unit_price"));
                ci.setGstPercent(rs.getDouble("gst_percent"));
                ci.setImagePath(rs.getString("image_path"));
                items.add(ci);
            }
        }
        return items;
    }
    // ── NEW: Get grand total for a bill (used by RazorpayServlet COD online pay) ──
    /**
     * Returns total_amount + delivery_charge for the given bill.
     * Used by RazorpayServlet.handleCodOnlinePayment() to create a Razorpay order
     * for a COD customer paying online at the doorstep.
     */
    public BigDecimal getBillTotal(int billId) {
        String sql = "SELECT total_amount, COALESCE(delivery_charge, 0) AS delivery_charge " +
                     "FROM bills WHERE bill_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, billId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                BigDecimal total    = rs.getBigDecimal("total_amount");
                BigDecimal delivery = rs.getBigDecimal("delivery_charge");
                if (total    == null) total    = BigDecimal.ZERO;
                if (delivery == null) delivery = BigDecimal.ZERO;
                return total.add(delivery);
            }
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return null; // null signals "bill not found" to the caller
    }
 
    public void updateShippingAddress(int billId, String address) {
        String sql = "UPDATE bills SET shipping_address = ? WHERE bill_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, address);
            ps.setInt(2, billId);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }
 
    public void updateRazorpayDetails(int billId, String rzpOrderId, String rzpPaymentId,
            String rzpSignature, BigDecimal deliveryCharge, Double distanceKm)
            throws SQLException {
        String sql = "UPDATE bills SET razorpay_order_id=?, razorpay_payment_id=?, razorpay_signature=?, " +
                     "delivery_charge=?, distance_km=? WHERE bill_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, rzpOrderId);
            ps.setString(2, rzpPaymentId);
            ps.setString(3, rzpSignature);
            ps.setBigDecimal(4, deliveryCharge != null ? deliveryCharge : BigDecimal.ZERO);
            ps.setDouble(5, distanceKm != null ? distanceKm : 0.0);
            ps.setInt(6, billId);
            ps.executeUpdate();
        }
    }
 
    public void saveDeliveryOtp(int billId, String otp) throws Exception {
        String sql = "UPDATE bills SET delivery_otp=? WHERE bill_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, otp);
            ps.setInt(2, billId);
            ps.executeUpdate();
        }
    }
 
    // ── All bills paginated (admin/staff) ─────────────────────────
    public List<Bill> getAllBillsPaged(String orderFilter, String paymentFilter) {
        List<Bill> list  = new ArrayList<>();
   
 
        StringBuilder sql = new StringBuilder(
            "SELECT * FROM bills WHERE 1=1 ");
        if (orderFilter   != null && !orderFilter.isBlank())
            sql.append("AND order_status = '").append(orderFilter).append("' ");
        if (paymentFilter != null && !paymentFilter.isBlank())
            sql.append("AND payment_status = '").append(paymentFilter).append("' ");
        sql.append("ORDER BY bill_date DESC");
 
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql.toString())) {

            ResultSet rs = ps.executeQuery();
            while (rs.next()) list.add(mapBill(rs));
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 // ── Assignable bills (not yet assigned to any delivery partner) ──
    public List<Bill> getAssignableBills() {
        List<Bill> list = new ArrayList<>();
        String sql =
            "SELECT * FROM bills " +
            "WHERE order_status IN ('PENDING','CONFIRMED','PACKED','PARTIAL_CANCEL') " +
            // PARTIAL_CANCEL = some items cancelled, remaining need delivery assignment
            "AND bill_id NOT IN (" +
            "    SELECT order_id FROM delivery_assignments " +
            "    WHERE delivery_status " +
            "    NOT IN ('CANCELLED','FAILED_ATTEMPT','DELIVERED')" +
            ") " +
            "ORDER BY bill_date DESC";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapBill(rs));
        } catch (SQLException e) {
            e.printStackTrace();
        }
        return list;
    }
    public int countByStatuses(String[] statuses) throws Exception {
        if (statuses == null || statuses.length == 0) return 0;
        StringBuilder sql = new StringBuilder(
            "SELECT COUNT(*) FROM bills WHERE order_status IN (");
        for (int i = 0; i < statuses.length; i++) {
            sql.append(i == 0 ? "?" : ",?");
        }
        sql.append(")");
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql.toString())) {
            for (int i = 0; i < statuses.length; i++)
                ps.setString(i + 1, statuses[i]);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getInt(1) : 0;
        }
    }
 public void updateWalletAmountUsed(int billId, BigDecimal amount) {
        String sql = "UPDATE bills SET wallet_amount_used = ? WHERE bill_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setBigDecimal(1, amount);
            ps.setInt(2, billId);
            ps.executeUpdate();
        } catch (SQLException e) {
            e.printStackTrace();
        }
    }
    // ── Bills for one customer ─────────────────────────────────────
    public List<Bill> getBillsByCustomer(int customerId) {
        List<Bill> list = new ArrayList<>();
        String sql = "SELECT * FROM bills WHERE customer_id = ? ORDER BY bill_date DESC";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) list.add(mapBill(rs));
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 
    // ── Single bill with items ─────────────────────────────────────
    public Bill getBillWithItems(int billId) {
        Bill bill = null;
 
        try (Connection con = DBConnection.getConnection()) {
 
            try (PreparedStatement ps =
                     con.prepareStatement("SELECT * FROM bills WHERE bill_id = ?")) {
 
                ps.setInt(1, billId);
                ResultSet rs = ps.executeQuery();
 
                if (rs.next()) {
                    bill = mapBill(rs);
                    bill.setDeliveryCharge(rs.getBigDecimal("delivery_charge"));
                }
            }
 
            if (bill != null) {
                List<BillItem> items = new ArrayList<>();
 
                try (PreparedStatement ps =
                		con.prepareStatement(
                			    "SELECT * FROM bill_items WHERE bill_id = ? " +
                			    "AND (item_status IS NULL OR item_status != 'CANCELLED')")) {
 
                    ps.setInt(1, billId);
                    ResultSet rs = ps.executeQuery();
 
                    while (rs.next()) {
                        items.add(mapItem(rs));
                    }
                }
 
                bill.setItems(items);
            }
 
        } catch (SQLException e) {
            e.printStackTrace();
        }
 
        return bill;
    }
 
    // ── Update order status ────────────────────────────────────────
    public boolean updateOrderStatus(int billId, String status) {
        String sql = "UPDATE bills SET order_status = ? WHERE bill_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, status);
            ps.setInt   (2, billId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    // ── Update payment status ──────────────────────────────────────
    public boolean updatePaymentStatus(int billId, String status) {
        String sql = "UPDATE bills SET payment_status = ? WHERE bill_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, status);
            ps.setInt   (2, billId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    // ── Cancel bill + restore stock ────────────────────────────────
    public boolean cancelBill(int billId) {
        String cancelSql =
            "UPDATE bills SET order_status = 'CANCELLED', " +
            "payment_status = 'REFUNDED' WHERE bill_id = ?";
 
        String restoreSql =
            "UPDATE products p " +
            "JOIN bill_items bi ON p.id = bi.product_id " +
            "SET p.quantity = p.quantity + bi.quantity " +
            "WHERE bi.bill_id = ?";
 
        try (Connection con = DBConnection.getConnection()) {
            con.setAutoCommit(false);
            try {
                try (PreparedStatement ps = con.prepareStatement(cancelSql)) {
                    ps.setInt(1, billId); ps.executeUpdate();
                }
                try (PreparedStatement ps = con.prepareStatement(restoreSql)) {
                    ps.setInt(1, billId); ps.executeUpdate();
                }
                con.commit();
                return true;
            } catch (SQLException e) {
                con.rollback(); e.printStackTrace(); return false;
            }
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    // ── Today's revenue (PAID bills only) ─────────────────────────
    public BigDecimal getTodayRevenue() {
        String sql =
            "SELECT COALESCE(SUM(total_amount), 0) FROM bills " +
            "WHERE DATE(bill_date) = CURDATE() AND payment_status = 'PAID'";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getBigDecimal(1);
        } catch (SQLException e) { e.printStackTrace(); }
        return BigDecimal.ZERO;
    }
 
    // ── Today's bill count ─────────────────────────────────────────
    public int getTodayCount() {
        String sql = "SELECT COUNT(*) FROM bills WHERE DATE(bill_date) = CURDATE()";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getInt(1);
        } catch (SQLException e) { e.printStackTrace(); }
        return 0;
    }
 
    // ── Mappers ────────────────────────────────────────────────────
    private Bill mapBill(ResultSet rs) throws SQLException {
        Bill b = new Bill();
        b.setBillId         (rs.getInt      ("bill_id"));
        b.setCustomerId     (rs.getInt      ("customer_id"));
        b.setCustomerName   (rs.getString   ("customer_name"));
        b.setCustomerPhone  (rs.getString   ("customer_phone"));
        b.setShippingAddress(rs.getString   ("shipping_address"));
        b.setSubtotal       (rs.getDouble   ("subtotal"));
        b.setTotalDiscount  (rs.getDouble   ("total_discount"));
        b.setTotalTax       (rs.getDouble   ("total_tax"));
        b.setTotalAmount    (rs.getDouble   ("total_amount"));
        b.setBillDate       (rs.getTimestamp("bill_date"));

        String pm  = rs.getString("payment_method");
        String pay = rs.getString("payment_status");
        String ord = rs.getString("order_status");
        b.setPaymentMethod(pm  != null ? pm.trim()                : "");
        b.setPaymentStatus(pay != null ? pay.trim().toUpperCase() : "PENDING");
        b.setOrderStatus  (ord != null ? ord.trim().toUpperCase() : "PENDING");

        // Guard every column that may not exist in older schema versions
        try { b.setNotes          (rs.getString   ("notes"));           } catch (Exception ignored) {}
        try { b.setDeliveryCharge (rs.getBigDecimal("delivery_charge")); } catch (Exception ignored) {}
        try { b.setDistanceKm     (rs.getDouble    ("distance_km"));    } catch (Exception ignored) {}
        try { b.setWalletAmountUsed(rs.getBigDecimal("wallet_amount_used")); } catch (Exception ignored) {}

        return b;
    }
    private BillItem mapItem(ResultSet rs) throws SQLException {
        BillItem i = new BillItem();
        i.setId            (rs.getInt        ("id"));
        i.setBillId        (rs.getInt        ("bill_id"));
        i.setProductId     (rs.getInt        ("product_id"));
        i.setProductName   (rs.getString     ("product_name"));
        i.setQuantity      (rs.getInt        ("quantity"));
        i.setUnitPrice     (rs.getBigDecimal ("unit_price"));
        i.setDiscountPct   (rs.getBigDecimal ("discount_pct"));
        i.setGstPct        (rs.getBigDecimal ("gst_pct"));
        i.setDiscountAmount(rs.getBigDecimal ("discount_amount"));
        i.setTaxAmount     (rs.getBigDecimal ("tax_amount"));
        i.setLineTotal     (rs.getBigDecimal ("line_total"));
        try { i.setItemStatus(rs.getString("item_status")); } catch (Exception ignored) {}
        return i;
    }
}
 