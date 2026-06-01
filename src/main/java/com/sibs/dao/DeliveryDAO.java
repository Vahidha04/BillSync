package com.sibs.dao;

import com.sibs.model.DeliveryAssignment;
import com.sibs.model.User;

import java.math.BigDecimal;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import java.math.BigDecimal;
import java.sql.*;
 
public class DeliveryDAO {

    // ================================================================
    // LOGIN
    // ================================================================
	public User loginStaff(String username, String passwordPlain) throws SQLException {
	    UserDAO userDAO = new UserDAO();
	    User user = userDAO.authenticate(username, passwordPlain);
	    if (user != null && "delivery_staff".equalsIgnoreCase(user.getRole())) {
	        // Allow login if not explicitly INACTIVE or PENDING
	        String status = user.getStatus();
	        boolean canLogin = status == null
	            || "ACTIVE".equalsIgnoreCase(status)
	            || "ONLINE".equalsIgnoreCase(status)
	            || "OFFLINE".equalsIgnoreCase(status)
	            || "BREAK".equalsIgnoreCase(status);
	        if (canLogin) return user;
	    }
	    return null;
	}
    public int markPickedUpSafe(int assignmentId, int staffUserId) throws SQLException {
        // 1. Fetch payment method + grand total for this assignment
        String infoSql =
            "SELECT b.payment_method, " +
            "       (b.total_amount + COALESCE(b.delivery_charge,0)) AS grand_total, " +
            "       da.delivery_status " +
            "FROM delivery_assignments da " +
            "JOIN bills b ON b.bill_id = da.order_id " +
            "WHERE da.assignment_id = ? AND da.delivery_staff_id = ?";
 
        String payMethod = null;
        BigDecimal grandTotal = BigDecimal.ZERO;
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(infoSql)) {
            ps.setInt(1, assignmentId);
            ps.setInt(2, staffUserId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    payMethod  = rs.getString("payment_method");
                    grandTotal = rs.getBigDecimal("grand_total");
                }
            }
        }
 
        // 2. For COD orders: validate wallet balance before pickup
        boolean isCod = "COD".equalsIgnoreCase(payMethod)
                     || "Cash".equalsIgnoreCase(payMethod)
                     || "Cash on Delivery".equalsIgnoreCase(payMethod);
 
        if (isCod) {
            WalletDAO walletDAO = new WalletDAO();
            if (!walletDAO.isWalletSufficientForCod(staffUserId, grandTotal)) {
                // Auto-offline the staff
                walletDAO.autoOfflineForLowWallet(staffUserId);
                return -1; // caller should show "recharge wallet" message
            }
        }
 
        // 3. Proceed with normal pick-up
        String sql = "UPDATE delivery_assignments " +
                     "SET delivery_status='PICKED_UP', picked_up_at=NOW() " +
                     "WHERE assignment_id=? AND delivery_staff_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, assignmentId);
            ps.setInt(2, staffUserId);
            ps.executeUpdate();
        }
        updateBillFromAssignment(assignmentId, "SHIPPED");
        return 0;
    }
 
    // ================================================================
    // VERIFY OTP AND DELIVER  (patched — adds wallet credit/debit)
    // ================================================================
    public boolean verifyOtpAndDeliver(int assignmentId, int staffUserId, String enteredOtp,
            boolean codCollected, BigDecimal codAmount,
            boolean codPaidOnline) throws SQLException {

        // ── Fetch stored OTP and bill details ──────────────────────────
        String storedOtp;
        int billId;
        BigDecimal deliveryCharge = BigDecimal.ZERO;
        String payMethod = null;

        try (Connection conn = DBConnection.getConnection();
        	     PreparedStatement ps = conn.prepareStatement(
        	         "SELECT b.delivery_otp, da.order_id, " +
        	         "       COALESCE(b.delivery_charge,0) AS delivery_charge, " +
        	         "       b.payment_method " +
        	         "FROM delivery_assignments da " +
        	         "JOIN bills b ON b.bill_id = da.order_id " +
        	         "WHERE da.assignment_id=? AND da.delivery_staff_id=?")) {
        	    ps.setInt(1, assignmentId);
        	    ps.setInt(2, staffUserId);
        	    try (ResultSet rs = ps.executeQuery()) {
        	        if (!rs.next()) return false;
        	        storedOtp      = rs.getString("delivery_otp");
                billId         = rs.getInt("order_id");
                deliveryCharge = rs.getBigDecimal("delivery_charge");
                payMethod      = rs.getString("payment_method");
            }
        }

        if (storedOtp == null || enteredOtp == null || !storedOtp.equals(enteredOtp.trim()))
            return false;

        if (codAmount == null) codAmount = BigDecimal.ZERO;

        // ── Main DB transaction ────────────────────────────────────────
        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        try {
            // Mark assignment delivered
            PreparedStatement ps1 = conn.prepareStatement(
                "UPDATE delivery_assignments " +
                "SET delivery_status='DELIVERED', delivered_at=NOW(), " +
                "    otp_verified=1, cod_collected=?, cod_amount=? " +
                "WHERE assignment_id=?");
            ps1.setBoolean(1, codCollected || codPaidOnline);
            ps1.setBigDecimal(2, codAmount);
            ps1.setInt(3, assignmentId);
            ps1.executeUpdate(); ps1.close();

            // Update bill status
            PreparedStatement ps2 = conn.prepareStatement(
                "UPDATE bills SET order_status='DELIVERED' WHERE bill_id=?");
            ps2.setInt(1, billId);
            ps2.executeUpdate(); ps2.close();

            // Get customer id
            int customerId = 0;
            try (PreparedStatement psCust = conn.prepareStatement(
                    "SELECT customer_id FROM bills WHERE bill_id=?")) {
                psCust.setInt(1, billId);
                try (ResultSet rsCust = psCust.executeQuery()) {
                    if (rsCust.next()) customerId = rsCust.getInt("customer_id");
                }
            }

            // COD cash collected — mark bill paid
            if (codCollected) {
                PreparedStatement ps3 = conn.prepareStatement(
                    "UPDATE bills SET payment_status='PAID' " +
                    "WHERE bill_id=? AND payment_method IN ('COD','Cash','Cash on Delivery')");
                ps3.setInt(1, billId);
                ps3.executeUpdate(); ps3.close();

                PreparedStatement ps4 = conn.prepareStatement(
                    "INSERT INTO payments " +
                    "(order_id, customer_id, payment_method, amount, status, transaction_id, failure_reason) " +
                    "VALUES (?, ?, 'COD', ?, 'SUCCESS', ?, 'Cash collected by delivery staff')");
                ps4.setInt(1, billId);
                ps4.setInt(2, customerId);
                ps4.setBigDecimal(3, codAmount);
                ps4.setString(4, "COD_CASH_" + System.currentTimeMillis());
                ps4.executeUpdate(); ps4.close();
            }

            // COD paid online via QR
            if (codPaidOnline) {
                PreparedStatement ps5 = conn.prepareStatement(
                    "UPDATE bills SET payment_status='PAID', payment_method='Online_COD' " +
                    "WHERE bill_id=? AND payment_status != 'PAID'");
                ps5.setInt(1, billId);
                ps5.executeUpdate(); ps5.close();
            }

            conn.commit();

        } catch (SQLException e) {
            conn.rollback();
            throw e;
        } finally {
            conn.setAutoCommit(true);
            conn.close(); // main connection fully closed here
        }

        // ── WALLET OPERATIONS — runs after main connection is closed ───
        WalletDAO walletDAO = new WalletDAO();

        boolean isCOD = "COD".equalsIgnoreCase(payMethod)
            || "Cash".equalsIgnoreCase(payMethod)
            || "Cash on Delivery".equalsIgnoreCase(payMethod);

        System.out.println("DEBUG wallet ops: isCOD=" + isCOD
            + " codCollected=" + codCollected
            + " codPaidOnline=" + codPaidOnline
            + " codAmount=" + codAmount
            + " deliveryCharge=" + deliveryCharge);

        if (isCOD && codCollected && !codPaidOnline) {
            // DEBIT first — staff collected cash
            if (codAmount.compareTo(BigDecimal.ZERO) > 0) {
                BigDecimal currentBal = walletDAO.getWalletBalance(staffUserId);
                System.out.println("DEBUG: wallet before debit=" + currentBal);
                boolean debited = walletDAO.debitCodCash(staffUserId, codAmount, assignmentId);
                System.out.println("DEBUG: debitCodCash returned=" + debited);
                if (!debited) {
                    System.out.println("DEBUG: forcing debit");
                    walletDAO.forceDebitCodCash(staffUserId, codAmount, assignmentId);
                }
            }
            // CREDIT after debit
            if (deliveryCharge.compareTo(BigDecimal.ZERO) > 0)
                walletDAO.creditDeliveryCharge(staffUserId, deliveryCharge, assignmentId);

        } else if (isCOD && codPaidOnline) {
            // QR paid — just credit earning
            if (deliveryCharge.compareTo(BigDecimal.ZERO) > 0)
                walletDAO.creditDeliveryCharge(staffUserId, deliveryCharge, assignmentId);

        } else if (!isCOD) {
            // Prepaid online — just credit earning
            if (deliveryCharge.compareTo(BigDecimal.ZERO) > 0)
                walletDAO.creditDeliveryCharge(staffUserId, deliveryCharge, assignmentId);
        }

        return true;
    }
    // ── Private helper (copy from your DeliveryDAO) ──────────────────
    private void updateBillFromAssignment(int assignmentId, String newStatus) throws SQLException {
        String sql = "UPDATE bills b " +
                "JOIN delivery_assignments da ON b.bill_id = da.order_id " +
                "SET b.order_status = ? " +
                "WHERE da.assignment_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, newStatus);
            ps.setInt(2, assignmentId);
            ps.executeUpdate();
        }
    }

 
    // ================================================================
    // GET ALL STAFF
    // ================================================================
    public List<User> getAllStaff() throws SQLException {
        return new UserDAO().getDeliveryStaffWithStats();
    }

    // ================================================================
    // ASSIGN ORDER
    // ================================================================
    public int assignOrder(int billId, int staffUserId, int assignedByUserId) throws SQLException {
        String otp = String.format("%06d", new Random().nextInt(999999));
        int assignmentId = -1;

        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        try {
            PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO delivery_assignments (order_id, delivery_staff_id, assigned_by, otp_code) VALUES (?,?,?,?)",
                Statement.RETURN_GENERATED_KEYS);
            ps.setInt(1, billId);
            ps.setInt(2, staffUserId);
            ps.setInt(3, assignedByUserId);
            ps.setString(4, otp);
            ps.executeUpdate();
            ResultSet rs = ps.getGeneratedKeys();
            if (rs.next()) assignmentId = rs.getInt(1);
            rs.close(); ps.close();

            PreparedStatement psOtp = conn.prepareStatement(
                "UPDATE bills SET delivery_otp=? WHERE bill_id=?");
            psOtp.setString(1, otp);
            psOtp.setInt(2, billId);
            psOtp.executeUpdate(); psOtp.close();

            PreparedStatement psUpd = conn.prepareStatement(
            	    "UPDATE bills SET order_status='OUT_FOR_DELIVERY' WHERE bill_id=?");
            psUpd.setInt(1, billId);
            psUpd.executeUpdate(); psUpd.close();

            conn.commit();
        } catch (SQLException e) {
            conn.rollback();
            throw e;
        } finally {
            conn.setAutoCommit(true);
            conn.close();
        }
        return assignmentId;
    }

    // ================================================================
    // GET ASSIGNMENTS BY STAFF
    // ================================================================
    public List<DeliveryAssignment> getAssignmentsByStaff(int staffUserId) throws SQLException {
        String sql = "SELECT da.*, "
                + "u.first_name AS staff_name, u.phone AS staff_phone, "
                + "b.customer_name, b.customer_phone, "
                + "b.shipping_address AS delivery_address, "
                + "'' AS delivery_city, "
                + "b.payment_method, "
                + "(b.total_amount + COALESCE(b.delivery_charge, 0)) AS grand_total, "
                + "b.order_status "
                + "FROM delivery_assignments da "
                + "JOIN users u ON da.delivery_staff_id = u.id "
                + "JOIN bills b ON da.order_id = b.bill_id "
                + "WHERE da.delivery_staff_id = ? "
                + "AND da.delivery_status NOT IN ('DELIVERED', 'CANCELLED') "  // ← ADD THIS
                + "ORDER BY da.assigned_at DESC";
        return fetchAssignments(sql, staffUserId);
    }

    // ================================================================
    // GET ASSIGNMENT BY ID
    // ================================================================
    public DeliveryAssignment getAssignmentById(int assignmentId, int staffUserId) throws SQLException {
        String sql = "SELECT da.*, "
                + "u.first_name AS staff_name, u.phone AS staff_phone, "
                + "b.customer_name, b.customer_phone, "
                + "b.shipping_address AS delivery_address, "
                + "'' AS delivery_city, "
                + "b.payment_method, "
                + "(b.total_amount + COALESCE(b.delivery_charge, 0)) AS grand_total, "
                + "b.order_status "
                + "FROM delivery_assignments da "
                + "JOIN users u ON da.delivery_staff_id = u.id "
                + "JOIN bills b ON da.order_id = b.bill_id "
                + "WHERE da.assignment_id = ? AND da.delivery_staff_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, assignmentId);
            ps.setInt(2, staffUserId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) return mapAssignment(rs);
            }
        }
        return null;
    }

    // ================================================================
    // GET ALL ASSIGNMENTS (admin)
    // ================================================================
    public List<DeliveryAssignment> getAllAssignments() throws SQLException {
        String sql = "SELECT da.*, "
                + "u.first_name AS staff_name, u.phone AS staff_phone, "
                + "b.customer_name, b.customer_phone, "
                + "b.shipping_address AS delivery_address, "
                + "'' AS delivery_city, "
                + "b.payment_method, "
                + "(b.total_amount + COALESCE(b.delivery_charge, 0)) AS grand_total, "
                + "b.order_status "
                + "FROM delivery_assignments da "
                + "JOIN users u ON da.delivery_staff_id = u.id "
                + "JOIN bills b ON da.order_id = b.bill_id "
                + "ORDER BY da.assigned_at DESC";
        List<DeliveryAssignment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapAssignment(rs));
        }
        return list;
    }

    // ================================================================
    // MARK PICKED UP
    // ================================================================
    public void markPickedUp(int assignmentId, int staffUserId) throws SQLException {
        String sql = "UPDATE delivery_assignments SET delivery_status='PICKED_UP', picked_up_at=NOW() "
                   + "WHERE assignment_id=? AND delivery_staff_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, assignmentId);
            ps.setInt(2, staffUserId);
            ps.executeUpdate();
        }
        updateBillFromAssignment(assignmentId, "SHIPPED");
    }

    // ================================================================
    // MARK OUT FOR DELIVERY
    // ================================================================
    public void markOutForDelivery(int assignmentId, int staffUserId) throws SQLException {
        String sql = "UPDATE delivery_assignments SET delivery_status='OUT_FOR_DELIVERY' "
                   + "WHERE assignment_id=? AND delivery_staff_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, assignmentId);
            ps.setInt(2, staffUserId);
            ps.executeUpdate();
        }
        updateBillFromAssignment(assignmentId, "OUT_FOR_DELIVERY");
    }

    
    // ================================================================
    // CHECK IF CUSTOMER PAID ONLINE
    // ================================================================
    public boolean checkIfCustomerPaidOnline(int assignmentId) throws SQLException {
        String sql = "SELECT b.payment_status, b.payment_method, da.cod_collected "
                   + "FROM delivery_assignments da "
                   + "JOIN bills b ON b.bill_id = da.order_id "
                   + "WHERE da.assignment_id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, assignmentId);
            ResultSet rs = ps.executeQuery();
            if (!rs.next()) return false;
            String payStatus  = rs.getString("payment_status");
            String payMethod  = rs.getString("payment_method");
            boolean collected = rs.getBoolean("cod_collected");
            return "PAID".equalsIgnoreCase(payStatus)
                && !"COD".equalsIgnoreCase(payMethod)
                && !"Cash".equalsIgnoreCase(payMethod)
                && !"Cash on Delivery".equalsIgnoreCase(payMethod)
                && !collected;
        }
    }

    // ================================================================
    // MARK COD PAID BY QR
    // ================================================================
    public boolean markCodPaidByQr(int assignmentId, int staffUserId) throws SQLException {
        int billId;
        int customerId = 0;
        BigDecimal amount = BigDecimal.ZERO;

        // No staff ID check here — already authenticated via session
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                "SELECT da.order_id, b.customer_id, "
              + "(b.total_amount + COALESCE(b.delivery_charge,0)) AS grand_total "
              + "FROM delivery_assignments da "
              + "JOIN bills b ON b.bill_id = da.order_id "
              + "WHERE da.assignment_id = ?")) {
            ps.setInt(1, assignmentId);
            ResultSet rs = ps.executeQuery();
            if (!rs.next()) {
                System.out.println("DEBUG markCodPaidByQr: no row for assignmentId=" + assignmentId);
                return false;
            }
            billId     = rs.getInt("order_id");
            customerId = rs.getInt("customer_id");
            amount     = rs.getBigDecimal("grand_total");
            rs.close();
        }

        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        try {
            // Mark bill as paid online
            PreparedStatement ps1 = conn.prepareStatement(
                "UPDATE bills SET payment_status='PAID', payment_method='Online_COD' WHERE bill_id=?");
            ps1.setInt(1, billId);
            ps1.executeUpdate(); ps1.close();

            // Store cod_amount on assignment (do NOT set cod_collected=1 yet)
            PreparedStatement ps2 = conn.prepareStatement(
                "UPDATE delivery_assignments SET cod_amount=? WHERE assignment_id=?");
            ps2.setBigDecimal(1, amount);
            ps2.setInt(2, assignmentId);
            ps2.executeUpdate(); ps2.close();

            // Insert payment record
            PreparedStatement ps3 = conn.prepareStatement(
                "INSERT INTO payments "
              + "(order_id, customer_id, payment_method, amount, status, transaction_id, failure_reason) "
              + "VALUES (?, ?, 'Online_COD', ?, 'SUCCESS', ?, 'Paid via QR at delivery')");
            ps3.setInt(1, billId);
            ps3.setInt(2, customerId);
            ps3.setBigDecimal(3, amount);
            ps3.setString(4, "QR_DOOR_" + System.currentTimeMillis());
            ps3.executeUpdate(); ps3.close();

            conn.commit();
            return true;

        } catch (SQLException e) {
            conn.rollback();
            System.out.println("DEBUG markCodPaidByQr ROLLBACK: " + e.getMessage());
            throw e;
        } finally {
            conn.setAutoCommit(true);
            conn.close();
        }
    }

    // ================================================================
    // GET ORDER PRODUCTS
    // ================================================================
    public List<java.util.Map<String, Object>> getOrderProducts(int orderId) throws SQLException {
    	 String sql = "SELECT bi.product_name, bi.quantity, bi.unit_price, "
                 + "(bi.quantity * bi.unit_price) AS line_total "
                 + "FROM bill_items bi WHERE bi.bill_id = ? "
                 + "AND (bi.item_status IS NULL OR bi.item_status != 'CANCELLED')";
        List<java.util.Map<String, Object>> products = new java.util.ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    java.util.Map<String, Object> p = new java.util.LinkedHashMap<>();
                    p.put("name",      rs.getString("product_name"));
                    p.put("qty",       rs.getInt("quantity"));
                    p.put("unitPrice", rs.getBigDecimal("unit_price"));
                    p.put("lineTotal", rs.getBigDecimal("line_total"));
                    products.add(p);
                }
            }
        }
        return products;
    }

    // ================================================================
    // GET DELIVERY CHARGES EARNED
    // ================================================================
    public BigDecimal getDeliveryChargesEarned(int staffUserId) throws SQLException {
        String sql = "SELECT COALESCE(SUM(b.delivery_charge),0) AS earned "
                   + "FROM delivery_assignments da "
                   + "JOIN bills b ON b.bill_id = da.order_id "
                   + "WHERE da.delivery_staff_id=? "
                   + "AND da.delivery_status='DELIVERED' "
                   + "AND DATE(da.delivered_at)=CURDATE()";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffUserId);
            ResultSet rs = ps.executeQuery();
            return rs.next() ? rs.getBigDecimal("earned") : BigDecimal.ZERO;
        }
    }

    // ================================================================
    // UPDATE STAFF LOCATION
    // ================================================================
    public void updateStaffLocation(int staffUserId, double lat, double lng) throws SQLException {
        new UserDAO().updateDeliveryLocation(staffUserId, lat, lng);
    }

    // ── Private helpers ──────────────────────────────────────────────

    

    private List<DeliveryAssignment> fetchAssignments(String sql, int param) throws SQLException {
        List<DeliveryAssignment> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, param);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) list.add(mapAssignment(rs));
            }
        }
        return list;
    }

    private DeliveryAssignment mapAssignment(ResultSet rs) throws SQLException {
        DeliveryAssignment a = new DeliveryAssignment();
        a.setAssignmentId(rs.getInt("assignment_id"));
        a.setOrderId(rs.getInt("order_id"));
        a.setDeliveryStaffId(rs.getInt("delivery_staff_id"));
        a.setStaffName(rs.getString("staff_name"));
        a.setStaffPhone(rs.getString("staff_phone"));
        a.setAssignedAt(rs.getTimestamp("assigned_at"));
        a.setPickedUpAt(rs.getTimestamp("picked_up_at"));
        a.setDeliveredAt(rs.getTimestamp("delivered_at"));
        a.setDeliveryStatus(rs.getString("delivery_status"));
        a.setCodCollected(rs.getBoolean("cod_collected"));
        a.setCodAmount(rs.getBigDecimal("cod_amount"));
        a.setDeliveryNotes(rs.getString("delivery_notes"));
        a.setOtpCode(rs.getString("otp_code"));
        a.setOtpVerified(rs.getBoolean("otp_verified"));
        a.setCustomerName(rs.getString("customer_name"));
        a.setCustomerPhone(rs.getString("customer_phone"));
        a.setDeliveryAddress(rs.getString("delivery_address"));
        a.setDeliveryCity(rs.getString("delivery_city"));
        a.setPaymentMethod(rs.getString("payment_method"));
        a.setGrandTotal(rs.getBigDecimal("grand_total"));
        a.setOrderStatus(rs.getString("order_status"));
        return a;
    }
}