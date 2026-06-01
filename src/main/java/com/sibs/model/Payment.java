package com.sibs.model;
 
import java.math.BigDecimal;
import java.sql.Timestamp;
 
public class Payment {
 
    private int       paymentId;
    private int       orderId;
    private int       customerId;
    private String    customerName;       // joined for display
    private String    paymentMethod;
    private BigDecimal amount;
    private String    status;             // PENDING / SUCCESS / FAILED / REFUNDED
    private String    transactionId;      // razorpay_payment_id or COD receipt
    private String    razorpayOrderId;
    private String    razorpaySignature;
    private String    failureReason;
    private Timestamp paymentDate;
    private Timestamp updatedAt;
 
    public Payment() {}
 
    // Getters & Setters
    public int getPaymentId()                        { return paymentId; }
    public void setPaymentId(int paymentId)          { this.paymentId = paymentId; }
 
    public int getOrderId()                          { return orderId; }
    public void setOrderId(int orderId)              { this.orderId = orderId; }
 
    public int getCustomerId()                       { return customerId; }
    public void setCustomerId(int customerId)        { this.customerId = customerId; }
 
    public String getCustomerName()                  { return customerName; }
    public void setCustomerName(String n)            { this.customerName = n; }
 
    public String getPaymentMethod()                 { return paymentMethod; }
    public void setPaymentMethod(String pm)          { this.paymentMethod = pm; }
 
    public BigDecimal getAmount()                    { return amount; }
    public void setAmount(BigDecimal amount)         { this.amount = amount; }
 
    public String getStatus()                        { return status; }
    public void setStatus(String status)             { this.status = status; }
 
    public String getTransactionId()                 { return transactionId; }
    public void setTransactionId(String t)           { this.transactionId = t; }
 
    public String getRazorpayOrderId()               { return razorpayOrderId; }
    public void setRazorpayOrderId(String r)         { this.razorpayOrderId = r; }
 
    public String getRazorpaySignature()             { return razorpaySignature; }
    public void setRazorpaySignature(String r)       { this.razorpaySignature = r; }
 
    public String getFailureReason()                 { return failureReason; }
    public void setFailureReason(String f)           { this.failureReason = f; }
 
    public Timestamp getPaymentDate()                { return paymentDate; }
    public void setPaymentDate(Timestamp t)          { this.paymentDate = t; }
 
    public Timestamp getUpdatedAt()                  { return updatedAt; }
    public void setUpdatedAt(Timestamp t)            { this.updatedAt = t; }
 
    /** CSS badge class for JSP display */
    public String getBadgeClass() {
        if (status == null) return "badge-secondary";
        switch (status) {
            case "SUCCESS":  return "badge-success";
            case "FAILED":   return "badge-danger";
            case "REFUNDED": return "badge-info";
            default:         return "badge-warning";
        }
    }
}