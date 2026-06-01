package com.sibs.servlet;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.OutputStream;  // ← this was missing

public class KycImageServlet extends HttpServlet {

    private static final String KYC_DIR =
        System.getProperty("user.home") + File.separator + "billsync_kyc";

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {

        // Admin-only guard
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null
                || !"admin".equalsIgnoreCase((String) session.getAttribute("role"))) {
            resp.sendError(HttpServletResponse.SC_FORBIDDEN);
            return;
        }

        String filename = req.getParameter("file");
        if (filename == null || filename.contains("..") || filename.contains("/") || filename.contains("\\")) {
            resp.sendError(HttpServletResponse.SC_BAD_REQUEST);
            return;
        }

        File file = new File(KYC_DIR, filename);
        if (!file.exists() || !file.isFile()) {
            resp.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }

        String lower = filename.toLowerCase();
        String mime  = lower.endsWith(".png")  ? "image/png"  :
                       lower.endsWith(".jpg") || lower.endsWith(".jpeg") ? "image/jpeg" :
                       lower.endsWith(".pdf")  ? "application/pdf" :
                       lower.endsWith(".webp") ? "image/webp" : "application/octet-stream";

        resp.setContentType(mime);
        resp.setContentLengthLong(file.length());
        resp.setHeader("Cache-Control", "private, max-age=3600");

        try (FileInputStream fis = new FileInputStream(file);
             OutputStream out = resp.getOutputStream()) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = fis.read(buf)) != -1) out.write(buf, 0, n);
        }
    }
}