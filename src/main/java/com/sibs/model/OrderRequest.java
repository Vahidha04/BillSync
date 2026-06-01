package com.sibs.model;
 
import java.sql.Timestamp;
 
public class OrderRequest {
 
    private int requestId;
    private int orderId;
    private int customerId;
    private String customerName;    // joined for display
    private String requestType;     // CANCEL / REPLACE / REFUND
    private String reason;
    private String status;          // PENDING / APPROVED / REJECTED
    private String adminRemarks;
    private Timestamp requestedAt;
    private Timestamp resolvedAt;
    private int resolvedBy;
 
    public OrderRequest() {}
 
    public int getRequestId()                         { return requestId; }
    public void setRequestId(int requestId)           { this.requestId = requestId; }
 
    public int getOrderId()                           { return orderId; }
    public void setOrderId(int orderId)               { this.orderId = orderId; }
 
    public int getCustomerId()                        { return customerId; }
    public void setCustomerId(int customerId)         { this.customerId = customerId; }
 
    public String getCustomerName()                   { return customerName; }
    public void setCustomerName(String customerName)  { this.customerName = customerName; }
 
    public String getRequestType()                    { return requestType; }
    public void setRequestType(String requestType)    { this.requestType = requestType; }
 
    public String getReason()                         { return reason; }
    public void setReason(String reason)              { this.reason = reason; }
 
    public String getStatus()                         { return status; }
    public void setStatus(String status)              { this.status = status; }
 
    public String getAdminRemarks()                   { return adminRemarks; }
    public void setAdminRemarks(String adminRemarks)  { this.adminRemarks = adminRemarks; }
 
    public Timestamp getRequestedAt()                 { return requestedAt; }
    public void setRequestedAt(Timestamp requestedAt) { this.requestedAt = requestedAt; }
 
    public Timestamp getResolvedAt()                  { return resolvedAt; }
    public void setResolvedAt(Timestamp resolvedAt)   { this.resolvedAt = resolvedAt; }
 
    public int getResolvedBy()                        { return resolvedBy; }
    public void setResolvedBy(int resolvedBy)         { this.resolvedBy = resolvedBy; }
}
 