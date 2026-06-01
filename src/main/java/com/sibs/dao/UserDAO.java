package com.sibs.dao;
 
import com.sibs.dao.PasswordUtil;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import com.sibs.model.User;
 
/**
 * Data Access Object for the users table.
 * Roles: admin | staff | viewer | delivery_staff
 */
public class UserDAO {
 
    // ── Authenticate ────────────────────────────────────────
    /**
     * Returns the User if credentials are valid and account is active.
     * Works for ALL roles including delivery_staff.
     */
	public User authenticate(String username, String password) {
	    String sql = "SELECT * FROM users WHERE username = ? " +
	                 "AND status NOT IN ('INACTIVE','PENDING')";
	    try (Connection conn = DBConnection.getConnection();
	         PreparedStatement ps = conn.prepareStatement(sql)) {

	        ps.setString(1, username);
	        ResultSet rs = ps.executeQuery();

	        if (rs.next()) {
	            String stored = rs.getString("password");
	            if (PasswordUtil.verify(password, stored)) {
	                return mapRow(rs);
	            }
	        }
	    } catch (SQLException e) {
	        e.printStackTrace();
	    }
	    return null;
	}
 
    // ── Create ───────────────────────────────────────────────
    /**
     * Inserts a new user. Password is hashed before storing.
     * Supports roles: admin, staff, viewer, delivery_staff
     * Returns true on success, false if username already exists.
     */
    public boolean createUser(User user) {
        String sql = "INSERT INTO users "
                   + "(first_name, last_name, username, email, password, gender, phone, role, status, vehicle_number) "
                   + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
 
            ps.setString(1, user.getFirstName());
            ps.setString(2, user.getLastName());
            ps.setString(3, user.getUsername());
            ps.setString(4, user.getEmail());
            ps.setString(5, PasswordUtil.hash(user.getPassword()));
            ps.setString(6, user.getGender());
            ps.setString(7, user.getPhone());
            ps.setString(8, user.getRole());
            ps.setString(9, user.getStatus());
            ps.setString(10, user.getVehicleNumber()); // null for non-delivery
 
            return ps.executeUpdate() > 0;
 
        } catch (SQLIntegrityConstraintViolationException e) {
            return false; // duplicate username
        } catch (SQLException e) {
            e.printStackTrace();
            return false;
        }
    }
 
    // ── Read ─────────────────────────────────────────────────
 
    /** Returns all users of all roles. */
    public List<User> getAllUsers() {
        List<User> list = new ArrayList<>();
        String sql = "SELECT * FROM users ORDER BY role, first_name";
        try (Connection conn = DBConnection.getConnection();
             Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery(sql)) {
            while (rs.next()) list.add(mapRow(rs));
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 
    /** Returns users filtered by role. */
    public List<User> getUsersByRole(String role) {
        List<User> list = new ArrayList<>();
        String sql = "SELECT * FROM users WHERE role = ? ORDER BY first_name";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, role);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) list.add(mapRow(rs));
            }
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 
    /**
     * Returns all delivery staff from the users table,
     * enriched with pending/completed delivery counts.
     */
    public List<User> getDeliveryStaffWithStats() {
        List<User> list = new ArrayList<>();
        String sql = "SELECT u.*, "
                   + "(SELECT COUNT(*) FROM delivery_assignments da "
                   + " WHERE da.delivery_staff_id = u.id "
                   + " AND da.delivery_status NOT IN ('DELIVERED','FAILED_ATTEMPT')) AS pending_deliveries, "
                   + "(SELECT COUNT(*) FROM delivery_assignments da "
                   + " WHERE da.delivery_staff_id = u.id "
                   + " AND da.delivery_status = 'DELIVERED') AS completed_deliveries "
                   + "FROM users u WHERE u.role = 'delivery_staff' ORDER BY u.first_name";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                User u = mapRow(rs);
                u.setPendingDeliveries(rs.getInt("pending_deliveries"));
                u.setCompletedDeliveries(rs.getInt("completed_deliveries"));
                list.add(u);
            }
        } catch (SQLException e) { e.printStackTrace(); }
        return list;
    }
 
    /** Returns a single user by ID, or null if not found. */
    public User getUserById(int id) {
        String sql = "SELECT * FROM users WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, id);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return mapRow(rs);
        } catch (SQLException e) { e.printStackTrace(); }
        return null;
    }
 
    /** Checks whether a username already exists. */
    public boolean usernameExists(String username) {
        String sql = "SELECT 1 FROM users WHERE username = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, username);
            return ps.executeQuery().next();
        } catch (SQLException e) { e.printStackTrace(); }
        return false;
    }
 
    // ── Update ───────────────────────────────────────────────
 
    /**
     * Updates editable fields. Handles vehicle_number for delivery_staff.
     * Does NOT update password here — use updatePassword separately.
     */
    public boolean updateUser(User user) {
        String sql = "UPDATE users SET first_name=?, last_name=?, email=?, gender=?, phone=?, "
                   + "role=?, status=?, vehicle_number=? WHERE id=?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, user.getFirstName());
            ps.setString(2, user.getLastName());
            ps.setString(3, user.getEmail());
            ps.setString(4, user.getGender());
            ps.setString(5, user.getPhone());
            ps.setString(6, user.getRole());
            ps.setString(7, user.getStatus());
            ps.setString(8, user.getVehicleNumber());
            ps.setInt(9, user.getId());
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    /** Updates delivery staff GPS location (for delivery_staff role). */
    public boolean updateDeliveryLocation(int userId, double lat, double lng) {
        String sql = "UPDATE users SET current_lat=?, current_lng=?, last_location_at=NOW() WHERE id=? AND role='delivery_staff'";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setDouble(1, lat);
            ps.setDouble(2, lng);
            ps.setInt(3, userId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    public boolean isAdminExists() {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                     "SELECT COUNT(*) FROM users WHERE role='admin'");
             ResultSet rs = ps.executeQuery()) {
            if (rs.next()) return rs.getInt(1) > 0;
        } catch (Exception e) { e.printStackTrace(); }
        return false;
    }
 
    /** Updates a user's password (hashes the plain text). */
    public boolean updatePassword(int userId, String newPlainPassword) {
        String sql = "UPDATE users SET password = ? WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, PasswordUtil.hash(newPlainPassword));
            ps.setInt(2, userId);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    // ── Delete ───────────────────────────────────────────────
 
    /** Hard-deletes a user by ID. Returns true on success. */
    public boolean deleteUser(int id) {
        String sql = "DELETE FROM users WHERE id = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, id);
            return ps.executeUpdate() > 0;
        } catch (SQLException e) { e.printStackTrace(); return false; }
    }
 
    // ── Count ────────────────────────────────────────────────
 
    public int countByRole(String role) {
        String sql = "SELECT COUNT(*) FROM users WHERE role = ?";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, role);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) return rs.getInt(1);
        } catch (SQLException e) { e.printStackTrace(); }
        return 0;
    }
 
    // ── Mapper ───────────────────────────────────────────────
    private User mapRow(ResultSet rs) throws SQLException {
        User u = new User();
        u.setId(rs.getInt("id"));
        u.setFirstName(rs.getString("first_name"));
        u.setLastName(rs.getString("last_name"));
        u.setUsername(rs.getString("username"));
        u.setEmail(rs.getString("email"));
        u.setPassword(rs.getString("password"));
        u.setGender(rs.getString("gender"));
        u.setPhone(rs.getString("phone"));
        u.setRole(rs.getString("role"));
        u.setStatus(rs.getString("status"));
        u.setCreatedAt(rs.getTimestamp("created_at"));
 
        // Optional columns — delivery_staff extras
        try { u.setVehicleNumber(rs.getString("vehicle_number")); } catch (SQLException ignored) {}
        try { u.setCurrentLat(rs.getDouble("current_lat")); }      catch (SQLException ignored) {}
        try { u.setCurrentLng(rs.getDouble("current_lng")); }      catch (SQLException ignored) {}
        try { u.setLastLocationAt(rs.getTimestamp("last_location_at")); } catch (SQLException ignored) {}
 
        return u;
    }
}