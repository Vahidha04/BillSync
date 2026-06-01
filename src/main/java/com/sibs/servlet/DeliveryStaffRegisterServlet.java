package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
import com.sibs.dao.EmailService;
import com.sibs.dao.PasswordUtil;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.MultipartConfig;
import jakarta.servlet.http.*;
import jakarta.servlet.http.Part;
 
import java.io.*;
import java.sql.*;
import java.util.UUID;
 
@MultipartConfig(
    fileSizeThreshold = 1024 * 1024,
    maxFileSize       = 5  * 1024 * 1024,
    maxRequestSize    = 40 * 1024 * 1024
)
public class DeliveryStaffRegisterServlet extends HttpServlet {
 
    private static final String KYC_UPLOAD_DIR =
        System.getProperty("user.home") + File.separator + "billsync_kyc";
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        req.setCharacterEncoding("UTF-8");
 
        // ── Collect form fields ───────────────────────────────────────
        String firstName     = safe(req, "firstName");
        String lastName      = safe(req, "lastName");
        String email         = safe(req, "email");
        String phone         = safe(req, "phone");
        String gender        = safe(req, "gender");
        String username      = safe(req, "username");
        String password      = req.getParameter("password") != null ? req.getParameter("password") : "";
        String vehicleNumber = safe(req, "vehicleNumber");
 
        // ── Basic validation ──────────────────────────────────────────
        if (firstName.isEmpty() || lastName.isEmpty() || email.isEmpty() ||
            phone.isEmpty()     || gender.isEmpty()   || username.isEmpty() || password.isEmpty()) {
            resp.sendRedirect("deliveryStaffRegister.jsp?error=All+required+fields+must+be+filled");
            return;
        }
        if (password.length() < 8) {
            resp.sendRedirect("deliveryStaffRegister.jsp?error=Password+must+be+at+least+8+characters");
            return;
        }
 
        // ── KYC parts ────────────────────────────────────────────────
        Part aadharFrontPart  = req.getPart("aadharFront");
        Part aadharBackPart   = req.getPart("aadharBack");
        Part panFrontPart     = req.getPart("panFront");
        Part panBackPart      = req.getPart("panBack");
        Part dlPart           = req.getPart("dlDoc");
        Part profilePhotoPart = req.getPart("profilePhoto");
 
        if (!hasFile(aadharFrontPart) || !hasFile(aadharBackPart) ||
            !hasFile(panFrontPart)    || !hasFile(panBackPart)    ||
            !hasFile(dlPart)          || !hasFile(profilePhotoPart)) {
            resp.sendRedirect("deliveryStaffRegister.jsp?error=All+6+KYC+documents+and+profile+photo+are+required");
            return;
        }
 
        // ── Prepare upload directory ──────────────────────────────────
        File uploadDir = new File(KYC_UPLOAD_DIR);
        if (!uploadDir.exists()) uploadDir.mkdirs();
 
        String uid = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
 
        String aadharFrontFN  = uid + "_aadhar_front_"   + sanitize(getFileName(aadharFrontPart));
        String aadharBackFN   = uid + "_aadhar_back_"    + sanitize(getFileName(aadharBackPart));
        String panFrontFN     = uid + "_pan_front_"      + sanitize(getFileName(panFrontPart));
        String panBackFN      = uid + "_pan_back_"       + sanitize(getFileName(panBackPart));
        String dlFN           = uid + "_dl_"             + sanitize(getFileName(dlPart));
        String profilePhotoFN = uid + "_profile_"        + sanitize(getFileName(profilePhotoPart));
 
        aadharFrontPart .write(KYC_UPLOAD_DIR + File.separator + aadharFrontFN);
        aadharBackPart  .write(KYC_UPLOAD_DIR + File.separator + aadharBackFN);
        panFrontPart    .write(KYC_UPLOAD_DIR + File.separator + panFrontFN);
        panBackPart     .write(KYC_UPLOAD_DIR + File.separator + panBackFN);
        dlPart          .write(KYC_UPLOAD_DIR + File.separator + dlFN);
        profilePhotoPart.write(KYC_UPLOAD_DIR + File.separator + profilePhotoFN);
 
        String hashedPwd = PasswordUtil.hash(password);
        String fullName  = firstName + " " + lastName;
 
        try (Connection conn = DBConnection.getConnection()) {
 
            // ── Check if username already exists ──────────────────────
            try (PreparedStatement chk = conn.prepareStatement(
                    "SELECT id, status FROM users WHERE username=? AND role='delivery_staff'")) {
                chk.setString(1, username);
                ResultSet rs = chk.executeQuery();
 
                if (rs.next()) {
                    String existStatus = rs.getString("status");
                    int    existId     = rs.getInt("id");
 
                    // ══════════════════════════════════════════════════
                    // BLOCKED — hard stop, no resubmission allowed
                    // ══════════════════════════════════════════════════
                    if ("BLOCKED".equals(existStatus)) {
                        req.getSession().setAttribute("dsRegUsername", username);
                        resp.sendRedirect("deliveryStaffRegister.jsp?username="
                            + java.net.URLEncoder.encode(username, "UTF-8")
                            + "&error=Your+account+has+been+permanently+blocked+after+3+rejections."
                            + "+Please+contact+BillSync+support.");
                        return;
                    }
 
                    // ══════════════════════════════════════════════════
                    // PENDING or INACTIVE (rejected) — allow resubmit
                    // ══════════════════════════════════════════════════
                    if ("PENDING".equals(existStatus) || "INACTIVE".equals(existStatus)) {
 
                    	try (PreparedStatement up = conn.prepareStatement(
                    	        "UPDATE users SET first_name=?, last_name=?, email=?, phone=?, gender=?, " +
                    	        "password=?, vehicle_number=?, status='PENDING', rejection_reason=NULL, " +
                    	        "kyc_aadhar_front=?, kyc_aadhar_back=?, " +
                    	        "kyc_pan_front=?, kyc_pan_back=?, " +
                    	        "kyc_dl=?, kyc_profile_photo=? " +
                    	        "WHERE id=?")) {
                            up.setString(1,  firstName);
                            up.setString(2,  lastName);
                            up.setString(3,  email);
                            up.setString(4,  phone);
                            up.setString(5,  gender);
                            up.setString(6,  hashedPwd);
                            up.setString(7,  vehicleNumber.isEmpty() ? null : vehicleNumber);
                            up.setString(8,  aadharFrontFN);
                            up.setString(9,  aadharBackFN);
                            up.setString(10, panFrontFN);
                            up.setString(11, panBackFN);
                            up.setString(12, dlFN);
                            up.setString(13, profilePhotoFN);
                            up.setInt(14,    existId);
                            up.executeUpdate();
                        }
 
                        notifyAdmins(conn, fullName + " has resubmitted their application.");
 
                        EmailService.send(email,
                            "Application Resubmitted — BillSync",
                            buildEmail("Application Resubmitted ✅", "#0a7e74",
                                "Hi <b>" + firstName + "</b>,<br><br>" +
                                "Your delivery staff application has been <b>resubmitted</b> successfully. " +
                                "Our team will review it within 24–48 hours and notify you by email.")
                        );
 
                        req.getSession().setAttribute("dsRegUsername", username);
                        req.getSession().setAttribute("deliveryStaffUsername", username);
                        resp.sendRedirect("deliveryStaffRegister.jsp?username="
                            + java.net.URLEncoder.encode(username, "UTF-8")
                            + "&msg=Application+resubmitted!+Awaiting+admin+review.");
                        return;
 
                    } else {
                        // ACTIVE / ONLINE — already approved
                        req.getSession().setAttribute("dsRegUsername", username);
                        resp.sendRedirect("deliveryStaffRegister.jsp?username="
                            + java.net.URLEncoder.encode(username, "UTF-8")
                            + "&error=This+username+is+already+approved.+Please+login.");
                        return;
                    }
                }
            }
 
            // ══════════════════════════════════════════════════════════
            // Fresh INSERT — new applicant
            // ══════════════════════════════════════════════════════════
            try (PreparedStatement ps = conn.prepareStatement(
                    "INSERT INTO users " +
                    "(first_name, last_name, email, phone, gender, username, password, vehicle_number, " +
                    " role, status, rejection_count, " +
                    " kyc_aadhar_front, kyc_aadhar_back, kyc_pan_front, kyc_pan_back, kyc_dl, kyc_profile_photo) " +
                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'delivery_staff', 'PENDING', 0, ?, ?, ?, ?, ?, ?)")) {
                ps.setString(1,  firstName);
                ps.setString(2,  lastName);
                ps.setString(3,  email);
                ps.setString(4,  phone);
                ps.setString(5,  gender);
                ps.setString(6,  username);
                ps.setString(7,  hashedPwd);
                ps.setString(8,  vehicleNumber.isEmpty() ? null : vehicleNumber);
                ps.setString(9,  aadharFrontFN);
                ps.setString(10, aadharBackFN);
                ps.setString(11, panFrontFN);
                ps.setString(12, panBackFN);
                ps.setString(13, dlFN);
                ps.setString(14, profilePhotoFN);
                ps.executeUpdate();
            }
 
            notifyAdmins(conn, "New delivery staff application from " + fullName);
 
            EmailService.send(email,
                "Application Received — BillSync",
                buildEmail("Application Received 🎉", "#0a7e74",
                    "Hi <b>" + firstName + "</b>,<br><br>" +
                    "Thank you for applying to BillSync as a Delivery Staff member. " +
                    "We have received your application and KYC documents.<br><br>" +
                    "Our admin team will review it within <b>24–48 hours</b> " +
                    "and notify you by email once a decision is made.")
            );
 
            req.getSession().setAttribute("dsRegUsername", username);
 
        } catch (SQLException e) {
            e.printStackTrace();
            resp.sendRedirect("deliveryStaffRegister.jsp?error=Server+error.+Please+try+again.");
            return;
        }
 
        resp.sendRedirect("deliveryStaffRegister.jsp?username="
            + java.net.URLEncoder.encode(username, "UTF-8")
            + "&msg=Application+submitted!+You+will+be+notified+once+reviewed.");
    }
 
    // ── Helpers ───────────────────────────────────────────────────────
 
    private String safe(HttpServletRequest req, String param) {
        String v = req.getParameter(param);
        return (v != null) ? v.trim() : "";
    }
 
    private boolean hasFile(Part part) {
        return part != null && part.getSize() > 0 && !getFileName(part).isEmpty();
    }
 
    private String getFileName(Part part) {
        for (String cd : part.getHeader("content-disposition").split(";")) {
            if (cd.trim().startsWith("filename")) {
                return cd.substring(cd.indexOf('=') + 1).trim().replace("\"", "");
            }
        }
        return "";
    }
 
    private String sanitize(String name) {
        return name.replaceAll("[^a-zA-Z0-9._-]", "_");
    }
 
    private void notifyAdmins(Connection conn, String message) {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO notifications (user_id, type, message, is_read) " +
                "SELECT id, 'KYC_REVIEW', ?, 0 FROM users WHERE role='admin'")) {
            ps.setString(1, message);
            ps.executeUpdate();
        } catch (Exception ignored) {}
    }
 
    private String buildEmail(String heading, String color, String body) {
        return
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
            "<div style='background:" + color + ";padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.3rem;'>" + heading + "</h1></div>" +
            "<div style='padding:28px;font-size:.9rem;line-height:1.7;color:#1a2e2c;'>" +
            body + "</div>" +
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply</div></div>";
    }
}
 