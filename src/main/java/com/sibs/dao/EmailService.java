package com.sibs.dao;
 
import jakarta.mail.*;
import jakarta.mail.internet.*;
import java.util.Properties;
 
public class EmailService {
 
    // ── CONFIGURE THESE ─────────────────────────────────────────────
    private static final String SMTP_HOST     = "smtp.gmail.com";
    private static final String SMTP_PORT     = "587";
    private static final String SMTP_USER     = "vahidhadudekula@gmail.com";
    private static final String SMTP_PASSWORD = "hrqjtinyjlpsrhqm";       // 16-char App Password
    private static final String FROM_NAME     = "BillSync";
    // ────────────────────────────────────────────────────────────────
 
    /**
     * Core send method. Returns true on success, false on failure.
     */
    public static boolean send(String toEmail, String subject, String htmlBody) {
        if (toEmail == null || toEmail.trim().isEmpty()) {
            System.out.println("[EmailService] Skipped — no email address for recipient.");
            return false;
        }
 
        Properties props = new Properties();
        props.put("mail.smtp.auth",            "true");
        props.put("mail.smtp.starttls.enable", "true");
        props.put("mail.smtp.host",             SMTP_HOST);
        props.put("mail.smtp.port",             SMTP_PORT);
        props.put("mail.smtp.ssl.trust",        SMTP_HOST);
 
        Session session = Session.getInstance(props, new Authenticator() {
            @Override
            protected PasswordAuthentication getPasswordAuthentication() {
                return new PasswordAuthentication(SMTP_USER, SMTP_PASSWORD);
            }
        });
 
        // Uncomment below line to see SMTP debug output in Tomcat console:
        // session.setDebug(true);
 
        try {
            Message message = new MimeMessage(session);
            message.setFrom(new InternetAddress(SMTP_USER, FROM_NAME));
            message.setRecipients(Message.RecipientType.TO, InternetAddress.parse(toEmail));
            message.setSubject(subject);
            message.setContent(htmlBody, "text/html; charset=UTF-8");
            Transport.send(message);
            System.out.println("[EmailService] Sent to: " + toEmail);
            return true;
        } catch (Exception e) {
            System.err.println("[EmailService] FAILED to send to " + toEmail + " → " + e.getMessage());
            e.printStackTrace();
            return false;
        }
    }
 
    // ════════════════════════════════════════════════════════════════
    // UNIFIED ALIAS — called from AdduserServlet & AdminDeliveryServlet
    // sendCredentials(email, fullName, username, password, role, loginUrl)
    // ════════════════════════════════════════════════════════════════
    /**
     * Alias used by AdduserServlet and AdminDeliveryServlet.
     * Routes to sendStaffCredentials internally.
     */
    public static void sendCredentials(String toEmail, String fullName,
                                        String username, String plainPassword,
                                        String role, String loginUrl) {
        sendStaffCredentials(toEmail, fullName, username, plainPassword, role, loginUrl);
    }
 
    // ════════════════════════════════════════════════════════════════
    // TEMPLATE 1 — Staff / Delivery Staff credentials (admin creates)
    // ════════════════════════════════════════════════════════════════
    public static void sendStaffCredentials(String toEmail, String fullName,
                                             String username, String plainPassword,
                                             String role, String loginUrl) {
        String roleLabel = "delivery_staff".equalsIgnoreCase(role) ? "Delivery Staff" : "Staff";
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>BillSync — Your Account is Ready</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + fullName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Your <b>" + roleLabel + "</b> account has been created on <b>BillSync</b>. " +
            "Here are your login credentials:</p>" +
 
            "<table style='width:100%;border-collapse:collapse;margin:16px 0;" +
            "border:1px solid #dde;border-radius:8px;overflow:hidden;'>" +
            "<tr><td style='padding:10px 14px;background:#f4f6f5;font-weight:600;width:38%;'>Username</td>" +
            "<td style='padding:10px 14px;background:#f4f6f5;font-family:monospace;font-size:1rem;'>" + username + "</td></tr>" +
            "<tr><td style='padding:10px 14px;font-weight:600;border-top:1px solid #dde;'>Password</td>" +
            "<td style='padding:10px 14px;font-family:monospace;font-size:1rem;border-top:1px solid #dde;'>" + plainPassword + "</td></tr>" +
            "<tr><td style='padding:10px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Role</td>" +
            "<td style='padding:10px 14px;background:#f4f6f5;border-top:1px solid #dde;'>" + roleLabel + "</td></tr>" +
            "</table>" +
 
            "<p style='margin-bottom:16px;'>Login at: " +
            "<a href='" + loginUrl + "' style='color:#0a7e74;font-weight:600;'>" + loginUrl + "</a></p>" +
 
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync · Automated Message · Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "Your BillSync " + roleLabel + " Account — Login Credentials", html);
    }
 
    // ════════════════════════════════════════════════════════════════
    // TEMPLATE 2 — Customer welcome email (admin creates or self-register)
    // ════════════════════════════════════════════════════════════════
    public static void sendCustomerWelcome(String toEmail, String fullName,
                                            String username, String plainPassword,
                                            String loginUrl) {
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>Welcome to BillSync! 🎉</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + fullName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Your customer account on <b>BillSync</b> is ready. " +
            "Here are your login details:</p>" +
 
            "<table style='width:100%;border-collapse:collapse;margin:16px 0;" +
            "border:1px solid #dde;border-radius:8px;overflow:hidden;'>" +
            "<tr><td style='padding:10px 14px;background:#f4f6f5;font-weight:600;width:38%;'>Username</td>" +
            "<td style='padding:10px 14px;background:#f4f6f5;font-family:monospace;font-size:1rem;'>" + username + "</td></tr>" +
            "<tr><td style='padding:10px 14px;font-weight:600;border-top:1px solid #dde;'>Password</td>" +
            "<td style='padding:10px 14px;font-family:monospace;font-size:1rem;border-top:1px solid #dde;'>" + plainPassword + "</td></tr>" +
            "</table>" +
 
            "<a href='" + loginUrl + "' style='display:inline-block;background:#0a7e74;color:#fff;" +
            "padding:12px 28px;border-radius:9px;text-decoration:none;font-weight:700;" +
            "font-size:.95rem;margin:8px 0 16px;'>Login to Your Account →</a>" +
 
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync · Automated Message · Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "Welcome to BillSync — Your Account Details", html);
    }
 
    // ════════════════════════════════════════════════════════════════
    // TEMPLATE 3 — Payment failure notification to customer
    // Called from RazorpayServlet:
    //   EmailService.sendPaymentFailureNotice(email, name, orderId(String), reason, attemptsLeft, retryUrl)
    // ════════════════════════════════════════════════════════════════
    public static void sendPaymentFailureNotice(String toEmail, String customerName,
                                                  String orderIdStr, String reason,
                                                  int attemptsLeft, String retryUrl) {
        // Format order ref safely — handle both numeric string and already-formatted refs
        String orderRef;
        try {
            orderRef = String.format("ORD-%05d", Integer.parseInt(orderIdStr));
        } catch (NumberFormatException e) {
            orderRef = orderIdStr; // use as-is if not a plain number
        }
 
        String attemptsMsg = attemptsLeft > 0
            ? "<p style='margin-bottom:12px;font-size:.9rem;color:#c0392b;'>" +
              "⚠️ You have <b>" + attemptsLeft + "</b> retry attempt(s) remaining.</p>"
            : "<p style='margin-bottom:12px;font-size:.9rem;color:#c0392b;'>" +
              "❌ You have <b>no retry attempts remaining</b>. Please contact support.</p>";
 
        String buttonHtml = attemptsLeft > 0
            ? "<a href='" + retryUrl + "' style='display:inline-block;background:#0a7e74;color:#fff;" +
              "padding:12px 28px;border-radius:9px;text-decoration:none;font-weight:700;" +
              "font-size:.95rem;margin-bottom:16px;'>Retry Payment →</a>"
            : "<p style='font-size:.9rem;color:#888;'>Please contact our support team to resolve this.</p>";
 
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #f5b3b3;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#e05050;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.3rem;'>⚠️ Payment Failed</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + customerName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Your payment for order <b>#" + orderRef + "</b> " +
            "could not be processed.</p>" +
 
            "<div style='background:#fdeaea;border:1px solid #f5b3b3;border-radius:8px;" +
            "padding:12px;margin-bottom:18px;font-size:.9rem;'>" +
            "<b>Reason:</b> " + (reason != null ? reason : "Unknown error") +
            "</div>" +
 
            attemptsMsg +
 
            "<p style='margin-bottom:16px;'>Your order is still saved.</p>" +
 
            buttonHtml +
 
            "<p style='font-size:.82rem;color:#888;margin-top:16px;'>If this keeps happening, " +
            "please contact our support team.</p>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync · Automated Message · Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "Payment Failed — Order #" + orderRef, html);
    }
 
    public static void sendRefundNotice(String toEmail, String customerName,
            int billId, double amount, String mode) {
 
        boolean isWallet   = "wallet".equalsIgnoreCase(mode);
        String modeLabel   = isWallet ? "Store Wallet Credit"            : "Bank Account (Original Payment Method)";
        String modeColor   = isWallet ? "#0a7e74"                        : "#2471a3";
        String modeIcon    = isWallet ? "👛"                             : "🏦";
        String modeDetail  = isWallet
            ? "The amount has been added to your BillSync wallet and is available immediately."
            : "The amount will be credited to your bank account / original payment method within 5–7 business days.";
 
        String orderRef = String.format("ORD-%05d", billId);
 
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:" + modeColor + ";padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>" + modeIcon + " Refund Processed</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + customerName + "</b>,</p>" +
            "<p style='margin-bottom:10px;font-size:1rem;color:#0a7e74;font-weight:bold;'>" +
            "💰 This is a REFUND confirmation email</p>" +
 
            "<p style='margin-bottom:16px;'>Your refund for order <b>#" + orderRef + "</b> has been successfully processed.</p>" +
 
            "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
            "padding:18px;margin:16px 0;text-align:center;'>" +
            "<span style='color:#888;font-size:.85rem;display:block;margin-bottom:6px;'>Refund Amount</span>" +
            "<b style='font-size:1.8rem;color:" + modeColor + ";'>&#8377;" + String.format("%.2f", amount) + "</b>" +
            "<span style='font-size:.82rem;color:#555;display:block;margin-top:6px;'>via " + modeLabel + "</span>" +
            "</div>" +
 
            "<p style='font-size:.88rem;color:#444;margin-bottom:16px;'>" + modeDetail + "</p>" +
 
            "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
            "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
            "<tr>" +
            "<td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:40%;'>Order Reference</td>" +
            "<td style='padding:9px 14px;background:#f4f6f5;font-family:monospace;'>#" + orderRef + "</td>" +
            "</tr>" +
            "<tr>" +
            "<td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Refund Method</td>" +
            "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + modeIcon + " " + modeLabel + "</td>" +
            "</tr>" +
            "<tr>" +
            "<td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Amount</td>" +
            "<td style='padding:9px 14px;background:#f4f6f5;border-top:1px solid #dde;" +
            "font-weight:700;color:" + modeColor + ";'>&#8377;" + String.format("%.2f", amount) + "</td>" +
            "</tr>" +
            "</table>" +
 
            "<p style='font-size:.8rem;color:#aaa;'>If you have any questions, please contact our support team.</p>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "💰 REFUND SUCCESSFUL — ₹" + String.format("%.2f", amount) + " for Order #" + orderRef, html);
    }
 
    // ════════════════════════════════════════════════════════════════
    // OVERLOAD — keeps backward compatibility with old int orderId signature
    // ════════════════════════════════════════════════════════════════
    public static void sendPaymentFailureNotice(String toEmail, String customerName,
                                                  int orderId, String reason,
                                                  String retryUrl) {
        sendPaymentFailureNotice(toEmail, customerName, String.valueOf(orderId), reason, 0, retryUrl);
    }
 
    public static void sendReplacementNotice(String toEmail, String customerName,
            String originalBillId, String replacementBillId) {
 
        String subject = "Replacement Dispatched – Order #" + replacementBillId;
 
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>🔄 Replacement Dispatched</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + customerName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Your replacement request for <b>Order #" + originalBillId + "</b> has been processed.</p>" +
 
            "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
            "padding:15px;margin-bottom:18px;text-align:center;'>" +
            "<span style='color:#888;font-size:0.9rem;'>New Replacement Order ID</span><br/>" +
            "<b style='font-size:1.2rem;color:#0a7e74;'>#" + replacementBillId + "</b>" +
            "</div>" +
 
            "<p style='margin-bottom:16px;'>A delivery partner will be arriving shortly with your replacement items. " +
            "You can track the status in your account dashboard.</p>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync · Automated Message · Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, subject, html);
    }
 
    // ════════════════════════════════════════════════════════════════
    // TEMPLATE — Wallet credit notification for delivery staff
    // ════════════════════════════════════════════════════════════════
    public static void sendWalletCreditNotification(String toEmail, String firstName,
            java.math.BigDecimal amount, java.math.BigDecimal newBalance, int assignmentId) {
 
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            "<div style='background:#27a96c;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>💰 Wallet Credited!</h1>" +
            "</div>" +
 
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Great work! You have earned for completing " +
            "delivery assignment <b>#" + assignmentId + "</b>.</p>" +
 
            "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
            "padding:18px;margin:16px 0;text-align:center;'>" +
            "<span style='color:#888;font-size:.85rem;display:block;margin-bottom:6px;'>Amount Credited</span>" +
            "<b style='font-size:2rem;color:#27a96c;'>&#8377;" + amount.toPlainString() + "</b>" +
            "<span style='font-size:.82rem;color:#555;display:block;margin-top:6px;'>" +
            "70% of delivery charge</span>" +
            "</div>" +
 
            "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
            "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
            "<tr>" +
            "<td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:45%;'>Assignment</td>" +
            "<td style='padding:9px 14px;background:#f4f6f5;'>#" + assignmentId + "</td>" +
            "</tr>" +
            "<tr>" +
            "<td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Credited</td>" +
            "<td style='padding:9px 14px;border-top:1px solid #dde;font-weight:700;color:#27a96c;'>" +
            "&#8377;" + amount.toPlainString() + "</td>" +
            "</tr>" +
            "<tr>" +
            "<td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>" +
            "New Balance</td>" +
            "<td style='padding:9px 14px;background:#f4f6f5;border-top:1px solid #dde;" +
            "font-weight:700;color:#0a7e74;'>&#8377;" + newBalance.toPlainString() + "</td>" +
            "</tr>" +
            "</table>" +
 
            "<p style='font-size:.85rem;color:#888;'>Keep delivering! 🚚</p>" +
            "</div>" +
 
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "💰 ₹" + amount.toPlainString() + " Credited — Assignment #" + assignmentId, html);
    }
 
    
 // ════════════════════════════════════════════════════════════════
 // TEMPLATE — Slot booked confirmation
 // ════════════════════════════════════════════════════════════════
 public static void sendSlotBookedConfirmation(String toEmail, String firstName,
         String slotLabel, String date, String startTime, String endTime, int bookingId) {

     String html =
         "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
         "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +

         "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
         "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>📅 Slot Booked!</h1>" +
         "</div>" +

         "<div style='padding:28px;'>" +
         "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
         "<p style='margin-bottom:16px;'>Your delivery slot has been confirmed. Here are the details:</p>" +

         "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
         "padding:18px;margin:16px 0;text-align:center;'>" +
         "<b style='font-size:1.3rem;color:#0a7e74;'>" + slotLabel + "</b><br/>" +
         "<span style='color:#555;font-size:.9rem;'>" + date + " &nbsp;·&nbsp; " + startTime + " – " + endTime + "</span>" +
         "</div>" +

         "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
         "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:40%;'>Booking ID</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;font-family:monospace;'>#" + bookingId + "</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Slot</td>" +
         "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + slotLabel + "</td></tr>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Time</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;border-top:1px solid #dde;'>" + startTime + " – " + endTime + "</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Date</td>" +
         "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + date + "</td></tr>" +
         "</table>" +

         "<p style='font-size:.85rem;color:#888;'>Please be online and ready before your slot starts. 🚚</p>" +
         "</div>" +

         "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
         "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
         "</div>" +
         "</div>";

     send(toEmail, "📅 Slot Booked — " + slotLabel + " on " + date, html);
 }

 // ════════════════════════════════════════════════════════════════
 // TEMPLATE — Auto-offlined notification
 // ════════════════════════════════════════════════════════════════
 public static void sendAutoOfflineNotification(String toEmail, String firstName,
         String reason, String time) {

     String html =
         "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
         "border:1px solid #f5b3b3;border-radius:12px;overflow:hidden;'>" +

         "<div style='background:#e05050;padding:24px;text-align:center;'>" +
         "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>⏻ You Were Taken Offline</h1>" +
         "</div>" +

         "<div style='padding:28px;'>" +
         "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
         "<p style='margin-bottom:16px;'>You have been automatically set to <b>Offline</b> on BillSync.</p>" +

         "<div style='background:#fdeaea;border:1px solid #f5b3b3;border-radius:8px;" +
         "padding:14px;margin-bottom:18px;font-size:.9rem;color:#c0392b;'>" +
         "<b>Reason:</b> " + reason +
         "</div>" +

         "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
         "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:40%;'>Time</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;'>" + time + "</td></tr>" +
         "</table>" +

         "<p style='font-size:.85rem;color:#444;'>Your attendance has been recorded up to this point. " +
         "Please book a new slot to resume deliveries.</p>" +
         "<p style='font-size:.82rem;color:#aaa;'>If this was a mistake, please contact your admin.</p>" +
         "</div>" +

         "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
         "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
         "</div>" +
         "</div>";

     send(toEmail, "⏻ You Were Automatically Taken Offline — BillSync", html);
 }

 // ════════════════════════════════════════════════════════════════
 // TEMPLATE — Slot bonus ₹50 credited
 // ════════════════════════════════════════════════════════════════
 public static void sendSlotBonusNotification(String toEmail, String firstName,
         int bookingId, int deliveriesDone, java.math.BigDecimal newBalance) {

     String html =
         "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
         "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +

         "<div style='background:#27a96c;padding:24px;text-align:center;'>" +
         "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>🏆 Slot Bonus Credited!</h1>" +
         "</div>" +

         "<div style='padding:28px;'>" +
         "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
         "<p style='margin-bottom:16px;'>Congratulations! You completed <b>" + deliveriesDone +
         " deliveries</b> in your slot and earned the performance bonus.</p>" +

         "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
         "padding:18px;margin:16px 0;text-align:center;'>" +
         "<span style='color:#888;font-size:.85rem;display:block;margin-bottom:6px;'>Bonus Credited</span>" +
         "<b style='font-size:2rem;color:#27a96c;'>&#8377;50.00</b>" +
         "<span style='font-size:.82rem;color:#555;display:block;margin-top:6px;'>5-delivery slot bonus</span>" +
         "</div>" +

         "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
         "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:45%;'>Booking ID</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;font-family:monospace;'>#" + bookingId + "</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Deliveries</td>" +
         "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + deliveriesDone + " completed</td></tr>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Bonus</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;font-weight:700;color:#27a96c;border-top:1px solid #dde;'>&#8377;50.00</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>New Balance</td>" +
         "<td style='padding:9px 14px;font-weight:700;color:#0a7e74;border-top:1px solid #dde;'>&#8377;" +
         newBalance.toPlainString() + "</td></tr>" +
         "</table>" +

         "<p style='font-size:.85rem;color:#888;'>Keep up the great work! 🚚🔥</p>" +
         "</div>" +

         "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
         "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
         "</div>" +
         "</div>";

     send(toEmail, "🏆 ₹50 Slot Bonus Credited — Booking #" + bookingId, html);
 }

 // ════════════════════════════════════════════════════════════════
 // TEMPLATE — Slot BLOCKED due to break exceeding limit
 // ════════════════════════════════════════════════════════════════
 public static void sendSlotBlockedNotification(String toEmail, String firstName,
         int bookingId, int breakMinutes) {

     String html =
         "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
         "border:1px solid #f5d98b;border-radius:12px;overflow:hidden;'>" +

         "<div style='background:#e07b00;padding:24px;text-align:center;'>" +
         "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>⛔ Slot Blocked</h1>" +
         "</div>" +

         "<div style='padding:28px;'>" +
         "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
         "<p style='margin-bottom:16px;'>Your slot (Booking <b>#" + bookingId +
         "</b>) has been <b>blocked</b> because your break exceeded the allowed limit.</p>" +

         "<div style='background:#fff3cd;border:1px solid #f5d98b;border-radius:8px;" +
         "padding:14px;margin-bottom:18px;font-size:.9rem;color:#7a4f00;'>" +
         "⏱️ Break taken: <b>" + breakMinutes + " minutes</b> &nbsp;·&nbsp; Limit: <b>10 minutes</b>" +
         "</div>" +

         "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
         "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:45%;'>Booking ID</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;font-family:monospace;'>#" + bookingId + "</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Break Duration</td>" +
         "<td style='padding:9px 14px;font-weight:700;color:#e07b00;border-top:1px solid #dde;'>" + breakMinutes + " min</td></tr>" +
         "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Slot Status</td>" +
         "<td style='padding:9px 14px;background:#f4f6f5;font-weight:700;color:#c0392b;border-top:1px solid #dde;'>BLOCKED</td></tr>" +
         "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Bonus Eligibility</td>" +
         "<td style='padding:9px 14px;color:#c0392b;border-top:1px solid #dde;'>❌ Not eligible</td></tr>" +
         "</table>" +

         "<p style='font-size:.85rem;color:#444;'>A blocked slot means you are <b>not eligible for the ₹50 delivery bonus</b> for this booking. " +
         "You have been taken offline. Please contact your admin if you have questions.</p>" +
         "</div>" +

         "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
         "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
         "</div>" +
         "</div>";

     send(toEmail, "⛔ Slot Blocked — Break Exceeded 10 Minutes (Booking #" + bookingId + ")", html);
 }
 
//════════════════════════════════════════════════════════════════
//TEMPLATE — Shift booked confirmation (for staff)
//Called from ShiftBookingServlet.fireShiftNotifications()
//════════════════════════════════════════════════════════════════
public static void sendShiftBookedConfirmation(String toEmail, String firstName,
      String shiftName, String date, String startTime, String endTime, int bookingRef) {

  String html =
      "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
      "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +

      "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
      "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>🗓️ Shift Confirmed!</h1>" +
      "</div>" +

      "<div style='padding:28px;'>" +
      "<p style='margin-bottom:12px;'>Hi <b>" + firstName + "</b>,</p>" +
      "<p style='margin-bottom:16px;'>Your shift has been successfully booked. Here are the details:</p>" +

      "<div style='background:#f4f6f5;border:1px solid #dde;border-radius:8px;" +
      "padding:18px;margin:16px 0;text-align:center;'>" +
      "<b style='font-size:1.3rem;color:#0a7e74;'>" + shiftName + "</b><br/>" +
      "<span style='color:#555;font-size:.9rem;'>" + date + " &nbsp;·&nbsp; " + startTime + " – " + endTime + "</span>" +
      "</div>" +

      "<table style='width:100%;border-collapse:collapse;font-size:.84rem;" +
      "border:1px solid #dde;border-radius:8px;overflow:hidden;margin-bottom:16px;'>" +
      "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;width:40%;'>Shift</td>" +
      "<td style='padding:9px 14px;background:#f4f6f5;'>" + shiftName + "</td></tr>" +
      "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>Date</td>" +
      "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + date + "</td></tr>" +
      "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Start Time</td>" +
      "<td style='padding:9px 14px;background:#f4f6f5;border-top:1px solid #dde;'>" + startTime + "</td></tr>" +
      "<tr><td style='padding:9px 14px;font-weight:600;border-top:1px solid #dde;'>End Time</td>" +
      "<td style='padding:9px 14px;border-top:1px solid #dde;'>" + endTime + "</td></tr>" +
      "<tr><td style='padding:9px 14px;background:#f4f6f5;font-weight:600;border-top:1px solid #dde;'>Reference</td>" +
      "<td style='padding:9px 14px;background:#f4f6f5;font-family:monospace;border-top:1px solid #dde;'>#" + bookingRef + "</td></tr>" +
      "</table>" +

      "<p style='font-size:.85rem;color:#888;'>Please arrive on time. If you need to make changes, " +
      "update your shift before checking in. 🕐</p>" +
      "</div>" +

      "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
      "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
      "</div>" +
      "</div>";

  send(toEmail, "🗓️ Shift Booked — " + shiftName + " on " + date, html);
}
    // ════════════════════════════════════════════════════════════════
    // TEMPLATE — Password change notification for delivery staff
    // Called from UpdateDeliveryProfileServlet when password is changed
    // ════════════════════════════════════════════════════════════════
    public static void sendPasswordChangeNotification(String toEmail, String fullName,
                                                       String username, String newPassword) {
        String html =
            "<div style='font-family:Arial,sans-serif;max-width:520px;margin:auto;" +
            "border:1px solid #dde;border-radius:12px;overflow:hidden;'>" +
 
            // Header
            "<div style='background:#0a7e74;padding:24px;text-align:center;'>" +
            "<h1 style='color:#fff;margin:0;font-size:1.4rem;'>🔐 Password Changed</h1>" +
            "</div>" +
 
            // Body
            "<div style='padding:28px;'>" +
            "<p style='margin-bottom:12px;'>Hello <b>" + fullName + "</b>,</p>" +
            "<p style='margin-bottom:16px;'>Your BillSync account password has been successfully updated. " +
            "Here are your updated login credentials:</p>" +
 
            // Credentials table
            "<table style='width:100%;border-collapse:collapse;margin:16px 0;" +
            "border:1px solid #dde;border-radius:8px;overflow:hidden;'>" +
            "<tr>" +
            "<td style='padding:12px 16px;background:#f4f6f5;font-weight:600;width:38%;'>Username</td>" +
            "<td style='padding:12px 16px;background:#f4f6f5;font-family:monospace;font-size:1rem;'>" + username + "</td>" +
            "</tr>" +
            "<tr>" +
            "<td style='padding:12px 16px;font-weight:600;border-top:1px solid #dde;'>New Password</td>" +
            "<td style='padding:12px 16px;font-family:monospace;font-size:1rem;border-top:1px solid #dde;" +
            "color:#0a7e74;font-weight:700;letter-spacing:.08em;'>" + newPassword + "</td>" +
            "</tr>" +
            "</table>" +
 
            // Security notice
            "<div style='background:#fff8e6;border:1px solid #e8d4a0;border-radius:8px;" +
            "padding:12px 16px;margin:16px 0;font-size:.85rem;color:#7a5400;'>" +
            "⚠️ <b>Security tip:</b> If you did not make this change, please contact your admin immediately." +
            "</div>" +
 
            "<p style='font-size:.82rem;color:#888;'>Keep your credentials safe and do not share them with anyone.</p>" +
            "</div>" +
 
            // Footer
            "<div style='background:#f4f6f5;padding:12px;text-align:center;font-size:.76rem;color:#888;'>" +
            "BillSync &middot; Automated Message &middot; Please do not reply to this email" +
            "</div>" +
            "</div>";
 
        send(toEmail, "🔐 Your BillSync Password Has Been Changed", html);
    }
}
 