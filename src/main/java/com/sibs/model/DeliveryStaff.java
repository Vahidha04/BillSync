package com.sibs.model;
 
import java.sql.Timestamp;
 
public class DeliveryStaff {
 
    private int       deliveryStaffId;
    private String    fullName;
    private String    phone;
    private String    email;
    private String    username;
    private String    passwordHash;
    private String    vehicleNumber;
    private boolean   isActive;
    private double    currentLat;
    private double    currentLng;
    private Timestamp lastLocationAt;
    private Timestamp createdAt;
 
    // Live stats — populated by DAO joins, not DB columns
    private int pendingDeliveries;
    private int completedDeliveries;
 
    public DeliveryStaff() {}
 
    public int getDeliveryStaffId()                            { return deliveryStaffId; }
    public void setDeliveryStaffId(int deliveryStaffId)        { this.deliveryStaffId = deliveryStaffId; }
 
    public String getFullName()                                { return fullName; }
    public void setFullName(String fullName)                   { this.fullName = fullName; }
 
    public String getPhone()                                   { return phone; }
    public void setPhone(String phone)                         { this.phone = phone; }
 
    public String getEmail()                                   { return email; }
    public void setEmail(String email)                         { this.email = email; }
 
    public String getUsername()                                { return username; }
    public void setUsername(String username)                   { this.username = username; }
 
    public String getPasswordHash()                            { return passwordHash; }
    public void setPasswordHash(String passwordHash)           { this.passwordHash = passwordHash; }
 
    public String getVehicleNumber()                           { return vehicleNumber; }
    public void setVehicleNumber(String vehicleNumber)         { this.vehicleNumber = vehicleNumber; }
 
    public boolean isActive()                                  { return isActive; }
    public void setActive(boolean active)                      { isActive = active; }
 
    public double getCurrentLat()                              { return currentLat; }
    public void setCurrentLat(double currentLat)               { this.currentLat = currentLat; }
 
    public double getCurrentLng()                              { return currentLng; }
    public void setCurrentLng(double currentLng)               { this.currentLng = currentLng; }
 
    public Timestamp getLastLocationAt()                       { return lastLocationAt; }
    public void setLastLocationAt(Timestamp lastLocationAt)    { this.lastLocationAt = lastLocationAt; }
 
    public Timestamp getCreatedAt()                            { return createdAt; }
    public void setCreatedAt(Timestamp createdAt)              { this.createdAt = createdAt; }
 
    public int getPendingDeliveries()                          { return pendingDeliveries; }
    public void setPendingDeliveries(int pendingDeliveries)    { this.pendingDeliveries = pendingDeliveries; }
 
    public int getCompletedDeliveries()                        { return completedDeliveries; }
    public void setCompletedDeliveries(int completedDeliveries){ this.completedDeliveries = completedDeliveries; }
}
 