package com.sibs.dao;

import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import com.sibs.model.Product;

public class ProductDAO {

    private String url = "jdbc:mysql://localhost:3306/sibs_db";
    private String user = "root";
    private String password = "dvahida@123";

    protected Connection getConnection() throws SQLException, ClassNotFoundException {
        Class.forName("com.mysql.cj.jdbc.Driver");
        return DriverManager.getConnection(url, user, password);
    }

    // ✅ ADD PRODUCT
    public void addProduct(Product p) throws Exception {
        String sql = "INSERT INTO products(product_name, category, price, quantity, unit, image_path, discount, gst_perscent) VALUES (?, ?, ?, ?, ?, ?, ?, ?)";

        try (Connection conn = getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setString(1, p.getProductName());
            ps.setString(2, p.getCategory());
            ps.setDouble(3, p.getPrice());
            ps.setDouble(4, p.getQuantity());
            ps.setString(5, p.getUnit());
            ps.setString(6, p.getImagePath());
            ps.setDouble(7, p.getDiscount());
            ps.setDouble(8, p.getGstPercent());

            ps.executeUpdate();
        }
    }

    // ✅ GET ALL PRODUCTS
    public List<Product> getAllProducts() throws Exception {
        List<Product> list = new ArrayList<>();
        String sql = "SELECT * FROM products WHERE is_active = 1";

        try (Connection conn = getConnection();
             Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery(sql)) {

            while (rs.next()) {
                Product p = new Product(
                        rs.getInt("id"),
                        rs.getString("product_name"),
                        rs.getDouble("price"),
                        rs.getDouble("quantity"),
                        rs.getString("category"),
                        rs.getString("unit"),
                        rs.getString("image_path"),
                        rs.getDouble("discount"),
                        rs.getDouble("gst_percent")   // ✅ FIXED
                );
                list.add(p);
            }
        }
        return list;
    }

    // ✅ DELETE PRODUCT
    public void deleteProduct(int id) {
        String sql = "DELETE FROM products WHERE id=?";
        try (Connection conn = getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setInt(1, id);
            ps.executeUpdate();
        } catch (Exception e) {
            e.printStackTrace();
        }
    }

    // ✅ UPDATE PRODUCT
    public void updateProduct(Product p) throws Exception {
        String sql = "UPDATE products SET product_name=?, category=?, price=?, quantity=?, unit=?, image_path=?, discount=?, gst_percent=? WHERE id=?";

        try (Connection conn = getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setString(1, p.getProductName());
            ps.setString(2, p.getCategory());
            ps.setDouble(3, p.getPrice());
            ps.setDouble(4, p.getQuantity());
            ps.setString(5, p.getUnit());
            ps.setString(6, p.getImagePath());
            ps.setDouble(7, p.getDiscount());
            ps.setDouble(8, p.getGstPercent());
            ps.setInt(9, p.getId());

            ps.executeUpdate();
        }
    }
    public void reduceStock(int productId, int qty) {
        String sql = "UPDATE products SET quantity = quantity - ? WHERE id = ? AND quantity >= ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, qty);
            ps.setInt(2, productId);
            ps.setInt(3, qty);
            ps.executeUpdate();
        } catch (Exception e) { e.printStackTrace(); }
    }
    // ✅ GET PRODUCT BY ID
    public Product getProductById(int id) {
        String sql = "SELECT * FROM products WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, id);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    Product p = new Product();
                    p.setId(rs.getInt("id"));
                    p.setProductName(rs.getString("product_name")); // adjust column name to match your schema
                    p.setCategory(rs.getString("category"));
                    p.setPrice(rs.getDouble("price"));
                    p.setDiscount(rs.getDouble("discount"));
                    p.setGstPercent(rs.getDouble("gst_percent"));  // adjust column name
                    p.setQuantity(rs.getInt("quantity"));
                    p.setUnit(rs.getString("unit"));
                    String img = rs.getString("image_path");        // adjust column name
                    if (img != null) p.setImagePath(img);
                    return p;
                }
            }
        } catch (Exception e) { e.printStackTrace(); }
        return null;
    }
     
    
    // ✅ LOW STOCK PRODUCTS
    public List<Product> getLowStockProducts() {
        List<Product> list = new ArrayList<>();
        String sql = "SELECT * FROM products WHERE quantity <= 5 AND is_active = 1";

        try (Connection conn = getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {

            while (rs.next()) {
                Product p = new Product(
                        rs.getInt("id"),
                        rs.getString("product_name"),
                        rs.getDouble("price"),
                        rs.getDouble("quantity"),
                        rs.getString("category"),
                        rs.getString("unit"),
                        rs.getString("image_path"),
                        rs.getDouble("discount"),
                        rs.getDouble("gst_percent")   // ✅ FIXED
                );
                list.add(p);
            }

        } catch (Exception e) {
            e.printStackTrace();
        }

        return list;
    }

    // ✅ CHECK DUPLICATE PRODUCT
    public boolean isProductExists(String name) {
        String sql = "SELECT COUNT(*) FROM products WHERE LOWER(product_name)=LOWER(?) AND is_active=1";

        try (Connection conn = getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setString(1, name);
            ResultSet rs = ps.executeQuery();

            if (rs.next()) return rs.getInt(1) > 0;

        } catch (Exception e) {
            e.printStackTrace();
        }
        return false;
    }
}