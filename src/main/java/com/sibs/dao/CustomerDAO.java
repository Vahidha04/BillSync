package com.sibs.dao;

import com.sibs.model.Customer;
import com.sibs.dao.DBConnection;
import com.sibs.dao.*;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;

/**
 * Data Access Object for the customers table.
 */
public class CustomerDAO {

    // ── Create ───────────────────────────────────────────────
	public boolean createCustomer(Customer customer) {
	    System.out.println("DEBUG DAO: inside createCustomer");
	    System.out.println("DEBUG DAO: password = " + customer.getPassword());

	    String sql = "INSERT INTO customers (first_name, last_name, email, phone, gender, address, city, password,username, status) "
	               + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
	    try (Connection conn = DBConnection.getConnection();
	         PreparedStatement ps = conn.prepareStatement(sql)) {

	        ps.setString(1, customer.getFirstName());
	        ps.setString(2, customer.getLastName());
	        ps.setString(3, customer.getEmail());
	        ps.setString(4, customer.getPhone());
	        ps.setString(5, customer.getGender());
	        ps.setString(6, customer.getAddress());
	        ps.setString(7, customer.getCity());
	   
	        ps.setString(8, PasswordUtil.hash(customer.getPassword()));
	        ps.setString(9, customer.getUsername());
	        ps.setString(10, "active");

	        int rows = ps.executeUpdate();
	        System.out.println("DEBUG DAO: rows inserted = " + rows);
	        return rows > 0;

	    } catch (SQLException e) {
	        // ADD this to see exact SQL error:
	        System.out.println("DEBUG DAO ERROR: " + e.getMessage());
	        e.printStackTrace();
	        return false;
	    }
	}
    // ── Read ─────────────────────────────────────────────────
    public List<Customer> getAllCustomers() {
        List<Customer> list = new ArrayList<>();
        String sql = "SELECT * FROM customers ORDER BY first_name";
        try (Connection conn = DBConnection.getConnection();
             Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery(sql)) {

            while (rs.next()) list.add(mapRow(rs));

        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }

    public Customer getCustomerById(int customerId) {
        String sql = "SELECT * FROM customers WHERE id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) {
                Customer c = new Customer();
                c.setId(rs.getInt("id"));
                c.setFirstName(rs.getString("first_name"));
                c.setLastName(rs.getString("last_name"));
                c.setUsername(rs.getString("username"));
                c.setPassword(rs.getString("password")); // preserved!
                c.setEmail(rs.getString("email"));
                c.setPhone(rs.getString("phone"));
                c.setGender(rs.getString("gender"));
                c.setCity(rs.getString("city"));
                c.setAddress(rs.getString("address"));
                c.setStatus(rs.getString("status"));
                return c;
            }
        } catch (Exception e) {
            e.printStackTrace();
        }
        return null;
    }
    public boolean updateCustomer(Customer c) {
        String sql = "UPDATE customers SET first_name=?, last_name=?, username=?, " +
                     "gender=?, phone=?, email=?, city=?, address=? WHERE id=?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, c.getFirstName());
            ps.setString(2, c.getLastName());
            ps.setString(3, c.getUsername());
            ps.setString(4, c.getGender());
            ps.setString(5, c.getPhone());
            ps.setString(6, c.getEmail());
            ps.setString(7, c.getCity());
            ps.setString(8, c.getAddress());
            ps.setInt   (9, c.getId());
            return ps.executeUpdate() > 0;
        } catch (Exception e) {
            e.printStackTrace();
            return false;
        }
    }
    public int countTotal() {
        String sql = "SELECT COUNT(*) FROM customers";
        try (Connection conn = DBConnection.getConnection();
             Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery(sql)) {

            if (rs.next()) return rs.getInt(1);

        } catch (SQLException e) { e.printStackTrace(); }
        return 0;
    }

    // ── Update ───────────────────────────────────────────────
   
    // ── Delete ───────────────────────────────────────────────
    public boolean deleteCustomer(int id) {
    	String sql = "DELETE FROM customers WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setInt(1, id);
            return ps.executeUpdate() > 0;

        } catch (SQLException e) { e.printStackTrace(); return false; }
    }

    // ── Mapper ───────────────────────────────────────────────
    private Customer mapRow(ResultSet rs) throws SQLException {
        Customer c = new Customer();

        c.setId(rs.getInt("id"));   // ✅ CORRECT

        c.setFirstName(rs.getString("first_name"));
        c.setLastName(rs.getString("last_name"));
        c.setEmail(rs.getString("email"));
        c.setPhone(rs.getString("phone"));
        c.setGender(rs.getString("gender"));
        c.setAddress(rs.getString("address"));
        c.setCity(rs.getString("city"));
        c.setUsername(rs.getString("username"));
        c.setPassword(rs.getString("password"));
        c.setStatus(rs.getString("status"));

        return c;
    }

    public boolean usernameExists(String username) {
        String sql = "SELECT 1 FROM customers WHERE username = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, username);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        } catch (SQLException e) { e.printStackTrace(); }
        return false;
    }
    
    public boolean updateProfile(int customerId, String name, String phone,
            String email, String address, String newPassword) {
String sql;
if (newPassword != null) {
sql = "UPDATE customers SET full_name=?, phone=?, email=?, address=?, password=? WHERE customer_id=?";
} else {
sql = "UPDATE customers SET full_name=?, phone=?, email=?, address=? WHERE customer_id=?";
}
try (Connection con = DBConnection.getConnection();
PreparedStatement ps = con.prepareStatement(sql)) {
ps.setString(1, name);
ps.setString(2, phone);
ps.setString(3, email);
ps.setString(4, address);
if (newPassword != null) {
ps.setString(5, newPassword); // hash if you use BCrypt
ps.setInt(6, customerId);
} else {
ps.setInt(5, customerId);
}
return ps.executeUpdate() > 0;
} catch (Exception e) {
e.printStackTrace();
return false;
}
}
    public Customer authenticate(String username, String password) {
        // Try matching by email OR phone as username
    	System.out.println("debug customerdao: trying username= "+username);
        String sql = "SELECT * FROM customers WHERE (email = ? OR phone = ? OR username = ?) AND status = 'active'";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setString(1, username);
            ps.setString(2, username);
          ps.setString(3,username);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                	System.out.println("debug customerdao: customer row found");
                    String stored = rs.getString("password");
                    System.out.println("debug customerdao: stored password= "+stored);
                    // If you hash passwords:
                    if (stored == null) {
                        System.out.println("DEBUG CustomerDAO: password is NULL in DB");
                        return null;
                    }
                    
                    boolean match = PasswordUtil.verify(password, stored);
                    System.out.println("DEBUG CustomerDAO: password match = " + match);
                    
                    if (match) return mapRow(rs);
                    
                } else {
                    System.out.println("DEBUG CustomerDAO: NO customer row found");
                }
            }
        } catch (SQLException e) { e.printStackTrace(); }
        return null;
}}