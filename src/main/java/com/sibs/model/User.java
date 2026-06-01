package com.sibs.model;
 
import java.math.BigDecimal;
import java.sql.Timestamp;
 
/**
 * Represents a row in the unified users table.
 * Roles: admin | staff | viewer | delivery_staff
 */
public class User {
 
    private int       id;
    private String    firstName;
    private String    lastName;
    private String    username;
    private String    email;
    private String    password;        // hashed
    private String    gender;
    private String    phone;
    private String    role;            // admin | staff | viewer | delivery_staff
    private String    status;          // active | inactive | ONLINE | BREAK | OFFLINE
    private Timestamp createdAt;
 
    // ── Delivery-staff specific fields ─────────────────────
    private String    vehicleNumber;
    private double    currentLat;
    private double    currentLng;
    private Timestamp lastLocationAt;
    
    // ── Wallet & Earnings ──────────────────────────────────
    private BigDecimal walletBalance;   // Staff's wallet balance
    private BigDecimal totalEarned;      // Total earnings from deliveries
 
    // ── Live stats (DAO-populated, not DB columns) ──────────
    private int pendingDeliveries;
    private int completedDeliveries;
    private boolean online;
    
    // ── Additional fields for admin management ──────────────
    private int activeOrders;           // Current active deliveries count
    private String onlineStatus;        // ONLINE / BREAK / OFFLINE

    // ── Constructors ────────────────────────────────────────
    public User() {}
 
    /** Full constructor for admin/staff/viewer creation. */
    public User(String firstName, String lastName, String username,
                String email, String password, String gender,
                String phone, String role, String status) {
        this.firstName = firstName;
        this.lastName  = lastName;
        this.username  = username;
        this.email     = email;
        this.password  = password;
        this.gender    = gender;
        this.phone     = phone;
        this.role      = role;
        this.status    = status;
        this.walletBalance = BigDecimal.ZERO;
        this.totalEarned = BigDecimal.ZERO;
        this.activeOrders = 0;
    }
 
    // ── Convenience ─────────────────────────────────────────
    public String getFullName() {
        return firstName + " " + lastName;
    }
 
    public boolean isActive() {
        return "active".equalsIgnoreCase(status);
    }
 
    /** Is this user a delivery staff member? */
    public boolean isDeliveryStaff() {
        return "delivery_staff".equalsIgnoreCase(role);
    }
    
    /** Is the staff member currently online? */
    public boolean isOnline() { 
        return online; 
    }
    
    /** Get online status as string */
    public String getOnlineStatus() {
        return onlineStatus != null ? onlineStatus : status;
    }
    
    // ── Getters & Setters for Wallet and Earnings ───────────
    public BigDecimal getWalletBalance() {
        return walletBalance != null ? walletBalance : BigDecimal.ZERO;
    }
    
    public void setWalletBalance(BigDecimal walletBalance) {
        this.walletBalance = walletBalance;
    }
    
    public BigDecimal getTotalEarned() {
        return totalEarned != null ? totalEarned : BigDecimal.ZERO;
    }
    
    public void setTotalEarned(BigDecimal totalEarned) {
        this.totalEarned = totalEarned;
    }
    
    // ── Active Orders ───────────────────────────────────────
    public int getActiveOrders() {
        return activeOrders;
    }
    
    public void setActiveOrders(int activeOrders) {
        this.activeOrders = activeOrders;
    }
    
    // ── Standard Getters & Setters ───────────────────────────
    public int getId() {
        return id;
    }
    
    public void setId(int id) {
        this.id = id;
    }
 
    public String getFirstName() {
        return firstName;
    }
    
    public void setFirstName(String v) {
        this.firstName = v;
    }
 
    public String getLastName() {
        return lastName;
    }
    
    public void setLastName(String v) {
        this.lastName = v;
    }
 
    public String getUsername() {
        return username;
    }
    
    public void setUsername(String v) {
        this.username = v;
    }
 
    public String getEmail() {
        return email;
    }
    
    public void setEmail(String v) {
        this.email = v;
    }
 
    public String getPassword() {
        return password;
    }
    
    public void setPassword(String v) {
        this.password = v;
    }
 
    public String getGender() {
        return gender;
    }
    
    public void setGender(String v) {
        this.gender = v;
    }
 
    public String getPhone() {
        return phone;
    }
    
    public void setPhone(String v) {
        this.phone = v;
    }
 
    public String getRole() {
        return role;
    }
    
    public void setRole(String v) {
        this.role = v;
    }
 
    public String getStatus() {
        return status;
    }
    
    public void setStatus(String v) {
        this.status = v;
    }
    
    public void setOnlineStatus(String v) {
        this.onlineStatus = v;
    }
 
    public Timestamp getCreatedAt() {
        return createdAt;
    }
    
    public void setCreatedAt(Timestamp v) {
        this.createdAt = v;
    }
 
    // ── Delivery-staff specific ──────────────────────────────
    public String getVehicleNumber() {
        return vehicleNumber;
    }
    
    public void setVehicleNumber(String v) {
        this.vehicleNumber = v;
    }
 
    public double getCurrentLat() {
        return currentLat;
    }
    
    public void setCurrentLat(double v) {
        this.currentLat = v;
    }
 
    public double getCurrentLng() {
        return currentLng;
    }
    
    public void setCurrentLng(double v) {
        this.currentLng = v;
    }
 
    public Timestamp getLastLocationAt() {
        return lastLocationAt;
    }
    
    public void setLastLocationAt(Timestamp v) {
        this.lastLocationAt = v;
    }
 
    // ── Stats ────────────────────────────────────────────────
    public int getPendingDeliveries() {
        return pendingDeliveries;
    }
    
    public void setPendingDeliveries(int v) {
        this.pendingDeliveries = v;
    }
 
    public int getCompletedDeliveries() {
        return completedDeliveries;
    }
    
    public void setCompletedDeliveries(int v) {
        this.completedDeliveries = v;
    }
    
    public void setOnline(boolean online) {
        this.online = online;
    }
    
    @Override
    public String toString() {
        return "User{" +
                "id=" + id +
                ", firstName='" + firstName + '\'' +
                ", lastName='" + lastName + '\'' +
                ", username='" + username + '\'' +
                ", email='" + email + '\'' +
                ", role='" + role + '\'' +
                ", status='" + status + '\'' +
                ", walletBalance=" + walletBalance +
                '}';
    }
}