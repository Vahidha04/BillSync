package com.sibs.dao;
 
import com.sibs.model.Order;
import com.sibs.model.OrderItem;
import com.sibs.model.OrderRequest;
import com.sibs.dao.DBConnection;
 
import java.math.BigDecimal;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
 
public class OrderDAO {
 
    // ================================================================
    // CREATE ORDER  (called after Razorpay payment success)
    // ================================================================
    public int createOrder(Order order, List<OrderItem> items) throws SQLException {
        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        int generatedOrderId = -1;
 
        String orderSql = "INSERT INTO orders (customer_id, total_amount, delivery_charge, distance_km, " +
                "customer_lat, customer_lng, payment_method, payment_status, " +
                "razorpay_order_id, razorpay_payment_id, razorpay_signature, order_status, " +
                "delivery_address, delivery_city, delivery_phone, notes) " +
                "VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)";
 
        String itemSql  = "INSERT INTO order_items (order_id, product_id, product_name, quantity, unit_price, subtotal) " +
                "VALUES (?,?,?,?,?,?)";
 
        String trackSql = "INSERT INTO order_tracking (order_id, status, updated_by_role, remarks) " +
                "VALUES (?, 'PLACED', 'SYSTEM', 'Order placed successfully')";
 
        String stockSql = "UPDATE products SET quantity = quantity - ? WHERE product_id = ? AND quantity >= ?";
 
        try {
            // 1. Insert order
            PreparedStatement ps = conn.prepareStatement(orderSql, Statement.RETURN_GENERATED_KEYS);
            ps.setInt(1,    order.getCustomerId());
            ps.setBigDecimal(2, order.getTotalAmount());
            ps.setBigDecimal(3, order.getDeliveryCharge());
            ps.setDouble(4,    order.getDistanceKm());
            ps.setDouble(5,    order.getCustomerLat());
            ps.setDouble(6,    order.getCustomerLng());
            ps.setString(7,    order.getPaymentMethod());
            ps.setString(8,    order.getPaymentStatus());
            ps.setString(9,    order.getRazorpayOrderId());
            ps.setString(10,   order.getRazorpayPaymentId());
            ps.setString(11,   order.getRazorpaySignature());
            ps.setString(12,   order.getOrderStatus() != null ? order.getOrderStatus() : "PLACED");
            ps.setString(13,   order.getDeliveryAddress());
            ps.setString(14,   order.getDeliveryCity());
            ps.setString(15,   order.getDeliveryPhone());
            ps.setString(16,   order.getNotes());
            ps.executeUpdate();
 
            ResultSet rs = ps.getGeneratedKeys();
            if (rs.next()) generatedOrderId = rs.getInt(1);
            rs.close(); ps.close();
 
            // 2. Insert items & reduce stock
            PreparedStatement psi   = conn.prepareStatement(itemSql);
            PreparedStatement psStk = conn.prepareStatement(stockSql);
            for (OrderItem item : items) {
                psi.setInt(1,    generatedOrderId);
                psi.setInt(2,    item.getProductId());
                psi.setString(3, item.getProductName());
                psi.setInt(4,    item.getQuantity());
                psi.setBigDecimal(5, item.getUnitPrice());
                psi.setBigDecimal(6, item.getSubtotal());
                psi.addBatch();
 
                psStk.setInt(1, item.getQuantity());
                psStk.setInt(2, item.getProductId());
                psStk.setInt(3, item.getQuantity());
                psStk.addBatch();
            }
            psi.executeBatch();   psi.close();
            psStk.executeBatch(); psStk.close();
 
            // 3. Insert first tracking entry
            PreparedStatement pst = conn.prepareStatement(trackSql);
            pst.setInt(1, generatedOrderId);
            pst.executeUpdate(); pst.close();
 
            conn.commit();
        } catch (SQLException e) {
            conn.rollback();
            throw e;
        } finally {
            conn.setAutoCommit(true);
            conn.close();
        }
        return generatedOrderId;
    }
 
    // ================================================================
    // UPDATE RAZORPAY PAYMENT DETAILS (called from payment callback)
    // ================================================================
    public void updatePaymentDetails(String rzpOrderId, String rzpPaymentId,
                                     String rzpSignature, String paymentStatus) throws SQLException {
        String sql = "UPDATE orders SET razorpay_payment_id=?, razorpay_signature=?, payment_status=? " +
                "WHERE razorpay_order_id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, rzpPaymentId);
            ps.setString(2, rzpSignature);
            ps.setString(3, paymentStatus);
            ps.setString(4, rzpOrderId);
            ps.executeUpdate();
        }
    }
 
    // ================================================================
    // GET SINGLE ORDER (with items)
    // ================================================================
    public Order getOrderById(int orderId) throws SQLException {
        String sql = "SELECT o.*, c.username AS customer_name, c.email AS customer_email " +
                "FROM orders o " +
                "JOIN customers c ON o.customer_id = c.id " +
                "WHERE o.order_id = ?";
        Order order = null;
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                order = mapOrder(rs);
            }
            rs.close();
        }
        if (order != null) {
            order.setItems(getOrderItems(orderId));
        }
        return order;
    }
 
    // ================================================================
    // GET ALL ORDERS FOR A CUSTOMER
    // ================================================================
    public List<Order> getOrdersByCustomer(int customerId) throws SQLException {
        String sql = "SELECT o.*, c.username AS customer_name, c.email AS customer_email " +
                "FROM orders o JOIN customers c ON o.customer_id = c.id " +
                "WHERE o.customer_id = ? ORDER BY o.order_date DESC";
        List<Order> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) list.add(mapOrder(rs));
            rs.close();
        }
        return list;
    }
 
    // ================================================================
    // GET ALL ORDERS (admin/staff)
    // ================================================================
    public List<Order> getAllOrders() throws SQLException {
        String sql = "SELECT o.*, c.username AS customer_name, c.email AS customer_email " +
                "FROM orders o JOIN customers c ON o.customer_id = c.id " +
                "ORDER BY o.order_date DESC";
        List<Order> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapOrder(rs));
        }
        return list;
    }
 
    // ================================================================
    // GET ORDERS BY STATUS (for staff — packed/shipped)
    // ================================================================
    public List<Order> getOrdersByStatus(String status) throws SQLException {
        String sql = "SELECT o.*, c.username AS customer_name, c.email AS customer_email " +
                "FROM orders o JOIN customers c ON o.customer_id = c.id " +
                "WHERE o.order_status = ? ORDER BY o.order_date DESC";
        List<Order> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, status);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) list.add(mapOrder(rs));
            rs.close();
        }
        return list;
    }
 
    // ================================================================
    // UPDATE ORDER STATUS (admin or staff)
    // ================================================================
    public void updateOrderStatus(int orderId, String newStatus,
                                   String updatedByRole, int updatedById, String remarks) throws SQLException {
        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        try {
            PreparedStatement ps1 = conn.prepareStatement(
                    "UPDATE orders SET order_status=? WHERE order_id=?");
            ps1.setString(1, newStatus);
            ps1.setInt(2, orderId);
            ps1.executeUpdate(); ps1.close();
 
            PreparedStatement ps2 = conn.prepareStatement(
                    "INSERT INTO order_tracking (order_id, status, updated_by_role, updated_by_id, remarks) VALUES (?,?,?,?,?)");
            ps2.setInt(1, orderId);
            ps2.setString(2, newStatus);
            ps2.setString(3, updatedByRole);
            ps2.setInt(4, updatedById);
            ps2.setString(5, remarks);
            ps2.executeUpdate(); ps2.close();
 
            conn.commit();
        } catch (SQLException e) {
            conn.rollback(); throw e;
        } finally {
            conn.setAutoCommit(true); conn.close();
        }
    }
 
    // ================================================================
    // GET TRACKING HISTORY FOR AN ORDER
    // ================================================================
    public List<String[]> getTrackingHistory(int orderId) throws SQLException {
        String sql = "SELECT status, updated_by_role, remarks, tracking_time " +
                "FROM order_tracking WHERE order_id=? ORDER BY tracking_time ASC";
        List<String[]> history = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                history.add(new String[]{
                        rs.getString("status"),
                        rs.getString("updated_by_role"),
                        rs.getString("remarks"),
                        rs.getString("tracking_time")
                });
            }
            rs.close();
        }
        return history;
    }
 
    // ================================================================
    // SUBMIT CUSTOMER REQUEST (cancel / replace / refund)
    // ================================================================
    public void submitRequest(OrderRequest req) throws SQLException {
        String sql = "INSERT INTO order_requests (order_id, customer_id, request_type, reason) VALUES (?,?,?,?)";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, req.getOrderId());
            ps.setInt(2, req.getCustomerId());
            ps.setString(3, req.getRequestType());
            ps.setString(4, req.getReason());
            ps.executeUpdate();
        }
    }
 
    // ================================================================
    // GET ALL PENDING REQUESTS (admin)
    // ================================================================
    public List<OrderRequest> getPendingRequests() throws SQLException {
        String sql = "SELECT r.*, c.username AS customer_name " +
                "FROM order_requests r JOIN customers c ON r.customer_id = c.id " +
                "WHERE r.status = 'PENDING' ORDER BY r.requested_at DESC";
        List<OrderRequest> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapRequest(rs));
        }
        return list;
    }
 
    // ================================================================
    // GET ALL REQUESTS (admin — all statuses)
    // ================================================================
    public List<OrderRequest> getAllRequests() throws SQLException {
    	 String sql =
    		        // Whole-order requests
    		        "SELECT r.request_id AS id, r.order_id AS bill_id, r.request_type, r.reason, " +
    		        "       r.status, r.requested_at AS created_at, b.customer_name, " +
    		        "       'ORDER' AS source " +
    		        "FROM order_requests r JOIN bills b ON b.bill_id = r.order_id " +
    		        "UNION ALL " +
    		        // Item-level requests
    		        "SELECT oir.id, oir.bill_id, oir.request_type, oir.reason, " +
    		        "       oir.status, oir.created_at, b.customer_name, " +
    		        "       'ITEM' AS source " +
    		        "FROM order_item_requests oir JOIN bills b ON b.bill_id = oir.bill_id " +
    		        "ORDER BY created_at DESC LIMIT 300";
        List<OrderRequest> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) list.add(mapRequest(rs));
        }
        return list;
    }
 
    // ================================================================
    // GET REQUESTS FOR A CUSTOMER
    // ================================================================
    public List<OrderRequest> getRequestsByCustomer(int customerId) throws SQLException {
        String sql = "SELECT r.*, c.username AS customer_name " +
                "FROM order_requests r JOIN customers c ON r.customer_id = c.id " +
                "WHERE r.customer_id = ? ORDER BY r.requested_at DESC";
        List<OrderRequest> list = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) list.add(mapRequest(rs));
            rs.close();
        }
        return list;
    }
 
    // ================================================================
    // RESOLVE REQUEST (admin approve / reject)
    // ================================================================
    public void resolveRequest(int requestId, String newStatus, String adminRemarks, int adminId) throws SQLException {
        Connection conn = DBConnection.getConnection();
        conn.setAutoCommit(false);
        try {
            // 1. Update request
            PreparedStatement ps1 = conn.prepareStatement(
                    "UPDATE order_requests SET status=?, admin_remarks=?, resolved_at=NOW(), resolved_by=? WHERE request_id=?");
            ps1.setString(1, newStatus);
            ps1.setString(2, adminRemarks);
            ps1.setInt(3, adminId);
            ps1.setInt(4, requestId);
            ps1.executeUpdate(); ps1.close();
 
            // 2. If APPROVED cancel, update order status
            PreparedStatement psGet = conn.prepareStatement(
                    "SELECT order_id, request_type FROM order_requests WHERE request_id=?");
            psGet.setInt(1, requestId);
            ResultSet rs = psGet.executeQuery();
            if (rs.next()) {
                int orderId = rs.getInt("order_id");
                String reqType = rs.getString("request_type");
                if ("APPROVED".equals(newStatus)) {
                    String newOrderStatus = "CANCEL".equals(reqType) ? "CANCELLED" : null;
                    if (newOrderStatus != null) {
                        PreparedStatement psUpd = conn.prepareStatement(
                                "UPDATE orders SET order_status=? WHERE order_id=?");
                        psUpd.setString(1, newOrderStatus);
                        psUpd.setInt(2, orderId);
                        psUpd.executeUpdate(); psUpd.close();
 
                        // Tracking entry
                        PreparedStatement psTrk = conn.prepareStatement(
                                "INSERT INTO order_tracking (order_id, status, updated_by_role, updated_by_id, remarks) VALUES (?,?,?,?,?)");
                        psTrk.setInt(1, orderId);
                        psTrk.setString(2, newOrderStatus);
                        psTrk.setString(3, "ADMIN");
                        psTrk.setInt(4, adminId);
                        psTrk.setString(5, "Cancellation approved by admin");
                        psTrk.executeUpdate(); psTrk.close();
                    }
                    // For REFUND: mark payment_status = REFUNDED
                    if ("REFUND".equals(reqType)) {
                        PreparedStatement psRef = conn.prepareStatement(
                                "UPDATE orders SET payment_status='REFUNDED' WHERE order_id=?");
                        psRef.setInt(1, orderId);
                        psRef.executeUpdate(); psRef.close();
                    }
                    // Restore stock on cancel
                    if ("CANCEL".equals(reqType)) {
                        PreparedStatement psStk = conn.prepareStatement(
                                "UPDATE products p " +
                                "JOIN order_items oi ON p.product_id = oi.product_id " +
                                "SET p.quantity = p.quantity + oi.quantity " +
                                "WHERE oi.order_id = ?");
                        psStk.setInt(1, orderId);
                        psStk.executeUpdate(); psStk.close();
                    }
                }
            }
            rs.close(); psGet.close();
 
            conn.commit();
        } catch (SQLException e) {
            conn.rollback(); throw e;
        } finally {
            conn.setAutoCommit(true); conn.close();
        }
    }
 
    // ================================================================
    // HELPERS
    // ================================================================
    public int countPendingRequests() throws SQLException {
        String sql =
            "SELECT " +
            "  (SELECT COUNT(*) FROM order_requests WHERE status='PENDING') + " +
            "  (SELECT COUNT(*) FROM order_item_requests WHERE status='PENDING') AS total";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            return rs.next() ? rs.getInt("total") : 0;
        }
    }
    private List<OrderItem> getOrderItems(int orderId) throws SQLException {
        String sql = "SELECT * FROM order_items WHERE order_id=?";
        List<OrderItem> items = new ArrayList<>();
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, orderId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                OrderItem item = new OrderItem();
                item.setItemId(rs.getInt("item_id"));
                item.setOrderId(rs.getInt("order_id"));
                item.setProductId(rs.getInt("product_id"));
                item.setProductName(rs.getString("product_name"));
                item.setQuantity(rs.getInt("quantity"));
                item.setUnitPrice(rs.getBigDecimal("unit_price"));
                item.setSubtotal(rs.getBigDecimal("subtotal"));
                items.add(item);
            }
            rs.close();
        }
        return items;
    }
 
    private Order mapOrder(ResultSet rs) throws SQLException {
        Order o = new Order();
        o.setOrderId(rs.getInt("order_id"));
        o.setCustomerId(rs.getInt("customer_id"));
        o.setCustomerName(rs.getString("customer_name"));
        o.setCustomerEmail(rs.getString("customer_email"));
        o.setOrderDate(rs.getTimestamp("order_date"));
        o.setTotalAmount(rs.getBigDecimal("total_amount"));
        o.setDeliveryCharge(rs.getBigDecimal("delivery_charge"));
        o.setDistanceKm(rs.getDouble("distance_km"));
        o.setCustomerLat(rs.getDouble("customer_lat"));
        o.setCustomerLng(rs.getDouble("customer_lng"));
        o.setPaymentMethod(rs.getString("payment_method"));
        o.setPaymentStatus(rs.getString("payment_status"));
        o.setRazorpayOrderId(rs.getString("razorpay_order_id"));
        o.setRazorpayPaymentId(rs.getString("razorpay_payment_id"));
        o.setRazorpaySignature(rs.getString("razorpay_signature"));
        o.setOrderStatus(rs.getString("order_status"));
        o.setDeliveryAddress(rs.getString("delivery_address"));
        o.setDeliveryCity(rs.getString("delivery_city"));
        o.setDeliveryPhone(rs.getString("delivery_phone"));
        o.setNotes(rs.getString("notes"));
        o.setCreatedAt(rs.getTimestamp("created_at"));
        o.setUpdatedAt(rs.getTimestamp("updated_at"));
        return o;
    }
 
    private OrderRequest mapRequest(ResultSet rs) throws SQLException {
        OrderRequest r = new OrderRequest();
        r.setRequestId(rs.getInt("request_id"));
        r.setOrderId(rs.getInt("order_id"));
        r.setCustomerId(rs.getInt("customer_id"));
        r.setCustomerName(rs.getString("customer_name"));
        r.setRequestType(rs.getString("request_type"));
        r.setReason(rs.getString("reason"));
        r.setStatus(rs.getString("status"));
        r.setAdminRemarks(rs.getString("admin_remarks"));
        r.setRequestedAt(rs.getTimestamp("requested_at"));
        r.setResolvedAt(rs.getTimestamp("resolved_at"));
        r.setResolvedBy(rs.getInt("resolved_by"));
        return r;
    }
}