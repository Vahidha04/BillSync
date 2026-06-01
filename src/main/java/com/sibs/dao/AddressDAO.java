package com.sibs.dao;

import com.sibs.model.CustomerAddress;
import com.sibs.dao.DBConnection;

import java.sql.*;
import java.util.ArrayList;
import java.util.List;

public class AddressDAO {

    // ── Get all addresses for a customer ──────────────────────────
    public List<CustomerAddress> getAddresses(int customerId) {
        List<CustomerAddress> list = new ArrayList<>();
        String sql = "SELECT * FROM customer_addresses WHERE customer_id = ? ORDER BY is_default DESC, id ASC";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            while (rs.next()) {
                CustomerAddress a = new CustomerAddress();
                a.setId(rs.getInt("id"));
                a.setCustomerId(rs.getInt("customer_id"));
                a.setLabel(rs.getString("label"));
                a.setAddressText(rs.getString("address_text"));
                a.setDefault(rs.getBoolean("is_default"));
                list.add(a);
            }
        } catch (Exception e) {
            System.err.println("AddressDAO.getAddresses ERROR: " + e.getMessage());
            e.printStackTrace();
        }
        return list;
    }

    // ── Add a new address ─────────────────────────────────────────
    public boolean addAddress(int customerId, String label, String addressText, boolean isDefault) {
        String sql = "INSERT INTO customer_addresses (customer_id, label, address_text, is_default) " +
                     "VALUES (?, ?, ?, ?)";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt    (1, customerId);
            ps.setString (2, label);
            ps.setString (3, addressText);
            ps.setBoolean(4, isDefault);
            return ps.executeUpdate() > 0;
        } catch (Exception e) {
            e.printStackTrace();
            return false;
        }
    }
    // ── Remove an address ─────────────────────────────────────────
    public boolean removeAddress(int addressId, int customerId) {
        String sql = "DELETE FROM customer_addresses WHERE id = ? AND customer_id = ?";
        try (Connection con = DBConnection.getConnection();
             PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, addressId);
            ps.setInt(2, customerId);
            int rows = ps.executeUpdate();
            return rows > 0;
        } catch (Exception e) {
            System.err.println("AddressDAO.removeAddress ERROR: " + e.getMessage());
            return false;
        }
    }

    // ── Set default address ───────────────────────────────────────
    public boolean setDefault(int addressId, int customerId) {
        try (Connection con = DBConnection.getConnection()) {
            con.setAutoCommit(false);
            try (PreparedStatement ps1 = con.prepareStatement(
                    "UPDATE customer_addresses SET is_default = 0 WHERE customer_id = ?")) {
                ps1.setInt(1, customerId);
                ps1.executeUpdate();
            }
            try (PreparedStatement ps2 = con.prepareStatement(
                    "UPDATE customer_addresses SET is_default = 1 WHERE id = ? AND customer_id = ?")) {
                ps2.setInt(1, addressId);
                ps2.setInt(2, customerId);
                ps2.executeUpdate();
            }
            con.commit();
            return true;
        } catch (Exception e) {
            System.err.println("AddressDAO.setDefault ERROR: " + e.getMessage());
            e.printStackTrace();
            return false;
        }
    }
}
