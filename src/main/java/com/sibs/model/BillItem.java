package com.sibs.model;

import java.math.BigDecimal;

public class BillItem {
    private int        id;
    private int        billId;
    private int        productId;
    private String     productName;
    private int        quantity;
    private BigDecimal unitPrice;
    private BigDecimal discountPct;
    private BigDecimal gstPct;
    private BigDecimal discountAmount;
    private BigDecimal taxAmount;
    private BigDecimal lineTotal;
    private String itemStatus;
    public String getItemStatus() { return itemStatus; }
    public void setItemStatus(String itemStatus) { this.itemStatus = itemStatus; }
    // ── Getters & Setters ──────────────────────────────────────
    public int        getId()          { return id; }
    public void       setId(int v)     { this.id = v; }

    public int        getBillId()        { return billId; }
    public void       setBillId(int v)   { this.billId = v; }

    public int        getProductId()       { return productId; }
    public void       setProductId(int v)  { this.productId = v; }

    public String     getProductName()           { return productName; }
    public void       setProductName(String v)   { this.productName = v; }

    public int        getQuantity()        { return quantity; }
    public void       setQuantity(int v)   { this.quantity = v; }

    public BigDecimal getUnitPrice()            { return unitPrice; }
    public void       setUnitPrice(BigDecimal v){ this.unitPrice = v; }

    public BigDecimal getDiscountPct()              { return discountPct; }
    public void       setDiscountPct(BigDecimal v)  { this.discountPct = v; }

    public BigDecimal getGstPct()            { return gstPct; }
    public void       setGstPct(BigDecimal v){ this.gstPct = v; }

    public BigDecimal getDiscountAmount()               { return discountAmount; }
    public void       setDiscountAmount(BigDecimal v)   { this.discountAmount = v; }

    public BigDecimal getTaxAmount()              { return taxAmount; }
    public void       setTaxAmount(BigDecimal v)  { this.taxAmount = v; }

    public BigDecimal getLineTotal()              { return lineTotal; }
    public void       setLineTotal(BigDecimal v)  { this.lineTotal = v; }
}