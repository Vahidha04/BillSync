package com.sibs.model;

public class Product {
    private int    id;
    private String productName;
    private double price;
    private double quantity;   
    private String category;
    private String imagePath;
    private String unit;
    private double discount;
    private double gst_percent; 
    public Product() {
    }
    public Product(int id, String productName, double price, double quantity,
            String category, String unit, String imagePath,
            double discount, double gstPercent) {

 this.id = id;
 this.productName = productName;
 this.price = price;
 this.quantity = quantity;
 this.category = category;
 this.unit = unit;
 this.imagePath = imagePath;
 this.discount = discount;
 this.gst_percent = gst_percent;
}
    // Getters & Setters (existing ones stay the same)
    public int    getId()                    { return id; }
    public void   setId(int id)              { this.id = id; }

    public String getProductName()                       { return productName; }
    public void   setProductName(String productName)     { this.productName = productName; }

    public double getPrice()                 { return price; }
    public void   setPrice(double price)     { this.price = price; }

    public double getQuantity()              { return quantity; }   // STOCK
    public void   setQuantity(double d)      { this.quantity = d; }

    public String getCategory()                    { return category; }
    public void   setCategory(String category)     { this.category = category; }

    public double getDiscount()                    { return discount; }
    public void   setDiscount(double discount)     { this.discount = discount; }

    public String getUnit()                { return unit; }
    public void   setUnit(String unit)     { this.unit = unit; }

    public String getImagePath()                       { return imagePath; }
    public void   setImagePath(String imagePath)       { this.imagePath = imagePath; }

    // NEW
    public double getGstPercent()                  { return gst_percent; }
    public void   setGstPercent(double gstPercent) { this.gst_percent = gstPercent; }

    // Convenience: is this product out of stock?
    public boolean isSoldOut() { return quantity <= 0; }
}