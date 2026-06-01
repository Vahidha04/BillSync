package com.sibs.model;
 
import java.sql.Date;
import java.sql.Timestamp;
 
public class LeaveRequest {
    private int leaveId;
    private int staffId;
    private String staffName;
    private String leaveType;      // SICK, CASUAL, EARNED, EMERGENCY, OTHER
    private Date fromDate;
    private Date toDate;
    private int totalDays;
    private String reason;
    private String status;         // PENDING, APPROVED, REJECTED
    private String rejectionReason;
    private Integer reviewedBy;    // admin user id
    private String reviewedByName;
    private Timestamp reviewedAt;
    private Timestamp appliedAt;
 
    // ── Constructors ─────────────────────────────────────────────────
    public LeaveRequest() {}
 
    // ── Getters & Setters ────────────────────────────────────────────
    public int    getLeaveId()           { return leaveId; }
    public void   setLeaveId(int v)      { leaveId = v; }
 
    public int    getStaffId()           { return staffId; }
    public void   setStaffId(int v)      { staffId = v; }
 
    public String getStaffName()         { return staffName; }
    public void   setStaffName(String v) { staffName = v; }
 
    public String getLeaveType()         { return leaveType; }
    public void   setLeaveType(String v) { leaveType = v; }
 
    public Date   getFromDate()          { return fromDate; }
    public void   setFromDate(Date v)    { fromDate = v; }
 
    public Date   getToDate()            { return toDate; }
    public void   setToDate(Date v)      { toDate = v; }
 
    public int    getTotalDays()         { return totalDays; }
    public void   setTotalDays(int v)    { totalDays = v; }
 
    public String getReason()            { return reason; }
    public void   setReason(String v)    { reason = v; }
 
    public String getStatus()            { return status; }
    public void   setStatus(String v)    { status = v; }
 
    public String getRejectionReason()           { return rejectionReason; }
    public void   setRejectionReason(String v)   { rejectionReason = v; }
 
    public Integer getReviewedBy()               { return reviewedBy; }
    public void    setReviewedBy(Integer v)      { reviewedBy = v; }
 
    public String  getReviewedByName()           { return reviewedByName; }
    public void    setReviewedByName(String v)   { reviewedByName = v; }
 
    public Timestamp getReviewedAt()             { return reviewedAt; }
    public void      setReviewedAt(Timestamp v)  { reviewedAt = v; }
 
    public Timestamp getAppliedAt()              { return appliedAt; }
    public void      setAppliedAt(Timestamp v)   { appliedAt = v; }
 
    /** Human-readable leave type label */
    public String getLeaveTypeLabel() {
        if (leaveType == null) return "—";
        switch (leaveType) {
            case "SICK":      return "🤒 Sick Leave";
            case "CASUAL":    return "🌴 Casual Leave";
            case "EARNED":    return "⭐ Earned Leave";
            case "EMERGENCY": return "🚨 Emergency Leave";
            case "OTHER":     return "📋 Other";
            default:          return leaveType;
        }
    }
}