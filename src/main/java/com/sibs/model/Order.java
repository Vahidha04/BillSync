package com.sibs.model;
 
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.util.List;
 
public class Order {
 
    private int orderId;
    private int customerId;
    private String customerName;   // joined for display
    private String customerEmail;
    private Timestamp orderDate;
    private BigDecimal totalAmount;       // items subtotal only
    private BigDecimal deliveryCharge;    // calculated from distance
    private double     distanceKm;        // distance from store to customer
    private double     customerLat;
    private double     customerLng;
    private String paymentMethod;
    private String paymentStatus;
    private String razorpayOrderId;
    private String razorpayPaymentId;
    private String razorpaySignature;
    private String orderStatus;
    private String deliveryAddress;
    private String deliveryCity;
    private String deliveryPhone;
    private String notes;
    private Timestamp createdAt;
    private Timestamp updatedAt;
 
    private List<OrderItem> items;
 
    // ---- Constructors ----
    public Order() {}
 
    // ---- Getters & Setters ----
    public int getOrderId()                        { return orderId; }
    public void setOrderId(int orderId)            { this.orderId = orderId; }
 
    public int getCustomerId()                     { return customerId; }
    public void setCustomerId(int customerId)      { this.customerId = customerId; }
 
    public String getCustomerName()                { return customerName; }
    public void setCustomerName(String n)          { this.customerName = n; }
 
    public String getCustomerEmail()               { return customerEmail; }
    public void setCustomerEmail(String e)         { this.customerEmail = e; }
 
    public Timestamp getOrderDate()                { return orderDate; }
    public void setOrderDate(Timestamp orderDate)  { this.orderDate = orderDate; }
 
    public BigDecimal getTotalAmount()             { return totalAmount; }
    public void setTotalAmount(BigDecimal t)       { this.totalAmount = t; }
 
    public BigDecimal getDeliveryCharge()                    { return deliveryCharge != null ? deliveryCharge : BigDecimal.ZERO; }
    public void setDeliveryCharge(BigDecimal deliveryCharge) { this.deliveryCharge = deliveryCharge; }
 
    public double getDistanceKm()                  { return distanceKm; }
    public void setDistanceKm(double distanceKm)   { this.distanceKm = distanceKm; }
 
    public double getCustomerLat()                 { return customerLat; }
    public void setCustomerLat(double customerLat) { this.customerLat = customerLat; }
 
    public double getCustomerLng()                 { return customerLng; }
    public void setCustomerLng(double customerLng) { this.customerLng = customerLng; }
 
    /** Grand total = items subtotal + delivery charge */
    public BigDecimal getGrandTotal() {
        return totalAmount != null
            ? totalAmount.add(getDeliveryCharge())
            : BigDecimal.ZERO;
    }
 
    public String getPaymentMethod()               { return paymentMethod; }
    public void setPaymentMethod(String pm)        { this.paymentMethod = pm; }
 
    public String getPaymentStatus()               { return paymentStatus; }
    public void setPaymentStatus(String ps)        { this.paymentStatus = ps; }
 
    public String getRazorpayOrderId()             { return razorpayOrderId; }
    public void setRazorpayOrderId(String r)       { this.razorpayOrderId = r; }
 
    public String getRazorpayPaymentId()           { return razorpayPaymentId; }
    public void setRazorpayPaymentId(String r)     { this.razorpayPaymentId = r; }
 
    public String getRazorpaySignature()           { return razorpaySignature; }
    public void setRazorpaySignature(String r)     { this.razorpaySignature = r; }
 
    public String getOrderStatus()                 { return orderStatus; }
    public void setOrderStatus(String os)          { this.orderStatus = os; }
 
    public String getDeliveryAddress()             { return deliveryAddress; }
    public void setDeliveryAddress(String a)       { this.deliveryAddress = a; }
 
    public String getDeliveryCity()                { return deliveryCity; }
    public void setDeliveryCity(String c)          { this.deliveryCity = c; }
 
    public String getDeliveryPhone()               { return deliveryPhone; }
    public void setDeliveryPhone(String p)         { this.deliveryPhone = p; }
 
    public String getNotes()                       { return notes; }
    public void setNotes(String notes)             { this.notes = notes; }
 
    public Timestamp getCreatedAt()                { return createdAt; }
    public void setCreatedAt(Timestamp t)          { this.createdAt = t; }
 
    public Timestamp getUpdatedAt()                { return updatedAt; }
    public void setUpdatedAt(Timestamp t)          { this.updatedAt = t; }
 
    public List<OrderItem> getItems()              { return items; }
    public void setItems(List<OrderItem> items)    { this.items = items; }
 
    /** Friendly label for status badge colour in JSP */
    public String getStatusBadgeClass() {
        if (orderStatus == null) return "badge-secondary";
        switch (orderStatus) {
            case "PLACED":    return "badge-warning";
            case "CONFIRMED": return "badge-info";
            case "PACKED":    return "badge-primary";
            case "SHIPPED":   return "badge-teal";
            case "DELIVERED": return "badge-success";
            case "CANCELLED": return "badge-danger";
            default:          return "badge-secondary";
        }
    }
 
    /** Step index 0-4 for the progress tracker (cancelled = -1) */
    public int getTrackingStep() {
        if (orderStatus == null) return 0;
        switch (orderStatus) {
            case "PLACED":    return 0;
            case "CONFIRMED": return 1;
            case "PACKED":    return 2;
            case "SHIPPED":   return 3;
            case "DELIVERED": return 4;
            default:          return -1;  // CANCELLED
        }
    }
}