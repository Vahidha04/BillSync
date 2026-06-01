package com.sibs.model;
 
import java.math.BigDecimal;
import java.sql.Timestamp;
 
public class DeliveryAssignment {
 
    private int        assignmentId;
    private int        orderId;
    private int        deliveryStaffId;
    private String     staffName;         // joined
    private String     staffPhone;        // joined
    private int        assignedBy;
    private Timestamp  assignedAt;
    private Timestamp  pickedUpAt;
    private Timestamp  deliveredAt;
    private String     deliveryStatus;    // ASSIGNED / PICKED_UP / OUT_FOR_DELIVERY / DELIVERED / FAILED_ATTEMPT
    private boolean    codCollected;
    private BigDecimal codAmount;
    private String     deliveryNotes;
    private String     otpCode;
    private boolean    otpVerified;
 
    // Order details (joined for delivery app)
    private String     customerName;
    private String     customerPhone;
    private String     deliveryAddress;
    private String     deliveryCity;
    private String     paymentMethod;
    private BigDecimal grandTotal;
    private String     orderStatus;
 
    public DeliveryAssignment() {}
 
    public int getAssignmentId()                               { return assignmentId; }
    public void setAssignmentId(int assignmentId)              { this.assignmentId = assignmentId; }
 
    public int getOrderId()                                    { return orderId; }
    public void setOrderId(int orderId)                        { this.orderId = orderId; }
 
    public int getDeliveryStaffId()                            { return deliveryStaffId; }
    public void setDeliveryStaffId(int deliveryStaffId)        { this.deliveryStaffId = deliveryStaffId; }
 
    public String getStaffName()                               { return staffName; }
    public void setStaffName(String staffName)                 { this.staffName = staffName; }
 
    public String getStaffPhone()                              { return staffPhone; }
    public void setStaffPhone(String staffPhone)               { this.staffPhone = staffPhone; }
 
    public int getAssignedBy()                                 { return assignedBy; }
    public void setAssignedBy(int assignedBy)                  { this.assignedBy = assignedBy; }
 
    public Timestamp getAssignedAt()                           { return assignedAt; }
    public void setAssignedAt(Timestamp assignedAt)            { this.assignedAt = assignedAt; }
 
    public Timestamp getPickedUpAt()                           { return pickedUpAt; }
    public void setPickedUpAt(Timestamp pickedUpAt)            { this.pickedUpAt = pickedUpAt; }
 
    public Timestamp getDeliveredAt()                          { return deliveredAt; }
    public void setDeliveredAt(Timestamp deliveredAt)          { this.deliveredAt = deliveredAt; }
 
    public String getDeliveryStatus()                          { return deliveryStatus; }
    public void setDeliveryStatus(String deliveryStatus)       { this.deliveryStatus = deliveryStatus; }
 
    public boolean isCodCollected()                            { return codCollected; }
    public void setCodCollected(boolean codCollected)          { this.codCollected = codCollected; }
 
    public BigDecimal getCodAmount()                           { return codAmount; }
    public void setCodAmount(BigDecimal codAmount)             { this.codAmount = codAmount; }
 
    public String getDeliveryNotes()                           { return deliveryNotes; }
    public void setDeliveryNotes(String deliveryNotes)         { this.deliveryNotes = deliveryNotes; }
 
    public String getOtpCode()                                 { return otpCode; }
    public void setOtpCode(String otpCode)                     { this.otpCode = otpCode; }
 
    public boolean isOtpVerified()                             { return otpVerified; }
    public void setOtpVerified(boolean otpVerified)            { this.otpVerified = otpVerified; }
 
    public String getCustomerName()                            { return customerName; }
    public void setCustomerName(String customerName)           { this.customerName = customerName; }
 
    public String getCustomerPhone()                           { return customerPhone; }
    public void setCustomerPhone(String customerPhone)         { this.customerPhone = customerPhone; }
 
    public String getDeliveryAddress()                         { return deliveryAddress; }
    public void setDeliveryAddress(String deliveryAddress)     { this.deliveryAddress = deliveryAddress; }
 
    public String getDeliveryCity()                            { return deliveryCity; }
    public void setDeliveryCity(String deliveryCity)           { this.deliveryCity = deliveryCity; }
 
    public String getPaymentMethod()                           { return paymentMethod; }
    public void setPaymentMethod(String paymentMethod)         { this.paymentMethod = paymentMethod; }
 
    public BigDecimal getGrandTotal()                          { return grandTotal; }
    public void setGrandTotal(BigDecimal grandTotal)           { this.grandTotal = grandTotal; }
 
    public String getOrderStatus()                             { return orderStatus; }
    public void setOrderStatus(String orderStatus)             { this.orderStatus = orderStatus; }
 
    /** Is this a COD order that needs cash collection? */
    public boolean isCodPending() {
        return "COD".equals(paymentMethod) && !codCollected;
    }
}
 