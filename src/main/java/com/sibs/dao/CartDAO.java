package com.sibs.dao;
 
import com.sibs.model.CartItem;
import java.sql.*;
import java.util.*;
 
public class CartDAO {
 
    public String addOrUpdate(int customerId, int productId,
                              String name, double price,
                              String image, int qty) {
 
        // ── 1. Check available stock ─────────────────────────────
        String stockSql =
            "SELECT p.quantity AS stock, " +
            "       COALESCE(ci.qty, 0) AS already_in_cart " +
            "FROM products p " +
            "LEFT JOIN cart_items ci " +
            "       ON ci.product_id = ? AND ci.customer_id = ? " +
            "WHERE p.id = ?";
 
        try (Connection con = DBConnection.getConnection()) {
 
            int available     = 0;
            int alreadyInCart = 0;
 
            try (PreparedStatement ps = con.prepareStatement(stockSql)) {
                ps.setInt(1, productId);
                ps.setInt(2, customerId);
                ps.setInt(3, productId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) {
                    available     = rs.getInt("stock");
                    alreadyInCart = rs.getInt("already_in_cart");
                }
            }
 
            int totalWanted = alreadyInCart + qty;
            if (totalWanted > available) {
                if (available <= 0)
                    return "SOLD_OUT:" + name + " is sold out!";
                int canAdd = available - alreadyInCart;
                if (canAdd <= 0)
                    return "LIMIT:" + name + " — you already have all available stock in your cart.";
                return "INSUFFICIENT:" + name + " — only " + canAdd + " more available.";
            }
 
            // ── 2. Fetch gst_percent safely ──────────────────────
            double gstPercent = 5.0;
            String gstSql = "SELECT gst_percent FROM products WHERE id = ?";
            try (PreparedStatement ps = con.prepareStatement(gstSql)) {
                ps.setInt(1, productId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) gstPercent = rs.getDouble("gst_percent");
            }
 
            // ── 3. Upsert into cart_items ────────────────────────
            // ON DUPLICATE KEY requires UNIQUE(customer_id, product_id)
            String upsertSql =
                "INSERT INTO cart_items " +
                "    (customer_id, product_id, product_name, price, gst_percent, qty, image_path) " +
                "VALUES (?, ?, ?, ?, ?, ?, ?) " +
                "ON DUPLICATE KEY UPDATE " +
                "    qty        = qty + VALUES(qty), " +
                "    price      = VALUES(price), " +
                "    image_path = VALUES(image_path)";
 
            try (PreparedStatement ps = con.prepareStatement(upsertSql)) {
                ps.setInt   (1, customerId);
                ps.setInt   (2, productId);
                ps.setString(3, name);
                ps.setDouble(4, price);
                ps.setDouble(5, gstPercent);
                ps.setInt   (6, qty);
                ps.setString(7, image);
                int rows = ps.executeUpdate();
                if (rows == 0) {
                    return "ERROR:Insert failed for product " + name;
                }
            }
 
            return null; // ✅ SUCCESS
 
        } catch (SQLException e) {
            e.printStackTrace();
            return "ERROR:Database error — " + e.getMessage();
        }
    }
 
    // ── Update qty with stock validation ─────────────────────────
    public String updateQty(int customerId, int productId, int newQty) {
        if (newQty <= 0) {
            removeItem(customerId, productId);
            return null;
        }
        String stockSql = "SELECT quantity FROM products WHERE id = ?";
        try (Connection con = DBConnection.getConnection()) {
            int stock = 0;
            try (PreparedStatement ps = con.prepareStatement(stockSql)) {
                ps.setInt(1, productId);
                ResultSet rs = ps.executeQuery();
                if (rs.next()) stock = rs.getInt("quantity");
            }
            if (newQty > stock)
                return "Only " + stock + " units available in stock.";
 
            String sql =
                "UPDATE cart_items SET qty = ? " +
                "WHERE customer_id = ? AND product_id = ?";
            try (PreparedStatement ps = con.prepareStatement(sql)) {
                ps.setInt(1, newQty);
                ps.setInt(2, customerId);
                ps.setInt(3, productId);
                ps.executeUpdate();
            }
            return null; // ✅ SUCCESS
 
        } catch (SQLException e) {
            e.printStackTrace();
            return "Error updating quantity.";
        }
    }
 
    // ── Fetch all items for a customer ────────────────────────────
    public List<CartItem> getCartItems(int customerId) {
        List<CartItem> list = new ArrayList<>();
        String sql =
            "SELECT ci.*, p.quantity AS stock " +
            "FROM cart_items ci " +
            "JOIN products p ON ci.product_id = p.id " +
            "WHERE ci.customer_id = ? " +
            "ORDER BY ci.added_at";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                CartItem ci = new CartItem();
                ci.setId         (rs.getInt   ("id"));
                ci.setCustomerId (rs.getInt   ("customer_id"));
                ci.setProductId  (rs.getInt   ("product_id"));
                ci.setProductName(rs.getString("product_name"));
                ci.setPrice      (rs.getDouble("price"));
                ci.setGstPercent (rs.getDouble("gst_percent"));
                ci.setQty        (rs.getInt   ("qty"));
                ci.setImagePath  (rs.getString("image_path"));
                // stock available — useful for viewCart.jsp to warn customer
                ci.setStockAvailable(rs.getInt("stock"));
                list.add(ci);
            }
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 
    // ── Remove single item ─────────────────────────────────────────
    public void removeItem(int customerId, int productId) {
        String sql = "DELETE FROM cart_items WHERE customer_id = ? AND product_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ps.setInt(2, productId);
            ps.executeUpdate();
        } catch (SQLException e) { e.printStackTrace(); }
    }
 
    // ── Clear entire cart ──────────────────────────────────────────
    public void clearCart(int customerId) {
        String sql = "DELETE FROM cart_items WHERE customer_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ps.executeUpdate();
        } catch (SQLException e) { e.printStackTrace(); }
    }
 
    // ── Cart badge count ───────────────────────────────────────────
    public int getCartCount(int customerId) {
        String sql = "SELECT COALESCE(SUM(qty), 0) FROM cart_items WHERE customer_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getInt(1);
        } catch (SQLException e) { e.printStackTrace(); }
        return 0;
    }
}
 