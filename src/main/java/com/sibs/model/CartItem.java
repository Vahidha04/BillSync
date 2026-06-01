package com.sibs.model;

public class CartItem {
 
    private int    id;
    private int    customerId;
    private int    productId;
    private String productName;
    private double price;          
    private double gstPercent;    
    private int    qty;
    private String imagePath;
    private int    stockAvailable; 
  
     
    // ── Computed helpers ─────────────────────────────────────────

    public double getLineBase() {
        return price * qty;
    }
 

    public double getLineGst() {
        return getLineBase() * gstPercent / 100.0;
    }
 
   
    public double getLineTotal() {
        return getLineBase() + getLineGst();
    }
 
  
    public double getDiscountPct() {
        return 0.0;
    }
 
    // ── Getters & Setters ────────────────────────────────────────
    public int    getId()              { return id; }
    public void   setId(int id)        { this.id = id; }
 
    public int    getCustomerId()                { return customerId; }
    public void   setCustomerId(int customerId)  { this.customerId = customerId; }
 
    public int    getProductId()                 { return productId; }
    public void   setProductId(int productId)    { this.productId = productId; }
 
    public String getProductName()               { return productName; }
    public void   setProductName(String n)       { this.productName = n; }
 
    public double getPrice()                     { return price; }
    public void   setPrice(double price)         { this.price = price; }
 
    public double getGstPercent()                { return gstPercent; }
    public void   setGstPercent(double g)        { this.gstPercent = g; }
 
    public int    getQty()                       { return qty; }
    public void   setQty(int qty)                { this.qty = qty; }
 
    public String getImagePath()                 { return imagePath; }
    public void   setImagePath(String imagePath) { this.imagePath = imagePath; }
 
    public int    getStockAvailable()            { return stockAvailable; }
    public void   setStockAvailable(int s)       { this.stockAvailable = s; }
}
 