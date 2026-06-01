package com.sibs.model;


import java.sql.Timestamp;

/**
 * Represents a row in the customers table.
 */
public class Customer {

    private int       id;
    private String    firstName;
    private String    lastName;
    private String username;
    private String    email;
    private String    phone;
    private String    gender;
    private String    address;
    private String  city;
    private String    status;     // "active" | "inactive"
    private Timestamp createdAt;
    private String password;
    // ── Constructors ────────────────────────────────────────
    public Customer() {}

    public Customer(String firstName, String lastName, String username,String email,String password,
                    String phone, String gender, String address, String city,String status) {
        this.firstName = firstName;
        this.lastName  = lastName;this.username=username;
        this.email     = email;this.password=password;
        this.phone     = phone;
        this.gender    = gender;
        this.address   = address;
        this.city=city;
        this.status    = status;
    }

    // ── Convenience ─────────────────────────────────────────
    public String getFullName() { return firstName + " " + lastName; }
    public boolean isActive()   { return "active".equalsIgnoreCase(status); }

    // ── Getters & Setters ────────────────────────────────────
    public int       getId()             { return id; }
    public void      setId(int id)       { this.id = id; }

    public String getPassword() {
		return password;
	}

	public void setPassword(String password) {
		this.password = password;
	}

	public String getUsername() {
		return username;
	}

	public void setUsername(String username) {
		this.username = username;
	}

	public String getCity() {
		return city;
	}

	public void setCity(String city) {
		this.city = city;
	}

	public String    getFirstName()       { return firstName; }
    public void      setFirstName(String v){ this.firstName = v; }

    public String    getLastName()        { return lastName; }
    public void      setLastName(String v){ this.lastName = v; }

    public String    getEmail()           { return email; }
    public void      setEmail(String v)   { this.email = v; }

    public String    getPhone()           { return phone; }
    public void      setPhone(String v)   { this.phone = v; }

    public String    getGender()          { return gender; }
    public void      setGender(String v)  { this.gender = v; }

    public String    getAddress()         { return address; }
    public void      setAddress(String v) { this.address = v; }

    public String    getStatus()          { return status; }
    public void      setStatus(String v)  { this.status = v; }

    public Timestamp getCreatedAt()       { return createdAt; }
    public void      setCreatedAt(Timestamp v){ this.createdAt = v; }
}