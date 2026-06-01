package com.sibs.model;

public class CustomerAddress {
    private int    id;
    private int    customerId;
    private String label;
    private String addressText;
    private boolean isDefault;

    public CustomerAddress() {}

    public CustomerAddress(int customerId, String label, String addressText, boolean isDefault) {
        this.customerId  = customerId;
        this.label       = label;
        this.addressText = addressText;
        this.isDefault   = isDefault;
    }

    // ── Getters & Setters ────────────────────────────────────
    public int     getId()          { return id; }
    public void    setId(int id)    { this.id = id; }

    public int     getCustomerId()             { return customerId; }
    public void    setCustomerId(int v)        { this.customerId = v; }

    public String  getLabel()                  { return label; }
    public void    setLabel(String v)          { this.label = v; }

    public String  getAddressText()            { return addressText; }
    public void    setAddressText(String v)    { this.addressText = v; }

    public boolean isDefault()                 { return isDefault; }
    public void    setDefault(boolean v)       { this.isDefault = v; }
}