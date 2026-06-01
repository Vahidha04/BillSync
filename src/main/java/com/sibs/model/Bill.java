package com.sibs.model;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.util.List;

public class Bill {
    private int       billId;
    private int       customerId;
    private String    customerName;
    private String    customerPhone;
    private double    subtotal;
    private double    totalDiscount;
    private double    totalTax;
    private double    totalAmount;
    private String    paymentMethod;   // Cash, Card, UPI, etc.
    private String    paymentStatus;   // PAID, PENDING, FAILED, REFUNDED
    private String    orderStatus;     // CONFIRMED, PACKED, SHIPPED, DELIVERED, CANCELLED
    private String    notes;
    private Timestamp billDate;
    private List<BillItem> items;
    private String shippingAddress;
    private java.math.BigDecimal deliveryCharge;
    private double distanceKm;
 // Field
    private BigDecimal walletAmountUsed;

    // Getter
    public BigDecimal getWalletAmountUsed() {
        return walletAmountUsed;
    }

    // Setter
    public void setWalletAmountUsed(BigDecimal walletAmountUsed) {
        this.walletAmountUsed = walletAmountUsed;
    }
    public BigDecimal getTotalAmountDecimal() {
        return BigDecimal.valueOf(this.totalAmount);
    }
    public java.math.BigDecimal getDeliveryCharge() {
        return deliveryCharge != null ? deliveryCharge : java.math.BigDecimal.ZERO;
    }
    public void setDeliveryCharge(java.math.BigDecimal v) { this.deliveryCharge = v; }
    public double getDistanceKm() { return distanceKm; }
    public void setDistanceKm(double v) { this.distanceKm = v; }
    public String getShippingAddress()            { return shippingAddress; }
    public void   setShippingAddress(String v)    { this.shippingAddress = v; }
    // ── Getters & Setters ──────────────────────────────────────
    public int       getBillId()        { return billId; }
    public void      setBillId(int v)   { this.billId = v; }

    public int       getCustomerId()       { return customerId; }
    public void      setCustomerId(int v)  { this.customerId = v; }

    public String    getCustomerName()          { return customerName; }
    public void      setCustomerName(String v)  { this.customerName = v; }

    public String    getCustomerPhone()           { return customerPhone; }
    public void      setCustomerPhone(String v)   { this.customerPhone = v; }

    public double    getSubtotal()         { return subtotal; }
    public void      setSubtotal(double v) { this.subtotal = v; }

    public double    getTotalDiscount()         { return totalDiscount; }
    public void      setTotalDiscount(double v) { this.totalDiscount = v; }

    public double    getTotalTax()         { return totalTax; }
    public void      setTotalTax(double v) { this.totalTax = v; }

    public double    getTotalAmount()         { return totalAmount; }
    public void      setTotalAmount(double v) { this.totalAmount = v; }

    public String    getPaymentMethod()           { return paymentMethod; }
    public void      setPaymentMethod(String v)   { this.paymentMethod = v; }

    public String    getPaymentStatus()           { return paymentStatus; }
    public void      setPaymentStatus(String v)   { this.paymentStatus = v; }

    public String    getOrderStatus()           { return orderStatus; }
    public void      setOrderStatus(String v)   { this.orderStatus = v; }

    public String    getNotes()           { return notes; }
    public void      setNotes(String v)   { this.notes = v; }

    public Timestamp getBillDate()           { return billDate; }
    public void      setBillDate(Timestamp v){ this.billDate = v; }

    public List<BillItem> getItems()                  { return items; }
    public void           setItems(List<BillItem> v)  { this.items = v; }
}